// SPDX-License-Identifier: GPL-3.0-or-later
// Finestre del Budget aperte mentre il database cambia sotto, per esempio per
// la sincronizzazione.
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/dialoghi.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> attendi(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const mese = Mese(2026, 11);
  late DatabaseDuckySaving db;
  late String categoria;

  /// Apre con "apri" la finestra [mostra] su una categoria con 100 euro.
  Future<void> prepara(
    WidgetTester tester,
    Future<void> Function(BuildContext, RiepilogoBudget) mostra,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    final riepilogo = (await tester.runAsync(() async {
      categoria = await db.creaCategoria(await db.creaGruppo('Casa'), 'Spesa');
      await db.assegna(categoria, mese, 10000);
      return db.budgetDelMese(mese);
    }))!;
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db, mese: mese),
        child: MaterialApp(
          locale: const Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => mostra(context, riepilogo),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await attendi(tester);
  }

  Future<void> azioni(WidgetTester tester) =>
      prepara(tester, (context, r) async {
        final c = (await db.categorieOrdinate()).single.$2;
        if (!context.mounted) return;
        await mostraAzioniCategoria(context, c, r.voce(categoria)!);
      });

  Future<void> assegnaDenaro(WidgetTester tester) =>
      prepara(tester, (context, r) async {
        final categorie = await db.categorieOrdinate();
        if (!context.mounted) return;
        await mostraAssegna(context, r, categorie);
      });

  Future<void> daAltroDispositivo(WidgetTester tester) =>
      tester.runAsync(() => db.assegna(categoria, mese, 25000));

  Future<int> assegnato(WidgetTester tester) async => (await tester.runAsync(
    () async => (await db.budgetDelMese(mese)).voce(categoria)!.assegnato,
  ))!;

  Future<void> premi(WidgetTester tester, String testo) async {
    final tasto = find.widgetWithText(FilledButton, testo);
    await tester.ensureVisible(tasto);
    await tester.tap(tasto);
    await attendi(tester);
  }

  testWidgets('rinominando non si riscrive il vecchio assegnato', (
    tester,
  ) async {
    await azioni(tester);
    await daAltroDispositivo(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Spesa'), 'Cibo');
    await premi(tester, 'Salva');
    expect(await assegnato(tester), 25000);
  });

  testWidgets('"+10" parte dall\'assegnato di adesso', (tester) async {
    await azioni(tester);
    await daAltroDispositivo(tester);
    await tester.enterText(find.byKey(const Key('assegnato')), '+10');
    await premi(tester, 'Salva');
    expect(await assegnato(tester), 26000);
  });

  testWidgets('"+10" calcolato con Invio parte dall\'assegnato di adesso', (
    tester,
  ) async {
    await azioni(tester);
    await daAltroDispositivo(tester);
    await tester.enterText(find.byKey(const Key('assegnato')), '+10');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await premi(tester, 'Salva');
    expect(await assegnato(tester), 26000);
  });

  testWidgets('un importo scritto per intero sostituisce', (tester) async {
    await azioni(tester);
    await daAltroDispositivo(tester);
    await tester.enterText(find.byKey(const Key('assegnato')), '40');
    await premi(tester, 'Salva');
    expect(await assegnato(tester), 4000);
  });

  testWidgets('"Assegna" somma all\'assegnato di adesso', (tester) async {
    await assegnaDenaro(tester);
    await daAltroDispositivo(tester);
    await tester.enterText(find.byType(TextFormField), '10');
    await premi(tester, 'Assegna');
    expect(await assegnato(tester), 26000);
  });

  testWidgets('salvataggio fallito: messaggio e finestra aperta', (
    tester,
  ) async {
    await assegnaDenaro(tester);
    await tester.runAsync(() async {
      await db.assegna(categoria, mese, 0);
      await (db.delete(
        db.categorie,
      )..where((c) => c.id.equals(categoria))).go();
    });
    await tester.enterText(find.byType(TextFormField), '10');
    await premi(tester, 'Assegna');
    expect(find.textContaining('Operazione non riuscita'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
