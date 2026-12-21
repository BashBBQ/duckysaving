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
  testWidgets('Conti chiusi: con molti conti l\'elenco scorre senza overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(662, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        await db.creaConto('Conto chiuso $i', TipoConto.corrente, chiuso: true);
      }
    });
    final stato = StatoApp(db);
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => mostraContiChiusi(c),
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
    expect(find.text('Conto chiuso 0'), findsOneWidget);
    expect(find.text('Chiudi'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Conto chiuso 39'), 300);
    expect(find.text('Conto chiuso 39'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
