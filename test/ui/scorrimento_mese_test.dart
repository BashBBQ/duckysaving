// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/formati.dart';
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

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('telefono: lo scorrimento orizzontale cambia mese', (
    tester,
  ) async {
    await avvia(tester, const Size(400, 800));
    final lista = find.byType(ReorderableListView);
    void mese(Mese m) => expect(find.text(titoloMese(m)), findsOneWidget);

    await tester.drag(lista, const Offset(200, 0));
    await attendi(tester);
    mese(meseEsempio.precedente);

    await tester.drag(lista, const Offset(-200, 0));
    await attendi(tester);
    mese(meseEsempio);

    // Gesto breve ma rapido.
    await tester.fling(lista, const Offset(-60, 0), 1000);
    await attendi(tester);
    mese(meseEsempio.successivo);
  });

  testWidgets(
    'telefono: scorrimento breve, verticale o lungo non cambia mese',
    (tester) async {
      await avvia(tester, const Size(400, 800));
      final lista = find.byType(ReorderableListView);

      await tester.timedDrag(
        lista,
        const Offset(50, 0),
        const Duration(seconds: 1),
      );
      await tester.drag(lista, const Offset(40, -200));
      await attendi(tester);

      // Dopo una pressione lunga il gesto trascina la riga.
      final gesto = await tester.startGesture(tester.getCenter(lista));
      await tester.pump(const Duration(seconds: 1));
      await gesto.moveBy(const Offset(200, 0));
      await tester.pump();
      await gesto.up();
      await attendi(tester);

      expect(find.text(titoloMese(meseEsempio)), findsOneWidget);
    },
  );

  testWidgets('desktop: lo scorrimento orizzontale non cambia mese', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    await tester.dragFrom(const Offset(700, 500), const Offset(300, 0));
    await attendi(tester);
    expect(find.text(titoloMese(meseEsempio)), findsOneWidget);
  });
}
