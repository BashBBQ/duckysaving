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
  test('apriTransazioni: tutti i conti del mese', () {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final stato = StatoApp(db, mese: const Mese(2026, 5));
    stato.apriConto('x');
    expect(stato.tuttiIConti, isFalse);
    stato.apriTransazioni();
    expect(stato.sezione, Sezione.transazioni);
    expect(stato.tuttiIConti, isTrue);
    expect(stato.registroPerMese, isTrue);
    stato.filtraConto('x');
    expect(stato.tuttiIConti, isFalse);
    expect(stato.registroPerMese, isTrue, reason: 'il filtro tiene il mese');
    stato.apriConto('x');
    expect(stato.registroPerMese, isFalse);
    stato.apriTuttiIConti();
    expect(stato.registroPerMese, isFalse);
  });

  testWidgets('Transazioni mostra tutti i conti del mese scelto', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() async {
      final a = await db.creaConto('Conto A', TipoConto.corrente);
      final b = await db.creaConto('Conto B', TipoConto.corrente);
      await db.aggiungiTransazione(
        contoId: a,
        data: DateTime(2026, 5, 10),
        importo: -1000,
        beneficiario: 'Negozio maggio',
      );
      await db.aggiungiTransazione(
        contoId: b,
        data: DateTime(2026, 5, 12),
        importo: -2000,
        beneficiario: 'Bar maggio',
      );
      await db.aggiungiTransazione(
        contoId: b,
        data: DateTime(2026, 6, 3),
        importo: -3000,
        beneficiario: 'Cinema giugno',
      );
    });
    final stato = StatoApp(db, mese: const Mese(2026, 5))..apriTransazioni();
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
    expect(find.text('Negozio maggio'), findsOneWidget);
    expect(find.text('Bar maggio'), findsOneWidget);
    expect(find.text('Cinema giugno'), findsNothing);

    stato.mese = const Mese(2026, 6);
    await attendi();
    expect(find.text('Cinema giugno'), findsOneWidget);
    expect(find.text('Bar maggio'), findsNothing);

    await tester.tap(find.byKey(const Key('filtro-per-mese')));
    await attendi();
    expect(find.text('Negozio maggio'), findsOneWidget);
    expect(find.text('Cinema giugno'), findsOneWidget);
  });
}
