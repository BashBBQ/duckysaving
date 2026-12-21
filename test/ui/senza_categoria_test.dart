// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final larghezza in [1280.0, 400.0]) {
    testWidgets('registro: filtro e segno delle uscite senza categoria '
        '($larghezza)', (tester) async {
      tester.view.physicalSize = Size(larghezza, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      await tester.runAsync(() async {
        final conto = await db.creaConto('Conto', TipoConto.corrente);
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 12, 5),
          importo: -5000,
          beneficiario: 'Dicembre',
        );
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 11, 5),
          importo: -3000,
          beneficiario: 'Novembre',
        );
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 12, 6),
          importo: 20000,
          beneficiario: 'Stipendio',
        );
      });
      final stato = StatoApp(db)..apriSenzaCategoria(const Mese(2026, 12));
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
      Future<void> attendi() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      await attendi();
      expect(find.text('Dicembre'), findsOneWidget);
      expect(find.text('Novembre'), findsNothing);
      expect(find.text('Stipendio'), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      // Cambiando mese del filtro si vede novembre.
      stato.apriSenzaCategoria(const Mese(2026, 11));
      await attendi();
      expect(find.text('Novembre'), findsOneWidget);
      expect(find.text('Dicembre'), findsNothing);

      stato.filtraSenzaCategoria(false);
      await attendi();
      expect(find.text('Stipendio'), findsOneWidget);
      expect(find.text('Dicembre'), findsOneWidget);
    });
  }
}
