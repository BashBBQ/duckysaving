// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Migrazione 20: le colonne-giorno di un database alla versione 19, scritte
/// nel formato vecchio con fusi diversi, diventano `AAAA-MM-GG`; gli istanti
/// restano come sono.
void main() {
  late Directory cartella;
  late File file;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('migrazione_giorni');
    file = File('${cartella.path}/budget.sqlite');
  });
  tearDown(() => cartella.deleteSync(recursive: true));

  DatabaseDuckySaving apri([String? chiave]) => DatabaseDuckySaving(
    NativeDatabase(file, setup: (db) => impostaChiave(db, chiave)),
  );

  File copia() =>
      File('${cartella.path}/backup/budget/prima-dello-schema-20.sqlite');

  /// Colonne-giorno nel formato vecchio, con fusi diversi.
  const vecchie = {
    ('transazioni', 'data'): '2027-01-01T00:00:00.000 +01:00',
    ('ricorrenze', 'inizio'): '2027-03-28T00:00:00.000 +02:00',
    ('ricorrenze', 'fine'): '2027-12-31T00:00:00.000Z',
    ('scadenze_in_attesa', 'data'): '2027-02-01T00:00:00.000 +01:00',
    ('movimenti_da_abbinare', 'data'): '2027-01-31T00:00:00.000Z',
    ('storico_banca', 'data'): '2027-10-31T00:00:00.000 +02:00',
    ('collegamenti_banca', 'data_inizio'): '2026-12-31T00:00:00.000 +01:00',
  };

  /// Istanti: non devono cambiare.
  const istanti = {
    ('conti', 'chiuso_il'): '2027-01-05T18:30:00.000 +01:00',
    ('collegamenti_banca', 'scadenza_consenso'): '2027-06-30T09:15:00.000Z',
    ('collegamenti_banca', 'ultimo_scarico'): '2027-01-06T07:00:00.000 +01:00',
    ('storico_banca', 'scaricato_il'): '2027-01-06T07:00:01.000 +01:00',
  };

  /// Un database alla versione 19, con una riga per tabella e le date nel
  /// formato vecchio. Con [sinc] la sincronizzazione è attiva.
  Future<void> preparaVersione19({String? chiave, bool sinc = false}) async {
    final db = apri(chiave);
    if (sinc) await RegistroSinc(db).attiva(cartella.path);
    final conto = await db.creaConto('Conto', TipoConto.corrente);
    final giorno = DateTime(2027, 1, 1);
    await db.aggiungiTransazione(contoId: conto, data: giorno, importo: -100);
    await db
        .into(db.ricorrenze)
        .insert(
          RicorrenzeCompanion.insert(
            id: 'r',
            tipo: TipoMovimento.uscita,
            importo: 100,
            contoId: conto,
            frequenza: Frequenza.mensile,
            inizio: giorno,
            fine: Value(giorno),
          ),
        );
    await db
        .into(db.scadenzeInAttesa)
        .insert(
          ScadenzeInAttesaCompanion.insert(
            id: 's',
            ricorrenzaId: 'r',
            data: giorno,
          ),
        );
    await db
        .into(db.movimentiDaAbbinare)
        .insert(
          MovimentiDaAbbinareCompanion.insert(
            id: 'm',
            contoId: conto,
            idEsterno: 'e',
            data: giorno,
            importo: -100,
            candidati: '',
          ),
        );
    await db
        .into(db.storicoBanca)
        .insert(
          StoricoBancaCompanion.insert(
            id: 'h',
            contoId: conto,
            idEsterno: 'e',
            data: giorno,
            importo: -100,
            esito: EsitoBanca.values.first,
            scaricatoIl: Value(giorno),
          ),
        );
    await db
        .into(db.collegamentiBanca)
        .insert(
          CollegamentiBancaCompanion.insert(
            id: 'c',
            contoId: conto,
            banca: 'Banca',
            descrizione: 'Conto',
            scadenzaConsenso: giorno,
            ultimoScarico: Value(giorno),
            dataInizio: Value(giorno),
          ),
        );
    await db.close();
    // Si riscrivono le date come le lasciava la versione 19.
    final grezzo = sqlite.sqlite3.open(file.path);
    impostaChiave(grezzo, chiave);
    for (final MapEntry(key: (tabella, colonna), value: testo) in {
      ...vecchie,
      ...istanti,
    }.entries) {
      grezzo.execute('UPDATE $tabella SET $colonna = ?', [testo]);
    }
    grezzo.execute('PRAGMA user_version = 19');
    grezzo.close();
  }

  /// Testi delle colonne, letti senza passare da Drift.
  Map<(String, String), String?> leggi(
    Iterable<(String, String)> colonne, {
    String? chiave,
    File? da,
  }) {
    final grezzo = sqlite.sqlite3.open((da ?? file).path);
    impostaChiave(grezzo, chiave);
    try {
      return {
        for (final (tabella, colonna) in colonne)
          (tabella, colonna):
              grezzo.select('SELECT $colonna AS v FROM $tabella').single['v']
                  as String?,
      };
    } finally {
      grezzo.close();
    }
  }

  int versione({String? chiave, File? da}) {
    final grezzo = sqlite.sqlite3.open((da ?? file).path);
    impostaChiave(grezzo, chiave);
    try {
      return grezzo.select('PRAGMA user_version').single.values.single as int;
    } finally {
      grezzo.close();
    }
  }

  Map<(String, String), String> attese() => {
    for (final MapEntry(:key, :value) in vecchie.entries)
      key: value.substring(0, 10),
  };

  Future<void> migra([String? chiave]) async {
    final db = apri(chiave);
    await db.select(db.transazioni).get();
    await db.close();
  }

  test('giorni a 10 lettere, istanti invariati, copia verificata', () async {
    await preparaVersione19();
    await migra();
    expect(versione(), 21);
    expect(leggi(vecchie.keys), attese());
    expect(leggi(istanti.keys), istanti);
    // La copia è il database di prima, intatto.
    expect(versione(da: copia()), 19);
    expect(leggi(vecchie.keys, da: copia()), vecchie);
    expect(File('${copia().path}.tmp').existsSync(), isFalse);
  });

  test('i giorni si leggono uguali in Drift', () async {
    await preparaVersione19();
    final db = apri();
    addTearDown(db.close);
    final t = await db.select(db.transazioni).getSingle();
    final r = await db.select(db.ricorrenze).getSingle();
    final c = await db.select(db.collegamentiBanca).getSingle();
    expect(t.data, DateTime(2027, 1, 1));
    expect([r.inizio, r.fine], [DateTime(2027, 3, 28), DateTime(2027, 12, 31)]);
    expect(c.dataInizio, DateTime(2026, 12, 31));
  });

  test('si può rifare: una seconda volta non cambia nulla', () async {
    await preparaVersione19();
    await migra();
    final grezzo = sqlite.sqlite3.open(file.path);
    grezzo.execute('PRAGMA user_version = 19');
    grezzo.close();
    await migra();
    expect(versione(), 21);
    expect(leggi(vecchie.keys), attese());
    expect(leggi(istanti.keys), istanti);
  });

  test('con la sincronizzazione attiva non scrive in sinc_registro', () async {
    await preparaVersione19(sinc: true);
    int righe() {
      final grezzo = sqlite.sqlite3.open(file.path);
      try {
        return grezzo
                .select('SELECT count(*) AS n FROM sinc_registro')
                .single['n']
            as int;
      } finally {
        grezzo.close();
      }
    }

    final prima = righe();
    final db = apri();
    await db.select(db.transazioni).get();
    expect(righe(), prima);
    expect(leggi(vecchie.keys), attese());
    // Dopo la migrazione i trigger tornano a lavorare.
    final conto = (await db.select(db.conti).getSingle()).id;
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 2),
      importo: -1,
    );
    await db.close();
    expect(righe(), greaterThan(prima));
  });

  test('un errore a metà lascia il database alla versione 19', () async {
    await preparaVersione19();
    final grezzo = sqlite.sqlite3.open(file.path);
    grezzo.execute(
      'CREATE TRIGGER blocca BEFORE UPDATE ON storico_banca '
      "BEGIN SELECT RAISE(ABORT, 'prova'); END",
    );
    grezzo.close();
    final db = apri();
    await expectLater(db.select(db.transazioni).get(), throwsA(anything));
    await db.close();
    expect(versione(), 19);
    expect(leggi(vecchie.keys), vecchie);
    // La copia fatta prima resta, e al tentativo dopo si tiene quella.
    expect(versione(da: copia()), 19);
    final ripara = sqlite.sqlite3.open(file.path);
    ripara.execute('DROP TRIGGER blocca');
    ripara.close();
    await migra();
    expect(versione(), 21);
    expect(leggi(vecchie.keys), attese());
    expect(leggi(vecchie.keys, da: copia()), vecchie);
  });

  test('budget protetto: migra dopo lo sblocco, copia cifrata', () async {
    final chiave = 'ab' * 32;
    await preparaVersione19(chiave: chiave);
    await migra(chiave);
    expect(versione(chiave: chiave), 21);
    expect(leggi(vecchie.keys, chiave: chiave), attese());
    expect(leggi(istanti.keys, chiave: chiave), istanti);
    expect(versione(chiave: chiave, da: copia()), 19);
    expect(leggi(vecchie.keys, chiave: chiave, da: copia()), vecchie);
    // Senza la chiave la copia non si legge.
    expect(() => versione(da: copia()), throwsA(anything));
  });
}
