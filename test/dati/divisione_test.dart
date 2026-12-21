// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/filtro_report.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

final novembre = Mese(2026, 11);
final giorno = DateTime(2026, 11, 10);

/// Due categorie, un conto con 1.000 € e una spesa di 100 € divisa in 80 di
/// spesa e 20 di regali.
Future<({String conto, String spesa, String regali, String t, String gruppo})>
prepara(DatabaseDuckySaving db) async {
  final conto = await db.creaConto('Banca', TipoConto.corrente);
  final gruppo = await db.creaGruppo('Casa');
  final spesa = await db.creaCategoria(gruppo, 'Spesa');
  final regali = await db.creaCategoria(gruppo, 'Regali');
  await db.impostaSaldoIniziale(conto, 100000, DateTime(2026, 11, 1));
  await db.assegna(spesa, novembre, 30000);
  await db.assegna(regali, novembre, 5000);
  final t = await db.aggiungiTransazione(
    contoId: conto,
    data: giorno,
    importo: -10000,
    beneficiario: 'Coop',
    parti: [
      NuovaParte(categoriaId: spesa, importo: -8000),
      NuovaParte(categoriaId: regali, importo: -2000, nota: 'compleanno'),
    ],
  );
  return (conto: conto, spesa: spesa, regali: regali, t: t, gruppo: gruppo);
}

