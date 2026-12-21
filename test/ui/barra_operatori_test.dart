// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:duckysaving/ui/barra_operatori.dart';

Widget _app(TextEditingController c, {bool sempre = true}) => MaterialApp(
  locale: Locale('it'),
  localizationsDelegates: delegatiLocalizzazione,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: CampoConOperatori(
      sempre: sempre,
      controller: c,
      builder: (tastiera) => TextField(
        key: const Key('campo'),
        controller: c,
        keyboardType: tastiera,
      ),
    ),
  ),
);

void main() {
  testWidgets('il tastierino si apre col tasto e scrive nel campo', (t) async {
    final c = TextEditingController();
    await t.pumpWidget(_app(c));
    expect(find.byKey(const Key('tastierino')), findsNothing);

    await t.tap(find.byKey(const Key('campo')));
    await t.tap(find.byKey(const Key('tasto-tastierino')));
    await t.pump();
    expect(find.byKey(const Key('tastierino')), findsOneWidget);
    expect(
      t.widget<TextField>(find.byKey(const Key('campo'))).keyboardType,
      TextInputType.none,
    );

    for (final k in ['1', '2', ',', '5', '×', '2']) {
      await t.tap(find.byKey(Key('tasto-$k')));
    }
    expect(c.text, '12,5×2');

    await t.tap(find.byKey(const Key('tasto-⌫')));
    await t.tap(find.byKey(const Key('tasto-3')));
    expect(c.text, '12,5×3');

    // Il campo non perde il focus e «=» calcola in centesimi interi.
    await t.tap(find.byKey(const Key('tasto-=')));
    await t.pump();
    expect(c.text, '37,50');
    expect(find.byKey(const Key('tastierino')), findsOneWidget);

    await t.tap(find.byKey(const Key('tasto-tastierino')));
    await t.pump();
    expect(find.byKey(const Key('tastierino')), findsNothing);
    expect(
      t.widget<TextField>(find.byKey(const Key('campo'))).keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );
  });

  test('inserisce al posto della selezione', () {
    final c = TextEditingController(text: '5+9')
      ..selection = const TextSelection(baseOffset: 2, extentOffset: 3);
    inserisciSimbolo(c, '÷');
    expect(c.text, '5+÷');
    expect(c.selection.baseOffset, 3);
  });

  test('cancella la selezione o il carattere prima del cursore', () {
    final c = TextEditingController(text: '12,50')
      ..selection = const TextSelection.collapsed(offset: 3);
    cancellaIndietro(c);
    expect(c.text, '1250');
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
    cancellaIndietro(c);
    expect(c.text, '');
    cancellaIndietro(c);
    expect(c.text, '');
  });

  testWidgets('con Android senza forzatura il tasto compare', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final c = TextEditingController();
    await t.pumpWidget(_app(c, sempre: false));
    expect(find.byKey(const Key('tasto-tastierino')), findsOneWidget);
  });

  testWidgets('senza Android e senza forzatura non c\'è il tasto', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final c = TextEditingController();
    await t.pumpWidget(_app(c, sempre: false));
    expect(find.byKey(const Key('tasto-tastierino')), findsNothing);
  });
}
