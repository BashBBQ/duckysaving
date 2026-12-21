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
  testWidgets('ricerca: il campo mantiene il testo del filtro al cambio di '
      'layout', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    late String id;
    await tester.runAsync(() async {
      id = await db.creaConto('Prestiti', TipoConto.corrente);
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
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.enterText(find.byType(TextField), 'mullvad');
    await tester.pump();
    tester.view.physicalSize = const Size(400, 900);
    await tester.pump(const Duration(milliseconds: 300));
    final campo = tester.widget<TextField>(find.byType(TextField));
    expect(campo.controller?.text, 'mullvad');
  });
}