Future<void> controllaBudget(
  DatabaseDuckySaving db,
  String spesa,
  String regali,
) async {
  final r = await db.budgetDelMese(novembre);
  expect(r.voce(spesa)!.speso, 8000);
  expect(r.voce(regali)!.speso, 2000);
  expect(r.daAssegnare, 65000);
  expect(r.entrateMese, 100000);
  expect(r.numeroUsciteSenzaCategoria, 0);
  final saldo = (await db.saldiConti()).fold<int>(0, (s, c) => s + c.saldo);
  expect(r.totaleDisponibile + r.daAssegnare, saldo);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('Budget: ogni parte nella sua categoria, una volta sola', () async {
    final d = await prepara(db);
    await controllaBudget(db, d.spesa, d.regali);
    final t = (await db.select(db.transazioni).get()).firstWhere(
      (t) => t.id == d.t,
    );
    expect(t.categoriaId, isNull);
    expect(t.importo, -10000);
    expect(await db.daCategorizzare(), isEmpty);
  });

  test('Report, andamento e beneficiari coincidono con il Budget', () async {
    final d = await prepara(db);
    final report = (await db.reportPeriodo(novembre, novembre)).report;
    expect(report.uscite, 10000);
    expect(report.entrate, 0);
    expect(
      {for (final v in report.perCategoria) v.categoriaId: v.uscite},
      {d.spesa: 8000, d.regali: 2000},
    );
    final andamento = await db.andamentoMesi(novembre, novembre);
    expect(andamento.tabella.uscite.totale, 10000);
    expect(andamento.patrimonio.single.netto, 90000);
    final beneficiari = await db.beneficiariPeriodo(novembre, novembre);
    expect(beneficiari.totale, 10000);
    expect(beneficiari.voci.single.transazioni, 1);
    expect((await db.spesaPerMese(2026))[novembre]!.speso, 10000);
    final calendario = await db.calendarioDelMese(novembre);
    expect(calendario.movimenti.where((r) => r.divisa), hasLength(1));
    expect(calendario.calendario.giorni[9].variabile, 10000);
    final flusso = await db.reportPeriodo(novembre, novembre);
    expect(flusso.uscitePerConto[d.conto], {d.spesa: 8000, d.regali: 2000});
  });

  test('con un filtro per categoria conta solo la sua parte', () async {
    final d = await prepara(db);
    final filtro = FiltroReport(categorie: {d.regali});
    final report = (await db.reportPeriodo(
      novembre,
      novembre,
      filtro: filtro,
    )).report;
    expect(report.uscite, 2000);
    final beneficiari = await db.beneficiariPeriodo(
      novembre,
      novembre,
      filtro: filtro,
    );
    expect(beneficiari.totale, 2000);
    expect(beneficiari.righe.values.single.single.importo, -2000);
    final calendario = await db.calendarioDelMese(novembre, filtro: filtro);
    expect(calendario.movimenti.single.importo, -2000);
    expect(calendario.calendario.giorni[9].variabile, 2000);
  });

  test('elenco di una categoria, registro ed esportazione', () async {
    final d = await prepara(db);
    final righe = await db.movimentiCategoria(d.regali, novembre);
    expect(righe.single.importo, -2000);
    expect(righe.single.transazione.importo, -10000);
    final riga = (await db.registroConto(
      null,
      mese: novembre,
    )).firstWhere((r) => r.transazione.id == d.t);
    expect(
      testiRiga(lookupAppLocalizations(const Locale('it')), riga).categoria,
      'Divisa: Spesa, Regali',
    );
    expect(eUscitaSenzaCategoria(riga), isFalse);
    final parti = riga.perCategoria();
    expect(parti.map((r) => r.transazione.importo), [-8000, -2000]);
    expect(parti.map((r) => r.categoria), ['Spesa', 'Regali']);
    expect(parti.last.transazione.nota, 'compleanno');
  });

  test('un rimborso diviso non va in "Da assegnare"', () async {
    final d = await prepara(db);
    await db.aggiungiTransazione(
      contoId: d.conto,
      data: giorno,
      importo: 3000,
      parti: [
        NuovaParte(categoriaId: d.spesa, importo: 1000),
        NuovaParte(categoriaId: d.regali, importo: 2000),
      ],
      meseSuccessivo: true,
    );
    final r = await db.budgetDelMese(novembre);
    expect(r.entrateMese, 100000);
    expect(r.voce(d.spesa)!.speso, 7000);
    expect(r.voce(d.regali)!.speso, 0);
  });

  test('la spesa passata di "Riempi il budget" conta le parti', () async {
    final d = await prepara(db);
    final cambi = await db.anteprimaRiempimento(
      [d.spesa, d.regali],
      novembre.successivo,
      RiempimentoBudget.spesaMesePrecedente,
    );
    expect(
      {for (final c in cambi) c.categoriaId: c.nuovo},
      {d.spesa: 8000, d.regali: 2000},
    );
  });

  test('divisioni rifiutate', () async {
    final d = await prepara(db);
    final due = [
      NuovaParte(categoriaId: d.spesa, importo: -500),
      NuovaParte(categoriaId: d.regali, importo: -500),
    ];
    final altro = await db.creaConto('Contanti', TipoConto.contanti);
    final fuori = await db.creaConto(
      'Titoli',
      TipoConto.deposito,
      fuoriBudget: true,
    );
    await db.aggiungiTrasferimento(
      daContoId: d.conto,
      aContoId: altro,
      data: giorno,
      importo: 1000,
    );
    final tutte = await db.select(db.transazioni).get();
    for (final t in [
      tutte.firstWhere((t) => t.trasferimentoId != null && t.importo < 0),
      tutte.firstWhere((t) => t.saldoIniziale),
    ]) {
      await expectLater(
        db.impostaParti(t.id, due),
        throwsA(isA<OperazioneNonConsentita>()),
      );
    }
    await expectLater(
      db.aggiungiTransazione(
        contoId: fuori,
        data: giorno,
        importo: -1000,
        parti: due,
      ),
      throwsA(isA<OperazioneNonConsentita>()),
    );
    // Rifiutata, la transazione non resta a metà.
    expect(await db.select(db.transazioni).get(), hasLength(tutte.length));
    await expectLater(
      db.impostaParti(d.t, due),
      throwsA(isA<OperazioneNonConsentita>()),
    );
    await expectLater(
      db.categorizza(d.t, d.spesa),
      throwsA(isA<OperazioneNonConsentita>()),
    );
    await controllaBudget(db, d.spesa, d.regali);
  });

  test('modificare una divisa: la divisione resta se torna', () async {
    final d = await prepara(db);
    Future<void> modifica(
      int importo, {
      String? categoria,
      List<NuovaParte>? parti,
    }) => db.modificaTransazione(
      d.t,
      tipo: TipoMovimento.uscita,
      importo: importo,
      contoId: d.conto,
      data: giorno,
      beneficiario: 'Conad',
      categoriaId: categoria,
      parti: parti,
    );

    await modifica(10000);
    expect(await db.partiDi(d.t), hasLength(2));
    await expectLater(modifica(12000), throwsA(isA<OperazioneNonConsentita>()));
    final prima = (await db.partiDi(d.t)).map((p) => p.id).toList();
    await modifica(
      12000,
      parti: [
        NuovaParte(categoriaId: d.spesa, importo: -9000),
        NuovaParte(categoriaId: d.regali, importo: -3000),
      ],
    );
    expect((await db.partiDi(d.t)).map((p) => p.id), prima);
    await modifica(12000, categoria: d.spesa);
    expect(await db.partiDi(d.t), isEmpty);
    expect((await db.budgetDelMese(novembre)).voce(d.spesa)!.speso, 12000);
  });

  test('trasformata in trasferimento perde le parti', () async {
    final d = await prepara(db);
    final altro = await db.creaConto('Contanti', TipoConto.contanti);
    await db.modificaTransazione(
      d.t,
      tipo: TipoMovimento.trasferimento,
      importo: 10000,
      contoId: d.conto,
      versoContoId: altro,
      data: giorno,
    );
    expect(await db.select(db.partiTransazione).get(), isEmpty);
  });

  test('eliminando la transazione se ne vanno le parti', () async {
    final d = await prepara(db);
    await db.eliminaTransazione(d.t);
    expect(await db.select(db.partiTransazione).get(), isEmpty);
  });

  test('Annulla rimette la transazione eliminata con le sue parti', () async {
    final d = await prepara(db);
    await db.annulla.dimentica();
    await db.eliminaTransazione(d.t);
    expect(await db.annulla.annulla(), isTrue);
    await controllaBudget(db, d.spesa, d.regali);
    expect(await db.partiDi(d.t), hasLength(2));
  });

  test('eliminando un gruppo le parti passano alla destinazione', () async {
    final d = await prepara(db);
    final altro = await db.creaGruppo('Altro');
    final varie = await db.creaCategoria(altro, 'Varie');
    await db.eliminaGruppo(d.gruppo, destinazioneId: varie);
    expect((await db.partiDi(d.t)).map((p) => p.categoriaId), [varie, varie]);
    expect((await db.budgetDelMese(novembre)).voce(varie)!.speso, 10000);
  });

  test('migrazione: un database della 16 si può dividere', () async {
    final cartella = Directory.systemTemp.createTempSync('divisione');
    addTearDown(() => cartella.deleteSync(recursive: true));
    final file = File('${cartella.path}/v16.sqlite');
    final s = sqlite.sqlite3.open(file.path);
    s.execute(File('test/dati/schemi/v16.sql').readAsStringSync());
    s.execute('''
      INSERT INTO conti (id, nome, tipo) VALUES ('c', 'Banca', 'corrente');
      INSERT INTO gruppi_categorie (id, nome) VALUES ('g', 'Casa');
      INSERT INTO categorie (id, gruppo_id, nome) VALUES ('a', 'g', 'A');
      INSERT INTO categorie (id, gruppo_id, nome) VALUES ('b', 'g', 'B');
      INSERT INTO transazioni (id, conto_id, data, importo, categoria_id)
        VALUES ('t', 'c', '2026-11-10T00:00:00.000', -1000, 'a');
      CREATE TABLE sinc_info (chiave TEXT NOT NULL PRIMARY KEY, valore TEXT);
      CREATE TABLE sinc_registro (n INTEGER PRIMARY KEY AUTOINCREMENT,
        dispositivo TEXT NOT NULL, numero INTEGER, ora INTEGER NOT NULL,
        tabella TEXT NOT NULL, chiave TEXT NOT NULL, colonna TEXT,
        valore TEXT);
      INSERT INTO sinc_info VALUES ('dispositivo', 'io');
      PRAGMA user_version = 16;
    ''');
    s.close();
    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(vecchio.close);
    expect((await vecchio.budgetDelMese(novembre)).voce('a')!.speso, 1000);
    await vecchio.impostaParti('t', const [
      NuovaParte(categoriaId: 'a', importo: -600),
      NuovaParte(categoriaId: 'b', importo: -400),
    ]);
    expect((await vecchio.budgetDelMese(novembre)).voce('b')!.speso, 400);
    // Anche a sincronizzazione spenta le parti finiscono nel registro.
    final registrate = await vecchio
        .customSelect(
          "SELECT count(*) AS n FROM sinc_registro "
          "WHERE tabella = 'parti_transazione'",
        )
        .getSingle();
    expect(registrate.read<int>('n'), 2);
  });

  group('sincronizzazione', () {
    late Directory tmp;
    late CartellaLocale cartella;
    late DatabaseDuckySaving altro;
    late RegistroSinc ra;
    late RegistroSinc rb;

    Future<void> attendi() =>
        Future<void>.delayed(const Duration(milliseconds: 5));

    Future<void> allinea() async {
      for (var i = 0; i < 2; i++) {
        await ra.ricevi(cartella);
        await ra.invia(cartella, nomeBudget: 'Casa');
        await rb.ricevi(cartella);
        await rb.invia(cartella);
      }
    }

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('divisione_sinc');
      cartella = CartellaLocale(tmp.path);
      altro = DatabaseDuckySaving(NativeDatabase.memory());
      ra = RegistroSinc(db);
      rb = RegistroSinc(altro);
    });
    tearDown(() async {
      await altro.close();
      await tmp.delete(recursive: true);
    });

    Future<
      ({String conto, String spesa, String regali, String t, String gruppo})
    >
    collega() async {
      final d = await prepara(db);
      final info = await ra.attiva(tmp.path);
      await ra.invia(cartella, nomeBudget: 'Casa');
      await rb.attiva(tmp.path, budgetId: info.budgetId);
      await allinea();
      return d;
    }

    test('le parti arrivano sull\'altro dispositivo', () async {
      final d = await collega();
      await controllaBudget(altro, d.spesa, d.regali);
      await attendi();
      await altro.eliminaTransazione(d.t);
      await allinea();
      expect(await db.select(db.partiTransazione).get(), isEmpty);
    });

    test('parti aggiunte a una transazione eliminata altrove', () async {
      final d = await collega();
      await db.impostaParti(d.t, const [], categoriaId: d.spesa);
      await allinea();
      await attendi();
      await altro.eliminaTransazione(d.t);
      await attendi();
      await db.impostaParti(d.t, [
        NuovaParte(categoriaId: d.spesa, importo: -5000),
        NuovaParte(categoriaId: d.regali, importo: -5000),
      ]);
      await allinea();
      for (final x in [db, altro]) {
        expect(await x.select(x.partiTransazione).get(), isEmpty);
      }
    });

    test('chi aveva saltato le parti le rilegge', () async {
      final d = await collega();
      // Come lascia le cose la versione di prima: modifiche segnate come
      // lette ma non applicate.
      await altro.customStatement(
        "INSERT INTO sinc_info VALUES ('applica', '1')",
      );
      await altro.customStatement('DELETE FROM parti_transazione');
      await altro.customStatement(
        "DELETE FROM sinc_registro WHERE tabella = 'parti_transazione'",
      );
      await altro.customStatement(
        "DELETE FROM sinc_info WHERE chiave = 'applica'",
      );
      await rb.ricevi(cartella);
      expect(await altro.partiDi(d.t), isEmpty);
      await rb.rileggi('parti_transazione');
      await rb.ricevi(cartella);
      await controllaBudget(altro, d.spesa, d.regali);
    });
  });
}
