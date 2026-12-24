// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/ui/report/schermata_report.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Report in inglese: schede, periodi e spiegazioni', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() => caricaDatiEsempio(db));
    final stato = StatoApp(db)..mese = meseEsempio;
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: const Locale('en'),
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
    expect(find.text('Where the money goes'), findsWidgets);
    expect(find.text('Payees'), findsWidgets);
    expect(find.text('Trend'), findsOneWidget);
    expect(find.text('Net worth'), findsOneWidget);
    expect(find.text('Single month'), findsOneWidget);
    expect(find.text('Assigned'), findsOneWidget);
    // Con «Assigned» si vede anche lo speso.
    expect(find.text('spent in categories'), findsOneWidget);
    expect(find.text('The flow of expenses'), findsWidgets);
    expect(find.text('Item by item'), findsOneWidget);
    expect(find.text('Dove vanno i soldi'), findsNothing);

    await tester.tap(find.text('Trend'));
    await attendi();
    expect(find.text('How spending changes'), findsOneWidget);
    expect(find.text('Month by month'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
  });
}
