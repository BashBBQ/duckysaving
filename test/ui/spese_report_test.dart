// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/report.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/budget/spese_categoria.dart' show RigaSpesa;
import 'package:duckysaving/ui/report/schermata_report.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'le transazioni di una categoria sommano le sue uscite nel Report',
    () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final inizio = meseEsempio.precedente.precedente;
      final report = (await db.reportPeriodo(inizio, meseEsempio)).report;
      expect(report.perCategoria, isNotEmpty);
      for (final VoceReport voce in report.perCategoria) {
        final righe = await db.movimentiReportCategoria(
          voce.categoriaId,
          inizio,
          meseEsempio,
        );
        expect(-righe.fold<int>(0, (s, r) => s + r.importo), voce.uscite);
      }
    },
  );

  testWidgets('toccando una categoria nel Report si vedono le transazioni', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() => caricaDatiEsempio(db));
    final dati = (await tester.runAsync(
      () => db.reportPeriodo(meseEsempio, meseEsempio),
    ))!;
    final voce = dati.distribuzione(MisuraReport.speso).gruppi.first.voci.first;
    final nome = dati.nomeCategoria(voce.categoriaId, '');
    final stato = StatoApp(db)..mese = meseEsempio;
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: const Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SchermataReport()),
        ),
      ),
    );
    Future<void> attendi() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await attendi();
    await tester.tap(find.text('Speso'));
    await attendi();
    final riga = find.ancestor(
      of: find.text(nome).last,
      matching: find.byType(InkWell),
    );
    await tester.ensureVisible(riga.first);
    await tester.tap(riga.first);
    await attendi();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('$nome · '), findsOneWidget);
    expect(find.byType(RigaSpesa), findsWidgets);
  });
}
