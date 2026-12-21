// SPDX-License-Identifier: GPL-3.0-or-later
// Gli aspetti: contrasto dei colori, schermate che si aprono, cambio al volo.
import 'dart:math';

import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/aspetto.dart';
import 'package:duckysaving/ui/guscio.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrasto(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatabaseDuckySaving db;

  setUp(() {
    SceltaAspetto.provaSoloMemoria();
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });
  tearDown(() async {
    await SceltaAspetto.imposta(Aspetto.classico);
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

  Future<void> avvia(WidgetTester tester, Size misura) async {
    tester.view.physicalSize = misura;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await attendi(tester);
  }

  for (final a in Aspetto.values) {
    final p = a.palette;
    test('i testi di ${a.name} si leggono sul loro fondo', () {
      for (final (nome, testo, fondo) in [
        ('testo', p.testo, p.fondo),
        ('testo su superficie', p.testo, p.superficie),
        ('testo su gruppo', p.testo, p.fondoGruppo),
        ('testo su totale', p.testo, p.fondoTotale),
        ('tenue', p.testoTenue, p.fondo),
        ('tenue su superficie', p.testoTenue, p.superficie),
        ('tenue su gruppo', p.testoTenue, p.fondoGruppo),
        ('accento', p.accento, p.superficie),
        ('accento sul fondo', p.accento, p.fondo),
        ('sopra accento', p.suAccento, p.accento),
        ('sopra avviso', p.suAccento, p.avviso),
        ('pulsante', p.suPrimario, p.primario),
        ('barra', p.barraTesto, p.barra),
        ('titolo barra', p.barraTitolo, p.barra),
        ('barra tenue', p.barraTestoTenue, p.barra),
        ('barra negativo', p.barraNegativo, p.barra),
        ('voce scelta', p.barraTitolo, p.barraSelezione),
        ('positivo', p.positivo, p.superficie),
        ('avviso', p.avviso, p.superficie),
        ('attenzione', p.attenzione, p.superficie),
        ('errore', p.errore, p.superficie),
        ('pastiglia positiva', p.accentoScuro, p.fondoSelezione),
        ('pastiglia zero', p.testoTenue, p.bordoLeggero),
        ('pastiglia negativa', p.avviso, p.fondoNegativo),
        ('semaforo verde', p.positivo, p.fondoPositivo),
        ('semaforo giallo', p.testoGiallo, p.fondoGiallo),
        ('riquadro avviso', p.accentoScuro, p.fondoAvviso),
      ]) {
        expect(
          contrasto(testo, fondo),
          greaterThanOrEqualTo(4.5),
          reason: nome,
        );
      }
    });

    for (final (dove, misura) in [
      ('desktop', const Size(1280, 900)),
      ('finestra piccola', const Size(800, 500)),
      ('telefono', const Size(390, 844)),
    ]) {
      testWidgets('${a.name} su $dove: le schermate si aprono', (tester) async {
        await SceltaAspetto.imposta(a);
        await avvia(tester, misura);
        final stato = StatoApp.leggi(tester.element(find.byType(Guscio)));
        for (final s in [
          Sezione.budget,
          Sezione.report,
          Sezione.transazioni,
          Sezione.ricorrenti,
        ]) {
          stato.sezione = s;
          await attendi(tester);
          expect(tester.takeException(), isNull, reason: s.name);
        }
      });
    }
  }

  test('i pulsanti con bordo seguono l\'aspetto', () async {
    await SceltaAspetto.imposta(Aspetto.notte);
    final lato = temaDuckySaving().outlinedButtonTheme.style!.side!;
    expect(lato.resolve({})!.color, paletteNotte.bordoPulsante);
  });

  testWidgets('la scelta dal menu cambia subito i colori', (tester) async {
    await avvia(tester, const Size(1280, 1400));
    Color barra() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(BarraLaterale),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    expect(barra(), paletteClassica.barra);

    await tester.tap(find.text('Aspetto: Classico'));
    await attendi(tester);
    await tester.tap(find.text('Paperella'));
    await attendi(tester);

    expect(barra(), palettePaperella.barra);
    expect(find.text('Aspetto: Paperella'), findsOneWidget);
  });

  for (final (a, chiave) in [
    (Aspetto.nebbia, 'barra-alta'),
    (Aspetto.notte, 'barra-icone'),
  ]) {
    testWidgets('${a.name}: si naviga dalla barra e dal menu', (tester) async {
      await SceltaAspetto.imposta(a);
      await avvia(tester, const Size(1280, 1400));
      final stato = StatoApp.leggi(tester.element(find.byType(Guscio)));
      expect(find.byType(BarraLaterale), findsNothing);
      await tester.tap(
        find.descendant(
          of: find.byKey(Key(chiave)),
          matching: find.text('Report'),
        ),
      );
      await attendi(tester);
      expect(stato.sezione, Sezione.report);

      // Il menu ha tutto il resto e si richiude quando si va altrove.
      await tester.tap(find.byIcon(Icons.menu));
      await attendi(tester);
      expect(find.textContaining('Aspetto: '), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(BarraLaterale),
          matching: find.text('Conto corrente'),
        ),
      );
      await attendi(tester);
      expect(stato.sezione, Sezione.transazioni);
      expect(find.byType(BarraLaterale), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a riquadri le categorie si riordinano trascinandole', (
    tester,
  ) async {
    await SceltaAspetto.imposta(Aspetto.notte);
    await avvia(tester, const Size(1280, 1400));
    Future<List<String>> ordine() async =>
        (await tester.runAsync(db.categorieOrdinate))!
            .map((e) => e.$2.nome)
            .toList();
    expect((await ordine()).take(2), ['Affitto', 'Bollette']);

    final maniglia = find.descendant(
      of: find.ancestor(
        of: find.text('Bollette'),
        matching: find.byType(Riquadro),
      ),
      matching: find.byIcon(Icons.drag_indicator),
    );
    final gesto = await tester.startGesture(tester.getCenter(maniglia));
    await tester.pump(const Duration(milliseconds: 100));
    await gesto.moveTo(tester.getCenter(find.text('Affitto')));
    await tester.pump(const Duration(milliseconds: 100));
    await gesto.up();
    await attendi(tester);
    expect((await ordine()).take(2), ['Bollette', 'Affitto']);
  });
}
