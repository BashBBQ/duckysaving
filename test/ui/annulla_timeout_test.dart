// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/annulla.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('l\'avviso "Modifica salvata" sparisce dopo qualche secondo', (
    tester,
  ) async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: GestoreAnnulla(db: db, child: const SizedBox()),
        ),
      ),
    );
    Future<void> passa(Duration d) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(d);
    }

    await passa(const Duration(milliseconds: 100));
    await tester.runAsync(() => db.creaConto('Cassa', TipoConto.contanti));
    await passa(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await passa(const Duration(milliseconds: 500));
    expect(find.text('Modifica salvata'), findsOneWidget);
    await passa(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(find.text('Modifica salvata'), findsNothing);
  });
}
