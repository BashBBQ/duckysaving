// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/report/calendario_giorni.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final larghezza in [1280.0, 400.0]) {
    testWidgets('calendario: toccare una transazione ne apre il dettaglio '
        '($larghezza)', (tester) async {
      tester.view.physicalSize = Size(larghezza, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      late String id;
      await tester.runAsync(() async {
        final conto = await db.creaConto('Conto', TipoConto.corrente);
        id = await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 11, 12),
          importo: -4044,
          beneficiario: 'Bar Sport',
        );
      });
      final stato = StatoApp(db);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: CalendarioGiorni(
                  mese: const Mese(2026, 11),
                  oggi: DateTime(2026, 11, 30),
                ),
              ),
            ),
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
      await tester.tap(find.text('12').first);
      await attendi();
      final riga = find.byKey(Key('transazione-giorno-$id'));
      expect(riga, findsOneWidget);
      await tester.tap(riga);
      await attendi();
      expect(find.text('Modifica transazione'), findsOneWidget);
    });
  }
}
