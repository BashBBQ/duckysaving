// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart' show TipoConto;
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/schermo_protetto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget_test.dart' show archivioIn;

class _SchermoFinto implements SchermoProtetto {
  final chiamate = <bool>[];

  @override
  Future<void> imposta(bool attivo) async => chiamate.add(attivo);
}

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

  Future<void> attendi(WidgetTester tester, bool Function() finito) async {
    for (var i = 0; i < 1200 && !finito(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('schermo protetto e blocco automatico solo con la password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final schermo = _SchermoFinto();
    var ora = DateTime(2026, 12, 5, 10);
    final (casa, db, chiave) = (await tester.runAsync(() async {
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await db.creaConto('Cassa', TipoConto.contanti);
      final chiave = await archivio.proteggi(casa, db, 'password-giusta');
      return (casa, db, chiave);
    }))!;
    await tester.pumpWidget(
      DuckySavingApp(
        db: db,
        archivio: archivio,
        budget: casa,
        chiave: chiave,
        schermoProtetto: schermo,
        bloccoAutomatico: true,
        adesso: () => ora,
      ),
    );
    await tester.pump();
    expect(schermo.chiamate, [true]);

    // Poco tempo in background: nessun blocco.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    ora = ora.add(const Duration(minutes: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Password di "Casa"'), findsNothing);

    // Dopo l'attesa la password si chiede di nuovo, e non si può annullare.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    ora = ora.add(const Duration(minutes: 6));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Password di "Casa"'), findsOneWidget);
    expect(find.text('Annulla'), findsNothing);

    await tester.enterText(find.byType(EditableText), 'password-giusta');
    await tester.tap(find.text('Apri'));
    await attendi(
      tester,
      () => find.text('Password di "Casa"').evaluate().isEmpty,
    );
    expect(find.text('Password di "Casa"'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 2));
    // All'uscita la protezione si toglie.
    expect(schermo.chiamate.last, isFalse);
  });

  testWidgets('un budget senza password non protegge né blocca', (
    tester,
  ) async {
    final schermo = _SchermoFinto();
    var ora = DateTime(2026, 12, 5, 10);
    final (voce, db) = (await tester.runAsync(() async {
      final voce = await archivio.crea('Libero');
      return (voce, archivio.apri(voce));
    }))!;
    await tester.pumpWidget(
      DuckySavingApp(
        db: db,
        archivio: archivio,
        budget: voce,
        schermoProtetto: schermo,
        bloccoAutomatico: true,
        adesso: () => ora,
      ),
    );
    await tester.pump();
    expect(schermo.chiamate, [false]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    ora = ora.add(const Duration(hours: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.textContaining('Password di'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 2));
  });
}
