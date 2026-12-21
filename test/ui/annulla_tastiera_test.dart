// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/annulla.dart';
import 'package:flutter/services.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Ctrl+Z annulla l\'ultima modifica anche senza campo a fuoco', (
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
    final gruppo = await tester.runAsync(() => db.creaGruppo('Casa'));
    await tester.runAsync(() => db.creaCategoria(gruppo!, 'Spesa'));
    await passa(const Duration(seconds: 1));
    expect(await tester.runAsync(() => db.categorieOrdinate()), isNotEmpty);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await passa(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.text('Annullato'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
