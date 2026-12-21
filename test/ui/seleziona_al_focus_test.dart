// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/barra_operatori.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final sempre in [false, true]) {
    testWidgets('il campo importo seleziona tutto al focus (barra: $sempre)', (
      tester,
    ) async {
      final c = TextEditingController(text: '12,50');
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: CampoConOperatori(
              controller: c,
              sempre: sempre,
              builder: (t) =>
                  TextField(controller: c, autofocus: true, keyboardType: t),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(c.selection.start, 0);
      expect(c.selection.end, 5);

      await tester.enterText(find.byType(TextField), '7');
      expect(c.text, '7');
    });
  }
}
