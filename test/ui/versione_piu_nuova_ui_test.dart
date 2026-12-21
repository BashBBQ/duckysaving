// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:typed_data';

import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/l10n/lingua_scelta.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/password.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../dati/archivio_budget_test.dart' show archivioIn;

const _italiano =
    'Questo budget è stato aggiornato da una versione più recente di '
    'DuckySaving. Aggiorna l\'app per aprirlo.';
const _inglese =
    'This budget was updated by a newer version of DuckySaving. Update the '
    'app to open it.';

void main() {
  late Directory cartella;
  late ArchivioBudget archivio;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('duckysaving');
    archivio = archivioIn(cartella);
  });
  tearDown(() {
    try {
      cartella.deleteSync(recursive: true);
    } on FileSystemException {
      // ignorato
    }
  });

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Crea il budget [nome] e ne porta il file a una versione più nuova.
  Future<VoceBudget> creaTroppoNuovo(String nome) async {
    final voce = await archivio.crea(nome);
    final db = archivio.apri(voce);
    await caricaDatiEsempio(db);
    final schema = db.schemaVersion;
    await db.close();
    final grezzo = sqlite.sqlite3.open('${cartella.path}/${voce.file}.sqlite');
    grezzo.execute('PRAGMA user_version = ${schema + 1}');
    grezzo.close();
    return voce;
  }

  group('avvio con l\'ultimo budget troppo nuovo', () {
    for (final (lingua, testo, altro) in [
      (const Locale('it', 'IT'), _italiano, 'Il mio budget'),
      (const Locale('en', 'US'), _inglese, 'Il mio budget'),
    ]) {
      testWidgets('messaggio in ${lingua.languageCode} e altro budget', (
        tester,
      ) async {
        tester.platformDispatcher.localesTestValue = [lingua];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final nuovo = (await tester.runAsync(() async {
          final primo = await archivio.daAprire();
          final db = archivio.apri(primo);
          await db.creaConto('Cassa', TipoConto.contanti);
          await db.close();
          return creaTroppoNuovo('Futuro');
        }))!;
        final errore = (await tester.runAsync(() async {
          try {
            await archivio.apriConChiave(nuovo, null);
          } on BudgetDaVersionePiuNuova catch (e) {
            return e;
          }
          return null;
        }))!;

        VoceBudget? aperto;
        DatabaseDuckySaving? db;
        await tester.pumpWidget(
          SbloccoAvvio(
            archivio: archivio,
            budget: nuovo,
            nonApribile: errore,
            lingua: ScelteLingua.scelta,
            apri: (v, d, Uint8List? k) {
              aperto = v;
              db = d;
            },
          ),
        );
        await attendi(tester);
        expect(find.text('Futuro'), findsOneWidget);
        expect(find.text(testo), findsOneWidget);
        // Nessuna password da inserire, e non si propone di aprirlo comunque.
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Password errata.'), findsNothing);
        expect(find.text(altro), findsOneWidget);

        await tester.tap(find.text(altro));
        await attendi(tester);
        expect(aperto?.nome, altro);
        await tester.runAsync(() async => db?.close());
      });
    }

    testWidgets('scegliere un altro budget troppo nuovo mostra l\'errore', (
      tester,
    ) async {
      final (primo, futuro) = (await tester.runAsync(() async {
        final primo = await archivio.daAprire();
        return (primo, await creaTroppoNuovo('Futuro'));
      }))!;
      var chiamate = 0;
      await tester.pumpWidget(
        SbloccoAvvio(
          archivio: archivio,
          budget: primo,
          nonApribile: Exception('guasto'),
          apri: (v, d, k) => chiamate++,
        ),
      );
      await attendi(tester);
      expect(find.textContaining('guasto'), findsOneWidget);
      await tester.tap(find.text(futuro.nome));
      await attendi(tester);
      expect(chiamate, 0);
      expect(find.text(_italiano), findsOneWidget);
      expect(find.text(primo.nome), findsOneWidget);
    });
  });

  testWidgets('«I miei budget»: un budget troppo nuovo non si apre', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final primo = (await tester.runAsync(archivio.daAprire))!;
    final db = archivio.apri(primo);
    await tester.runAsync(() => caricaDatiEsempio(db));
    final futuro = (await tester.runAsync(() => creaTroppoNuovo('Futuro')))!;
    await tester.pumpWidget(
      DuckySavingApp(
        db: db,
        archivio: archivio,
        budget: primo,
        mese: meseEsempio,
      ),
    );
    await attendi(tester);

    await tester.tap(find.text(primo.nome));
    await attendi(tester);
    await tester.tap(find.text(futuro.nome));
    await attendi(tester);

    // Resta aperto il budget di prima, con l'errore in fondo all'elenco.
    expect(find.text(_italiano), findsOneWidget);
    expect(find.text('I miei budget'), findsOneWidget);
    expect(
      (await tester.runAsync(() => db.select(db.conti).get()))!,
      isNotEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 2));
  });
}
