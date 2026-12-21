// SPDX-License-Identifier: GPL-3.0-or-later
// Harness di misura delle prestazioni.
// Salvare come test/prestazioni/benchmark_test.dart e leggere il documento
// "Verifica delle prestazioni" per il protocollo.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

Future<int> minimoMs(Future<void> Function() azione, {int giri = 3}) async {
  var valore = 1 << 30;
  for (var i = 0; i < giri; i++) {
    final sw = Stopwatch()..start();
    await azione();
    sw.stop();
    if (sw.elapsedMilliseconds < valore) valore = sw.elapsedMilliseconds;
  }
  return valore;
}

Future<void> riempi(
  DatabaseDuckySaving db,
  String conto,
  List<String> categorie, {
  required int movimenti,
}) async {
  final righe = <TransazioniCompanion>[
    for (var i = 0; i < movimenti; i++)
      TransazioniCompanion.insert(
        id: 't$i',
        contoId: conto,
        data: DateTime(2019 + i ~/ 2400, 1 + (i ~/ 200) % 12, 1 + i % 27),
        importo: -1000 - i % 500,
        categoriaId: Value(categorie[i % categorie.length]),
        beneficiario: Value('Negozio ${i % 40}'),
      ),
  ];
  for (var i = 0; i < righe.length; i += 1000) {
    await db.batch(
      (b) => b.insertAll(
        db.transazioni,
        righe.sublist(i, (i + 1000).clamp(0, righe.length)),
      ),
    );
  }
}

Future<(DatabaseDuckySaving, String, List<String>, Directory)> prepara(
  int movimenti,
) async {
  final cartella = Directory.systemTemp.createTempSync('prestazioni');
  final file = File('${cartella.path}/b.sqlite');
  final db = DatabaseDuckySaving(NativeDatabase(file));
  final conto = await db.creaConto('Conto', TipoConto.corrente);
  final gruppo = await db.creaGruppo('Spese');
  final categorie = <String>[];
  for (var i = 0; i < 10; i++) {
    categorie.add(await db.creaCategoria(gruppo, 'C$i'));
  }
  await riempi(db, conto, categorie, movimenti: movimenti);
  return (db, conto, categorie, cartella);
}

