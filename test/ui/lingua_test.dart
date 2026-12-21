// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/l10n/lingua_scelta.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;

  setUp(() {
    ScelteLingua.provaSoloMemoria();
    ScelteLingua.scelta.value = null;
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });
  tearDown(() async {
    Lingua.codice = 'it';
    await db.close();
  });

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> avvia(WidgetTester tester, {Locale? sistema}) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (sistema != null) {
      tester.platformDispatcher.localesTestValue = [sistema];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(
      DuckySavingApp(db: db, lingua: ScelteLingua.scelta),
    );
    await attendi(tester);
  }

  testWidgets('con la lingua del sistema in italiano l\'app è in italiano', (
    tester,
  ) async {
    await avvia(tester, sistema: const Locale('it', 'IT'));
    expect(find.text('Transazioni'), findsWidgets);
    expect(find.text('Lingua: Lingua del sistema'), findsOneWidget);
  });

  testWidgets('con un altro sistema l\'app è in inglese', (tester) async {
    await avvia(tester, sistema: const Locale('de', 'DE'));
    expect(find.text('Transactions'), findsWidgets);
    expect(find.text('Language: System language'), findsOneWidget);
  });

  testWidgets('si sceglie la lingua dal menu e cambia subito', (tester) async {
    await avvia(tester, sistema: const Locale('it', 'IT'));
    await tester.tap(find.text('Lingua: Lingua del sistema'));
    await attendi(tester);
    await tester.tap(find.text('English'));
    await attendi(tester);
    expect(ScelteLingua.scelta.value, 'en');
    expect(find.text('Transactions'), findsWidgets);
    expect(find.text('Language: English'), findsOneWidget);
    expect(Lingua.codice, 'en');

    await tester.tap(find.text('Language: English'));
    await attendi(tester);
    await tester.tap(find.text('Italiano'));
    await attendi(tester);
    expect(find.text('Lingua: Italiano'), findsOneWidget);
    expect(Lingua.codice, 'it');
  });
}
