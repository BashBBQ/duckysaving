// SPDX-License-Identifier: GPL-3.0-or-later
// Finestra «Copri eccesso»: suggerimento e conferma.
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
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

  testWidgets('copre l\'assegnato in eccesso con il suggerimento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    late String a, b;
    final riepilogo = (await tester.runAsync(() async {
      final g = await db.creaGruppo('Casa');
      a = await db.creaCategoria(g, 'Spesa');
      b = await db.creaCategoria(g, 'Extra', ordine: 1);
      final conto = await db.creaConto('Cassa', TipoConto.contanti);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 1),
        importo: 10000,
      );
      await db.assegna(a, mese, 12000);
      await db.assegna(b, mese, 3000);
      return db.budgetDelMese(mese);
    }))!;
    expect(riepilogo.daAssegnare, -5000);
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
                onPressed: () => mostraCopriEccesso(context, riepilogo),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await attendi(tester);
    expect(find.textContaining('Da coprire'), findsOneWidget);
    // Il suggerimento prende 50,00 dalla categoria con più disponibile.
    expect(find.text('50,00'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Copri eccesso'));
    await attendi(tester);
    final dopo = (await tester.runAsync(() => db.budgetDelMese(mese)))!;
    expect(dopo.daAssegnare, 0);
    expect(dopo.voce(a)!.assegnato, 7000);
    expect(dopo.voce(b)!.assegnato, 3000);
  });
}
