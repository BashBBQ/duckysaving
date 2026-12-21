// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/dialoghi.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final larghezza in [1280.0, 400.0]) {
    testWidgets('spesa senza conti: "Crea nuovo conto" ($larghezza)', (
      tester,
    ) async {
      tester.view.physicalSize = Size(larghezza, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      final stato = StatoApp(db);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => apriNuovaTransazione(context),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('apri'));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.byKey(const Key('crea-conto')), findsOneWidget);
      await tester.tap(find.byKey(const Key('crea-conto')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Nuovo conto'), findsWidgets);
    });
  }
}
