// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Osserva ricarica al massimo due volte per cinquanta scritture', (
    tester,
  ) async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    final conto = (await tester.runAsync(
      () => db.creaConto('Conto', TipoConto.corrente),
    ))!;
    final stato = StatoApp(db);

    var ricariche = 0;
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Osserva<int>(
            carica: (db) async {
              ricariche++;
              return (await db.registroConto(conto)).length;
            },
            builder: (context, n) => Text('righe: $n'),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(find.text('righe: 0'), findsOneWidget);
    final iniziali = ricariche;

    await tester.runAsync(() async {
      for (var i = 0; i < 50; i++) {
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 11, 1 + i % 27),
          importo: -100 - i,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    // Lascia scadere l'attesa della coalescenza e termina le ricariche.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pump();

    // ignore: avoid_print
    print('ricariche per 50 scritture: ${ricariche - iniziali}');
    expect(find.text('righe: 50'), findsOneWidget);
    expect(ricariche - iniziali, lessThanOrEqualTo(2));
  });
}
