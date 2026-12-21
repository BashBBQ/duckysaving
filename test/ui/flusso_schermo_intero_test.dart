// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/report/grafici_report.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'il pulsante apre il diagramma a tutto schermo, ruotato in verticale',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PulsanteFlussoPienoSchermo(
              titolo: 'Il flusso delle uscite',
              diagramma: SizedBox(key: Key('d'), height: 300),
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('d')), findsNothing);

      await tester.tap(find.text('Schermo intero'));
      await tester.pumpAndSettle();
      expect(find.byType(PaginaFlussoPienoSchermo), findsOneWidget);
      expect(find.text('Il flusso delle uscite'), findsOneWidget);
      expect(find.byKey(const Key('d')), findsOneWidget);
      // In verticale è ruotato: l'altezza a schermo è la larghezza del diagramma.
      expect(
        tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns,
        1,
      );

      await tester.tap(find.byTooltip('Raddrizza'));
      await tester.pump();
      expect(
        tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns,
        0,
      );

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byType(PaginaFlussoPienoSchermo), findsNothing);
    },
  );
}
