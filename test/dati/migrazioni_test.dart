// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Ogni versione dello schema, ricostruita dai file `schemi/vN.sql`
/// (ricavati dall'ultimo commit di ciascuna versione), con dati
/// rappresentativi, deve arrivare alla versione corrente senza perdere nulla
/// e con lo stesso schema di un database nuovo.
void main() {
  const versioneCorrente = 20;
  late Directory cartella;
  late String dataTesto;

  setUpAll(() async {
    // Le date sono salvate come testo: si prende il formato da un database
    // nuovo invece di scriverlo a mano.
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    final c = await db.creaConto('X', TipoConto.corrente);
    await db.aggiungiTransazione(
      contoId: c,
      data: DateTime(2026, 11, 5),
      importo: 1,
    );
    dataTesto =
        (await db.customSelect('SELECT data FROM transazioni').getSingle())
            .read<String>('data');
    await db.close();
  });

  setUp(() => cartella = Directory.systemTemp.createTempSync('migrazioni'));
  tearDown(() => cartella.deleteSync(recursive: true));

  /// Colonne di ogni tabella e indici, senza badare all'ordine.
  Future<Map<String, Set<String>>> schemaDi(DatabaseDuckySaving db) async {
    final schema = <String, Set<String>>{};
    final tabelle = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'annulla%'",
        )
        .get();
    for (final t in tabelle) {
      final nome = t.read<String>('name');
      final colonne = await db.customSelect('PRAGMA table_info("$nome")').get();
      schema[nome] = {
        for (final c in colonne)
          '${c.read<String>('name')} ${c.read<String>('type')}'
              ' nn:${c.read<int>('notnull')} pk:${c.read<int>('pk')}'
              ' def:${c.readNullable<String>('dflt_value')}',
      };
      final chiavi = await db
          .customSelect('PRAGMA foreign_key_list("$nome")')
          .get();
      schema[nome]!.addAll([
        for (final k in chiavi)
          'fk ${k.read<String>('from')}->${k.read<String>('table')}',
      ]);
    }
    final indici = await db
        .customSelect(
          "SELECT name, sql FROM sqlite_master WHERE type = 'index' "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    schema['indici'] = {
      for (final i in indici)
        '${i.read<String>('name')}: ${i.read<String>('sql')}',
    };
    return schema;
  }

  File creaVersione(int versione) {
    final file = File('${cartella.path}/v$versione.sqlite');
    final s = sqlite.sqlite3.open(file.path);
    s.execute(File('test/dati/schemi/v$versione.sql').readAsStringSync());
    s.execute('''
      INSERT INTO conti (id, nome, tipo) VALUES ('c1', 'Banca', 'corrente');
      INSERT INTO gruppi_categorie (id, nome) VALUES ('g1', 'Spese fisse');
      INSERT INTO categorie (id, gruppo_id, nome, obiettivo_importo)
        VALUES ('k1', 'g1', 'Affitto', 90000);
      INSERT INTO assegnazioni (categoria_id, mese, importo)
        VALUES ('k1', 202611, 75000);
      INSERT INTO transazioni (id, conto_id, data, importo, beneficiario)
        VALUES ('t0', 'c1', '$dataTesto', 250000, 'Saldo iniziale');
      INSERT INTO transazioni
        (id, conto_id, data, importo, beneficiario, categoria_id, nota)
        VALUES ('t1', 'c1', '$dataTesto', -75000, 'Padrone', 'k1', 'nov');
    ''');
    if (versione >= 4) {
      s.execute('''
        INSERT INTO ricorrenze (id, tipo, importo, conto_id, categoria_id,
          frequenza, inizio)
        VALUES ('r1', 'uscita', 75000, 'c1', 'k1', 'mensile', '$dataTesto');
      ''');
    }
    s.execute('PRAGMA user_version = $versione');
    s.close();
    return file;
  }

  Future<void> controllaDati(DatabaseDuckySaving db, int versione) async {
    final conti = await db.select(db.conti).get();
    expect(conti.single.nome, 'Banca');
    expect(conti.single.fuoriBudget, isFalse);
    final categorie = await db.select(db.categorie).get();
    expect(categorie.single.nome, 'Affitto');
    expect(categorie.single.obiettivoImporto, 90000);
    final transazioni = {
      for (final t in await db.select(db.transazioni).get()) t.id: t,
    };
    expect(transazioni.keys, {'t0', 't1'});
    expect(transazioni['t1']!.importo, -75000);
    expect(transazioni['t1']!.data, DateTime(2026, 11, 5));
    expect(transazioni['t1']!.nota, 'nov');
    expect(transazioni['t1']!.meseSuccessivo, isFalse);
    // Migrazione alla 2: il saldo iniziale si riconosceva dal beneficiario;
    // dopo la 2 lo dice la colonna, qui lasciata a falso.
    expect(transazioni['t0']!.saldoIniziale, versione < 2);
    expect(transazioni['t1']!.saldoIniziale, isFalse);
    // Migrazione alla 3: le categorie di "Spese fisse" sono fisse; dopo la
    // 3 la scelta è dell'utente.
    expect(categorie.single.spesaFissa, versione < 3);
    // Le transazioni di prima non sono divise.
    expect(await db.select(db.partiTransazione).get(), isEmpty);
    final riepilogo = await db.budgetDelMese(Mese(2026, 11));
    expect(riepilogo.voce('k1')!.assegnato, 75000);
    expect(riepilogo.voce('k1')!.speso, 75000);
    expect(riepilogo.daAssegnare, 250000 - 75000);
    expect(riepilogo.entrateMese, 250000);
    if (versione >= 4) {
      final r = (await db.select(db.ricorrenze).get()).single;
      expect(r.importo, 75000);
      // Prima della 7 le ricorrenti erano tutte da confermare.
      expect(r.automatica, versione >= 7);
      expect(r.inPausa, isFalse);
    }
  }

  late Map<String, Set<String>> schemaNuovo;
  setUpAll(() async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    schemaNuovo = await schemaDi(db);
    await db.close();
  });

  test('i file degli schemi arrivano alla versione corrente', () async {
    for (var v = 1; v <= versioneCorrente; v++) {
      expect(File('test/dati/schemi/v$v.sql').existsSync(), isTrue);
    }
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    expect(
      db.schemaVersion,
      versioneCorrente,
      reason:
          'nuova versione dello schema: aggiungere schemi/vN.sql (schema '
          'di un database nuovo) e alzare versioneCorrente',
    );
    await db.close();
  });

  for (var versione = 1; versione <= versioneCorrente; versione++) {
    test('dalla versione $versione alla $versioneCorrente', () async {
      final file = creaVersione(versione);

      var db = DatabaseDuckySaving(NativeDatabase(file));
      await controllaDati(db, versione);
      expect(await schemaDi(db), schemaNuovo);
      final versioneDb = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(versioneDb.read<int>('user_version'), versioneCorrente);
      await db.close();

      // Riaperto, il database non cambia.
      db = DatabaseDuckySaving(NativeDatabase(file));
      await controllaDati(db, versione);
      await db.close();

      // Idempotente: rifare la migrazione su un database già migrato non
      // fallisce né perde dati.
      final s = sqlite.sqlite3.open(file.path);
      s.execute('PRAGMA user_version = $versione');
      s.close();
      db = DatabaseDuckySaving(NativeDatabase(file));
      expect(await schemaDi(db), schemaNuovo);
      final transazioni = await db.select(db.transazioni).get();
      expect(transazioni.map((t) => t.id).toSet(), {'t0', 't1'});
      expect(
        (await db.budgetDelMese(Mese(2026, 11))).voce('k1')!.assegnato,
        75000,
      );
      await db.close();
    });
  }

  for (var versione = 10; versione <= 12; versione++) {
    test('dalla versione $versione con un conto banca collegato', () async {
      final file = creaVersione(versione);
      final s = sqlite.sqlite3.open(file.path);
      s.execute('''
        INSERT INTO collegamenti_banca
          (id, conto_id, banca, descrizione, scadenza_consenso)
          VALUES ('h1', 'c1', 'ING', 'Corrente', '$dataTesto');
        UPDATE transazioni SET id_esterno = 'ext-1' WHERE id = 't1';
      ''');
      s.close();

      final db = DatabaseDuckySaving(NativeDatabase(file));
      await controllaDati(db, versione);
      expect((await db.select(db.collegamentiBanca).getSingle()).ordine, 0);
      expect((await db.select(db.storicoBanca).getSingle()).banca, 'ING');
      await db.close();
    });
  }

  test('rifare la migrazione 13 non duplica lo storico', () async {
    final file = creaVersione(12);
    final s = sqlite.sqlite3.open(file.path);
    s.execute('''
      INSERT INTO transazioni (id, conto_id, data, importo, id_esterno)
        VALUES ('t2', 'c1', '$dataTesto', -1200, 'ext-1');
      INSERT INTO movimenti_da_abbinare
        (id, conto_id, id_esterno, data, importo, candidati)
        VALUES ('m1', 'c1', 'ext-2', '$dataTesto', -300, '');
    ''');
    s.close();

    Future<Map<String, String>> storico() async {
      final db = DatabaseDuckySaving(NativeDatabase(file));
      final righe = await db.select(db.storicoBanca).get();
      await db.close();
      expect(
        righe.map((r) => r.idEsterno),
        unorderedEquals(['ext-1', 'ext-2']),
      );
      return {for (final r in righe) r.idEsterno: r.id};
    }

    void rimetti(String sql) {
      final s = sqlite.sqlite3.open(file.path);
      s.execute(sql);
      s.execute('PRAGMA user_version = 12');
      s.close();
    }

    final prima = await storico();
    rimetti('');
    expect(await storico(), prima);
    // Con la tabella persa e ricostruita gli id sono gli stessi.
    rimetti('DELETE FROM storico_banca');
    expect(await storico(), prima);
    // Una riga scritta dall'app con un altro id non viene raddoppiata.
    rimetti("UPDATE storico_banca SET id = 'a-caso-' || id_esterno");
    expect(await storico(), {'ext-1': 'a-caso-ext-1', 'ext-2': 'a-caso-ext-2'});
  });
}
