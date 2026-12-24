// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/budget/schermata_budget.dart';
import 'package:duckysaving/ui/formati.dart';
import 'package:duckysaving/ui/report/report_mensili.dart';
import 'package:duckysaving/ui/report/schermata_report.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const avviso = Key('avviso-previsione');

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Widget app(StatoApp stato, Widget schermata) => AmbitoStato(
    stato: stato,
    child: MaterialApp(
      locale: const Locale('it'),
      localizationsDelegates: delegatiLocalizzazione,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: schermata),
    ),
  );

  Future<(DatabaseDuckySaving, StatoApp, String)> prepara(
    WidgetTester tester,
    Size misura,
  ) async {
    tester.view.physicalSize = misura;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    final conto = (await tester.runAsync(() async {
      final conto = await db.creaConto('Arancio', TipoConto.corrente);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2020),
        importo: 10000,
      );
      return conto;
    }))!;
    final stato = StatoApp(db);
    addTearDown(stato.dispose);
    return (db, stato, conto);
  }

  Future<void> affitto(DatabaseDuckySaving db, String conto, DateTime data) =>
      db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 25000,
        contoId: conto,
        beneficiario: 'Affitto',
        frequenza: Frequenza.unaVolta,
        prossima: data,
      );

  for (final (nome, misura) in [
    ('finestra larga', const Size(1400, 1000)),
    ('telefono', const Size(400, 860)),
  ]) {
    testWidgets('avviso nel Budget e scheda Previsione, $nome', (tester) async {
      final (db, stato, conto) = await prepara(tester, misura);
      await tester.pumpWidget(app(stato, const SchermataBudget()));
      await attendi(tester);
      expect(find.byKey(avviso), findsNothing);

      final adesso = DateTime.now();
      final domani = DateTime(adesso.year, adesso.month, adesso.day + 1);
      await tester.runAsync(() => affitto(db, conto, domani));
      await attendi(tester);
      final titolo = '«Arancio» va sotto zero il ${dataCompleta(domani)}';
      expect(find.text(titolo), findsOneWidget);

      await tester.tap(find.text(titolo));
      await attendi(tester);
      if (misura.width > 1000) {
        expect(stato.sezione, Sezione.report);
        await tester.pumpWidget(app(stato, const SchermataReport()));
        await attendi(tester);
        // Mese, periodo e filtri del Report qui non servono.
        expect(find.text('Periodo'), findsNothing);
      }
      expect(find.byType(ReportPrevisione), findsOneWidget);
      expect(find.text('Quanto avrai'), findsOneWidget);
      expect(find.text(titolo), findsOneWidget);
      expect(find.text('−150,00 €'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('toccando un conto si vedono le voci contate', (tester) async {
    final (db, stato, conto) = await prepara(tester, const Size(400, 860));
    final adesso = DateTime.now();
    final domani = DateTime(adesso.year, adesso.month, adesso.day + 1);
    await tester.runAsync(() async {
      await affitto(db, conto, domani);
      final altro = await db.creaConto('Deposito', TipoConto.corrente);
      await db.aggiungiTrasferimento(
        daContoId: altro,
        aContoId: conto,
        data: DateTime(adesso.year, adesso.month, adesso.day + 2),
        importo: 1000,
      );
    });
    await tester.pumpWidget(app(stato, const SchermataPrevisione()));
    await attendi(tester);
    await tester.tap(
      find.text('«Arancio» va sotto zero il ${dataCompleta(domani)}'),
    );
    await attendi(tester);
    final voci = find.byKey(const Key('voci-previsione'));
    Finder testo(String t) => find.descendant(of: voci, matching: find.text(t));
    expect(testo('Saldo di oggi'), findsOneWidget);
    expect(testo('Affitto'), findsOneWidget);
    expect(testo('${dataCompleta(domani)} · ricorrente'), findsOneWidget);
    expect(testo('−150,00 €'), findsOneWidget);
    expect(testo('Trasferimento da Deposito'), findsOneWidget);
    expect(testo('−140,00 €'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'avviso si nasconde fino al prossimo avvio', (tester) async {
    final (db, stato, conto) = await prepara(tester, const Size(1400, 1000));
    final adesso = DateTime.now();
    await tester.runAsync(
      () => affitto(
        db,
        conto,
        DateTime(adesso.year, adesso.month, adesso.day + 1),
      ),
    );
    await tester.pumpWidget(app(stato, const SchermataBudget()));
    await attendi(tester);
    expect(find.byKey(avviso), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(avviso),
        matching: find.byTooltip('Nascondi fino al prossimo avvio'),
      ),
    );
    await attendi(tester);
    expect(find.byKey(avviso), findsNothing);
  });

  testWidgets('il Budget non avvisa oltre il mese prossimo né se il conto è '
      'già sotto zero', (tester) async {
    final (db, stato, conto) = await prepara(tester, const Size(1400, 1000));
    final adesso = DateTime.now();
    await tester.runAsync(
      () => affitto(db, conto, DateTime(adesso.year, adesso.month + 2, 1)),
    );
    await tester.pumpWidget(app(stato, const SchermataBudget()));
    await attendi(tester);
    expect(find.byKey(avviso), findsNothing);
    await tester.runAsync(
      () => db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2020, 2),
        importo: -20000,
      ),
    );
    await attendi(tester);
    expect(find.byKey(avviso), findsNothing);
  });
}
