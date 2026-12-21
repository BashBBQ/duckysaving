// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> avvia(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await attendi(tester);
  }

  Future<List<String?>> beneficiari() async => [
    for (final t in await db.select(db.transazioni).get()) t.beneficiario,
  ];

  test('beneficiari per il modulo, con l\'ultima categoria', () async {
    final id = await caricaDatiEsempio(db);
    final noti = await db.beneficiariPerModulo();
    final supermercato = noti.firstWhere((b) => b.nome == 'Supermercato');
    expect(supermercato.volte, 2);
    expect(supermercato.categoriaId, id.categorie['Spesa alimentare']);
    // Dal più usato.
    expect(noti.first.volte, greaterThanOrEqualTo(2));
  });

  test('rinominare un beneficiario in tutte le transazioni', () async {
    await caricaDatiEsempio(db);
    expect(await db.contaBeneficiario(' supermercato '), 2);
    final cambiate = await db.rinominaBeneficiario(
      'Supermercato',
      'Supermercato Coop',
    );
    expect(cambiate, 2);
    final nomi = await beneficiari();
    expect(nomi.where((n) => n == 'Supermercato Coop'), hasLength(2));
    expect(nomi, isNot(contains('Supermercato')));
  });

  test('"Mesi a scelta" parte dal mese scelto', () {
    const luglio = Mese(2026, 7);
    expect(
      PeriodoReport.aScelta.inizio(luglio, inizioScelto: const Mese(2025, 12)),
      const Mese(2025, 12),
    );
    expect(PeriodoReport.aScelta.inizio(luglio), luglio);
    expect(
      PeriodoReport.aScelta.inizio(luglio, inizioScelto: const Mese(2026, 9)),
      luglio,
    );
  });

  testWidgets(
    'il beneficiario si completa e propone la categoria; Esc chiude',
    (tester) async {
      await avvia(tester);
      final prima = (await tester.runAsync(beneficiari))!.length;
      await tester.tap(find.text('Contanti'));
      await attendi(tester);
      await tester.tap(find.text('Aggiungi transazione'));
      await attendi(tester);

      await tester.enterText(find.byKey(const Key('beneficiario')), 'super');
      await tester.pump();
      expect(find.byKey(const Key('proposta-supermercato')), findsOneWidget);
      await tester.tap(find.byKey(const Key('proposta-supermercato')));
      await attendi(tester);
      expect(find.text('Supermercato'), findsWidgets);
      expect(
        find.descendant(
          of: find.byType(DropdownButtonFormField<String?>),
          matching: find.textContaining('Spesa alimentare'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Disponibile in Spesa alimentare'),
        findsOneWidget,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await attendi(tester);
      expect(find.text('Nuova transazione'), findsNothing);
      expect(await tester.runAsync(beneficiari), hasLength(prima));
    },
  );

  testWidgets('rinominando un beneficiario si sceglie dove', (tester) async {
    await avvia(tester);
    await tester.tap(find.text('Conto corrente'));
    await attendi(tester);
    // Il trasferimento ha la sua icona.
    expect(find.byKey(const Key('icona-trasferimento')), findsWidgets);

    await tester.tap(find.text('Supermercato'));
    await attendi(tester);
    await tester.enterText(
      find.byKey(const Key('beneficiario')),
      'Supermercato Coop',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Salva modifiche'));
    await tester.tap(find.text('Salva modifiche'));
    await attendi(tester);
    expect(find.text('Rinominare il beneficiario?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rinomina-tutte')));
    await attendi(tester);

    final nomi = await tester.runAsync(beneficiari);
    expect(nomi!.where((n) => n == 'Supermercato Coop'), hasLength(2));
  });

  testWidgets('rinominare solo la transazione modificata', (tester) async {
    await avvia(tester);
    await tester.tap(find.text('Conto corrente'));
    await attendi(tester);
    await tester.tap(find.text('Supermercato'));
    await attendi(tester);
    await tester.enterText(
      find.byKey(const Key('beneficiario')),
      'Supermercato Coop',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Salva modifiche'));
    await tester.tap(find.text('Salva modifiche'));
    await attendi(tester);
    await tester.tap(find.byKey(const Key('rinomina-solo-questa')));
    await attendi(tester);

    final nomi = await tester.runAsync(beneficiari);
    expect(nomi!.where((n) => n == 'Supermercato Coop'), hasLength(1));
    expect(nomi.where((n) => n == 'Supermercato'), hasLength(1));
  });

  testWidgets('Report: patrimonio di partenza e mesi a scelta', (tester) async {
    await avvia(tester);
    await tester.tap(find.text('Report'));
    await attendi(tester);
    await tester.tap(find.text('Patrimonio'));
    await attendi(tester);
    // Il periodo parte da ottobre, il mese della prima transazione: prima
    // non c'era niente.
    expect(find.byKey(const Key('patrimonio-iniziale')), findsOneWidget);
    expect(find.text('a inizio ottobre 2026'), findsOneWidget);
    expect(find.text('Inizio ottobre 2026'), findsOneWidget);

    await tester.tap(find.text('Dodici mesi'));
    await attendi(tester);
    await tester.tap(find.text('Mesi a scelta…').last);
    await attendi(tester);
    expect(find.text('Primo mese del periodo'), findsOneWidget);
    await tester.tap(find.byTooltip('Anno precedente'));
    await tester.pump();
    await tester.tap(find.text('dic'));
    await attendi(tester);
    expect(find.text('Ultimo mese del periodo'), findsOneWidget);
    await tester.tap(find.text('lug'));
    await attendi(tester);
    expect(find.text('Dicembre 2025 – Luglio 2026'), findsOneWidget);
    expect(find.byKey(const Key('cambia-mesi')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
