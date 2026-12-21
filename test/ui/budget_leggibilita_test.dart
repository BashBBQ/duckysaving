// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;
  late IdEsempio id;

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

  Future<void> avvia(
    WidgetTester tester, {
    Size dimensione = const Size(1280, 900),
    Future<void> Function()? prima,
  }) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      id = await caricaDatiEsempio(db);
      await prima?.call();
    });
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await attendi(tester);
  }

  Future<void> sforaCasa() => db.aggiungiTransazione(
    contoId: id.conti['Conto corrente']!,
    data: DateTime(2026, 11, 20),
    importo: -50000,
    categoriaId: id.categorie['Casa e igiene'],
    beneficiario: 'Negozio',
  );

  Iterable<Text> testi(WidgetTester tester) =>
      tester.widgetList<Text>(find.byType(Text));

  test('lo speso supera l\'assegnato solo se è maggiore', () {
    const base = VoceBudget(
      categoriaId: 'c',
      riportato: 0,
      assegnato: 10000,
      attivita: -10000,
    );
    expect(base.spesoOltreAssegnato, isFalse);
    const oltre = VoceBudget(
      categoriaId: 'c',
      riportato: 0,
      assegnato: 10000,
      attivita: -10001,
    );
    expect(oltre.spesoOltreAssegnato, isTrue);
  });

  test('assegnato negativo senza spese non è uno sforamento', () {
    const spostato = VoceBudget(
      categoriaId: 'c',
      riportato: 478001,
      assegnato: -341835,
      attivita: 0,
    );
    expect(spostato.spesoOltreAssegnato, isFalse);
    expect(spostato.disponibile, 136166);
    const conSpesa = VoceBudget(
      categoriaId: 'c',
      riportato: 0,
      assegnato: -100,
      attivita: -50,
    );
    expect(conSpesa.spesoOltreAssegnato, isTrue);
  });

  testWidgets('nomi dei gruppi più grandi e in grassetto delle categorie', (
    tester,
  ) async {
    await avvia(tester);
    final gruppo = tester.widget<Text>(find.text('Spese fisse')).style!;
    final categoria = tester.widget<Text>(find.text('Affitto')).style!;
    expect(gruppo.fontSize!, greaterThan(categoria.fontSize!));
    expect(gruppo.fontWeight, FontWeight.w700);
  });

  testWidgets('lo speso oltre l\'assegnato è in rosso', (tester) async {
    await avvia(tester, prima: sforaCasa);
    final riepilogo = await tester.runAsync(
      () => db.budgetDelMese(meseEsempio),
    );
    final attese = riepilogo!.voci.where((v) => v.spesoOltreAssegnato).length;
    expect(attese, greaterThan(0));
    final rossi = testi(tester).where((t) => t.style?.color == Colori.errore);
    expect(rossi, hasLength(attese));
  });

  testWidgets('categorie nascoste sotto il budget, con gli importi', (
    tester,
  ) async {
    await avvia(
      tester,
      prima: () => db.impostaNascosta(id.categorie['Regali di Natale']!, true),
    );
    expect(find.text('CATEGORIE NASCOSTE'), findsNothing);
    await tester.ensureVisible(find.text('Mostra categorie nascoste (1)'));
    await tester.pump();
    await tester.tap(find.text('Mostra categorie nascoste (1)'));
    await attendi(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('CATEGORIE NASCOSTE'), findsOneWidget);
    expect(find.text('Regali di Natale'), findsOneWidget);
    // Assegnato di novembre: 80,00 €.
    expect(find.textContaining('80,00'), findsWidgets);

    await tester.ensureVisible(find.text('Ripristina'));
    await tester.tap(find.text('Ripristina'));
    await attendi(tester);
    expect(find.text('CATEGORIE NASCOSTE'), findsNothing);
    expect(find.textContaining('categorie nascoste'), findsNothing);
  });

  testWidgets('le frecce dei mesi restano ferme cambiando mese', (
    tester,
  ) async {
    await avvia(tester);
    final avanti = find.byTooltip('Mese successivo');
    final posizioni = <double>[tester.getTopLeft(avanti).dx];
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Mese precedente'));
      await attendi(tester);
      posizioni.add(tester.getTopLeft(avanti).dx);
    }
    expect(find.text('Settembre 2026'), findsOneWidget);
    expect(posizioni.toSet(), hasLength(1));
  });

  testWidgets('con più mesi affiancati le frecce restano ferme e il titolo '
      'si legge per intero', (tester) async {
    await avvia(tester, dimensione: const Size(1800, 900));
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text('3'),
      ),
    );
    await attendi(tester);
    final avanti = find.byTooltip('Mese successivo');
    final posizioni = <double>[tester.getTopLeft(avanti).dx];
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byTooltip('Mese precedente'));
      await attendi(tester);
      posizioni.add(tester.getTopLeft(avanti).dx);
    }
    expect(posizioni.toSet(), hasLength(1));
    final titolo = find.textContaining(' – ');
    expect(titolo, findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'intestazione della tabella resta in alto scorrendo', (
    tester,
  ) async {
    await avvia(
      tester,
      prima: () async {
        final gruppo = await db.creaGruppo('Altro', ordine: 9);
        for (var i = 0; i < 30; i++) {
          await db.creaCategoria(gruppo, 'Voce $i', ordine: 100 + i);
        }
      },
    );
    final prima = tester.getTopLeft(find.text('CATEGORIA')).dy;
    await tester.drag(find.text('Affitto'), const Offset(0, -1200));
    await attendi(tester);
    final dopo = tester.getTopLeft(find.text('CATEGORIA')).dy;
    expect(find.text('ASSEGNATO'), findsOneWidget);
    expect(find.text('SPESO'), findsOneWidget);
    expect(find.text('DISPONIBILE'), findsOneWidget);
    expect(dopo, lessThan(prima));
    expect(dopo, lessThan(100));
  });

  testWidgets('sul telefono le categorie nascoste si aprono in fondo', (
    tester,
  ) async {
    await avvia(
      tester,
      dimensione: const Size(400, 800),
      prima: () => db.impostaNascosta(id.categorie['Regali di Natale']!, true),
    );
    final tasto = find.text('Mostra categorie nascoste (1)');
    final lista = find.descendant(
      of: find.byType(ReorderableListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(tasto, 300, scrollable: lista);
    await tester.tap(tasto);
    await attendi(tester);
    await tester.scrollUntilVisible(
      find.byTooltip('Ripristina Regali di Natale'),
      300,
      scrollable: lista,
    );
    expect(find.text('Regali di Natale'), findsOneWidget);
    expect(find.byTooltip('Ripristina Regali di Natale'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
