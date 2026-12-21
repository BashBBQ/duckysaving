// SPDX-License-Identifier: GPL-3.0-or-later
// "Come lo speso": nella finestra della categoria e nel menu sull'assegnato.
import 'package:drift/native.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:duckysaving/core/mese.dart';

const mese = Mese(2026, 11);

void main() {
  late DatabaseDuckySaving db;
  late String gruppo, spesa, ferma;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> assesta(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> avvia(WidgetTester tester, Size dimensione) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      gruppo = await db.creaGruppo('Casa');
      spesa = await db.creaCategoria(gruppo, 'Alimentari');
      ferma = await db.creaCategoria(gruppo, 'Ferma', ordine: 1);
      final conto = await db.creaConto('Cassa', TipoConto.contanti);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 3),
        importo: -1234,
        categoriaId: spesa,
      );
      await db.assegna(spesa, mese, 5000);
      await db.assegna(ferma, mese, 700);
    });
    await tester.pumpWidget(DuckySavingApp(db: db, mese: mese));
    await assesta(tester);
  }

  Future<int> assegnato(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => db.budgetDelMese(mese)))!
          .voce(id)!
          .assegnato;

  Finder campo(String id) => find.byKey(ValueKey('assegnato-$id'));

  Future<void> tastoDestro(WidgetTester tester, Finder f) async {
    await tester.tap(f, buttons: kSecondaryButton);
    await assesta(tester);
  }

  Future<void> scegli(WidgetTester tester, String voce) async {
    await tester.tap(find.text(voce).last);
    await assesta(tester);
  }

  testWidgets('desktop: tasto destro sull\'assegnato di una categoria', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    await tastoDestro(tester, campo(spesa));
    expect(find.text('Come il mese scorso'), findsOneWidget);
    expect(find.text('Media degli ultimi 3 mesi'), findsOneWidget);
    expect(find.text('Azzera'), findsOneWidget);
    await scegli(tester, 'Come lo speso');
    expect(await assegnato(tester, spesa), 1234);
    expect(await assegnato(tester, ferma), 700);
  });

  testWidgets('senza speso la voce «Come lo speso» non compare', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    await tastoDestro(tester, campo(ferma));
    expect(find.text('Come lo speso'), findsNothing);
    await scegli(tester, 'Azzera');
    expect(await assegnato(tester, ferma), 0);
  });

  testWidgets('gruppo: conferma e poi assegnato pari allo speso', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    await tastoDestro(tester, campo(gruppo));
    await scegli(tester, 'Come lo speso');
    expect(await assegnato(tester, spesa), 5000);
    await scegli(tester, 'Assegna');
    expect(await assegnato(tester, spesa), 1234);
    expect(await assegnato(tester, ferma), 0);
  });

  testWidgets('telefono: pressione lunga sul disponibile apre il menu', (
    tester,
  ) async {
    await avvia(tester, const Size(400, 800));
    await tester.longPress(campo(spesa));
    await assesta(tester);
    await scegli(tester, 'Come lo speso');
    expect(await assegnato(tester, spesa), 1234);
  });

  testWidgets('finestra della categoria: scorciatoia solo con speso', (
    tester,
  ) async {
    await avvia(tester, const Size(1280, 900));
    final scorciatoia =
        'Come lo speso: ${formattaImporto(1234, conValuta: true)}';
    await tester.tap(find.text('Alimentari'));
    await assesta(tester);
    await scegli(tester, scorciatoia);
    await scegli(tester, 'Salva');
    expect(await assegnato(tester, spesa), 1234);

    await tester.tap(find.text('Ferma'));
    await assesta(tester);
    expect(find.textContaining('Come lo speso'), findsNothing);
  });
}
