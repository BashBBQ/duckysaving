// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/ordine_spese.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('la pastiglia del disponibile dice a voce se è sforato', (
    tester,
  ) async {
    final h = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Column(
          children: [
            PastigliaImporto(testo: '-5,00 €', centesimi: -500),
            PastigliaImporto(testo: '5,00 €', centesimi: 500),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('-5,00 €, sforato'), findsOneWidget);
    expect(find.bySemanticsLabel('5,00 €'), findsOneWidget);
    h.dispose();
  });

  testWidgets('l\'ordinamento delle spese è un pulsante con stato', (
    tester,
  ) async {
    final h = tester.ensureSemantics();
    OrdineSpese? scelto;
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: IntestazioneOrdineSpese(
            ordine: const OrdineSpese(),
            onCambia: (o) => scelto = o,
          ),
        ),
      ),
    );
    final attiva = find.bySemanticsLabel(
      RegExp(r'^Ordina per .*, (de)?crescente$'),
    );
    expect(attiva, findsOneWidget);
    expect(
      tester.getSemantics(attiva).flagsCollection.isSelected.index,
      isNot(0),
    );
    await tester.tap(
      find.bySemanticsLabel(RegExp(r'^Ordina per [^,]*$')).first,
    );
    expect(scelto, isNotNull);
    h.dispose();
  });
}
