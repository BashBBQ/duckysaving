// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> avvia(WidgetTester tester, Size dimensione) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> controlla(WidgetTester tester) async {
    final r = (await tester.runAsync(() => db.budgetDelMese(meseEsempio)))!;
    final riga = find.byKey(const ValueKey('riga-totale'));
    expect(riga, findsOneWidget);
    expect(
      find.descendant(of: riga, matching: find.text('TOTALE')),
      findsOneWidget,
    );
    for (final c in [r.totaleAssegnato, r.totaleSpeso, r.totaleDisponibile]) {
      expect(
        find.descendant(
          of: riga,
          matching: find.text(formattaImporto(c, conValuta: true)),
        ),
        findsWidgets,
      );
    }
  }

  testWidgets('desktop: riga TOTALE con le somme delle categorie', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    await controlla(tester);
  });

  testWidgets('telefono: riga TOTALE con le somme delle categorie', (
    tester,
  ) async {
    await avvia(tester, const Size(400, 800));
    await controlla(tester);
  });
}
