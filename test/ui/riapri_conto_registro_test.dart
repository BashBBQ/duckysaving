// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final larghezza in [1280.0, 400.0]) {
    testWidgets('registro di un conto chiuso: "Riapri conto" ($larghezza)', (
      tester,
    ) async {
      tester.view.physicalSize = Size(larghezza, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      late String id;
      await tester.runAsync(() async {
        await db.creaConto('Aperto', TipoConto.corrente);
        id = await db.creaConto('Vecchio', TipoConto.corrente, chiuso: true);
      });
      final stato = StatoApp(db)..apriConto(id);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: const MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SchermataTransazioni()),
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
      expect(find.byKey(const Key('riapri-conto')), findsOneWidget);
      await tester.tap(find.byKey(const Key('riapri-conto')));
      await attendi();
      final conto = await tester.runAsync(
        () => (db.select(db.conti)..where((c) => c.id.equals(id))).getSingle(),
      );
      expect(conto!.chiuso, isFalse);
      expect(find.byKey(const Key('riapri-conto')), findsNothing);
    });
  }
}
