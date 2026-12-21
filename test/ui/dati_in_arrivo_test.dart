// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/budget/schermata_budget.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;
  late StatoApp stato;

  setUp(() {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    stato = StatoApp(db, mese: meseEsempio);
  });
  tearDown(() async {
    stato.dispose();
    await db.close();
  });

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Apre il Budget mentre i passi di avvio restano fermi su [passi].
  Future<void> apri(
    WidgetTester tester,
    Completer<void> passi, {
    required bool sincronizzato,
    Size dimensione = const Size(1280, 900),
  }) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      if (sincronizzato) await RegistroSinc(db).attiva('/non/usata');
    });
    unawaited(stato.avvio(() => passi.future));
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: temaDuckySaving(),
          home: const Scaffold(body: SchermataBudget()),
        ),
      ),
    );
    await attendi(tester);
  }

  final totale = find.byKey(const ValueKey('riga-totale'));
  final segnaposto = find.byKey(const Key('budget-in-arrivo'));
  final inRitardo = find.textContaining('Sto ancora scaricando');

  for (final (nome, dimensione) in [
    ('desktop', const Size(1280, 900)),
    ('telefono', const Size(400, 800)),
  ]) {
    testWidgets('$nome: nessun importo finché non arrivano le modifiche', (
      tester,
    ) async {
      final passi = Completer<void>();
      await apri(tester, passi, sincronizzato: true, dimensione: dimensione);
      expect(segnaposto, findsOneWidget);
      expect(totale, findsNothing);
      expect(find.textContaining('€'), findsNothing);

      passi.complete();
      await attendi(tester);
      expect(segnaposto, findsNothing);
      expect(totale, findsOneWidget);
      expect(inRitardo, findsNothing);
    });
  }

  testWidgets('dopo l\'attesa massima mostra i dati salvati e avvisa', (
    tester,
  ) async {
    final passi = Completer<void>();
    await apri(tester, passi, sincronizzato: true);
    await tester.pump(StatoApp.attesaMassimaDati);
    await attendi(tester);
    expect(totale, findsOneWidget);
    expect(inRitardo, findsOneWidget);

    passi.complete();
    await attendi(tester);
    expect(inRitardo, findsNothing);
  });

  testWidgets('senza sincronizzazione i dati si vedono subito', (tester) async {
    final passi = Completer<void>();
    await apri(tester, passi, sincronizzato: false);
    expect(segnaposto, findsNothing);
    expect(totale, findsOneWidget);
    passi.complete();
  });
}