void main() {
  test('query su file', () async {
    final (db, conto, categorie, cartella) = await prepara(19200);
    try {
      // Dallo schema 16 gli indici ci sono già: si tolgono per la misura
      // "senza".
      for (final nome in [
        'idx_transazioni_data',
        'idx_transazioni_conto_data',
        'idx_transazioni_categoria_data',
        'idx_transazioni_trasferimento',
        'idx_assegnazioni_mese',
      ]) {
        await db.customStatement('DROP INDEX IF EXISTS $nome');
      }
      await db.registroConto(conto);
      final prima = <String, int>{
        'registro conto': await minimoMs(() async => db.registroConto(conto)),
        'registro tutti': await minimoMs(() async => db.registroConto(null)),
        'calendario mese': await minimoMs(
          () async => db.calendarioDelMese(const Mese(2026, 11)),
        ),
        'spese categoria': await minimoMs(
          () async => db.movimentiCategoria(categorie[3], const Mese(2026, 11)),
        ),
        'tre mesi budget': await minimoMs(
          () async => db.budgetDeiMesi(const Mese(2026, 10), 3, [categorie]),
        ),
      };
      // ignore: avoid_print
      print('SENZA INDICI: $prima');
      // ignore: avoid_print
      print(
        'piano: ${await pianoDi(db, "SELECT * FROM transazioni "
        "WHERE conto_id = 'x' ORDER BY data DESC, importo DESC")}',
      );
    } finally {
      await db.close();
    }

    final grezzo = sqlite3.sqlite3.open('${cartella.path}/b.sqlite');
    for (final sql in [
      'CREATE INDEX idx_transazioni_data ON transazioni(data)',
      'CREATE INDEX idx_transazioni_conto_data ON transazioni(conto_id, data)',
      'CREATE INDEX idx_transazioni_categoria_data '
          'ON transazioni(categoria_id, data)',
      'CREATE INDEX idx_assegnazioni_mese ON assegnazioni(mese)',
      'CREATE INDEX idx_transazioni_trasferimento '
          'ON transazioni(trasferimento_id)',
    ]) {
      grezzo.execute(sql);
    }
    grezzo.close();

    final dopoDb = DatabaseDuckySaving(
      NativeDatabase(File('${cartella.path}/b.sqlite')),
    );
    try {
      await dopoDb.registroConto(conto);
      final dopo = <String, int>{
        'registro conto': await minimoMs(
          () async => dopoDb.registroConto(conto),
        ),
        'registro tutti': await minimoMs(
          () async => dopoDb.registroConto(null),
        ),
        'calendario mese': await minimoMs(
          () async => dopoDb.calendarioDelMese(const Mese(2026, 11)),
        ),
        'spese categoria': await minimoMs(
          () async =>
              dopoDb.movimentiCategoria(categorie[3], const Mese(2026, 11)),
        ),
        'tre mesi budget': await minimoMs(
          () async =>
              dopoDb.budgetDeiMesi(const Mese(2026, 10), 3, [categorie]),
        ),
      };
      // ignore: avoid_print
      print('CON INDICI: $dopo');
      // ignore: avoid_print
      print(
        'piano: ${await pianoDi(dopoDb, "SELECT * FROM transazioni "
        "WHERE conto_id = 'x' ORDER BY data DESC, importo DESC")}',
      );
    } finally {
      await dopoDb.close();
      cartella.deleteSync(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('backup', () async {
    final (db, conto, categorie, cartella) = await prepara(19200);
    try {
      final uscita = File('${cartella.path}/copia.sqlite');
      final sw = Stopwatch()..start();
      await db.customStatement('VACUUM INTO ?', [uscita.path]);
      sw.stop();
      // ignore: avoid_print
      print(
        'backup: ${sw.elapsedMilliseconds} ms, '
        '${uscita.lengthSync() ~/ 1024} KiB',
      );
    } finally {
      await db.close();
      cartella.deleteSync(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  for (final caso in [
    (righe: 50, larghezza: 400.0),
    (righe: 2000, larghezza: 400.0),
    (righe: 2000, larghezza: 1280.0),
  ]) {
    testWidgets('interfaccia con ${caso.righe} righe, ${caso.larghezza} px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(caso.larghezza, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late DatabaseDuckySaving db;
      late String conto;
      late Directory cartella;
      await tester.runAsync(() async {
        final pronto = await prepara(caso.righe);
        db = pronto.$1;
        conto = pronto.$2;
        cartella = pronto.$4;
      });

      final stato = StatoApp(db)..apriConto(conto);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: const MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SchermataTransazioni()),
          ),
        ),
      );
      // Costruisce finché le righe non ci sono: somma dei soli fotogrammi.
      var costruzione = 0;
      var fotogrammi = 0;
      while (find.textContaining('Negozio').evaluate().isEmpty &&
          fotogrammi < 20) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        final sw = Stopwatch()..start();
        await tester.pump();
        sw.stop();
        costruzione += sw.elapsedMilliseconds;
        fotogrammi++;
      }
      final widget = tester.allWidgets.length;

      // Riscaldamento: un inserimento e un fotogramma non misurati, così la
      // misura non include la compilazione iniziale dei percorsi di codice.
      await tester.runAsync(() async {
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime.now(),
          importo: -777,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 90));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();

      // Una modifica: la data è oggi, quindi la riga è in cima. Il debounce di
      // Osserva (80 ms) avanza solo con pump a durata; poi si lascia finire la
      // query e si cronometra un solo fotogramma.
      await tester.runAsync(() async {
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime.now(),
          importo: -4242,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 90));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      final sw = Stopwatch()..start();
      await tester.pump();
      sw.stop();
      final ricostruzione = sw.elapsedMilliseconds;
      const tentativi = 1;
      expect(find.textContaining('42,42'), findsWidgets);
      if (caso.righe == 2000) {
        expect(ricostruzione, lessThanOrEqualTo(100));
      }
      // ignore: avoid_print
      print(
        'righe ${caso.righe}, larghezza ${caso.larghezza}: $widget widget, costruzione '
        '$costruzione ms in $fotogrammi fotogrammi, '
        'ricostruzione $ricostruzione ms in $tentativi fotogrammi, '
        'nuova riga: ${find.textContaining('42,42').evaluate().length}',
      );

      await tester.runAsync(db.close);
      cartella.deleteSync(recursive: true);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

Future<List<String>> pianoDi(DatabaseDuckySaving db, String sql) async => [
  for (final r in await db.customSelect('EXPLAIN QUERY PLAN $sql').get())
    r.read<String>('detail'),
];
