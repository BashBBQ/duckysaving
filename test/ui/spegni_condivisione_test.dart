// SPDX-License-Identifier: GPL-3.0-or-later
// Conferma allo spegnimento della condivisione della sessione bancaria
// (DECISIONI.md, voce 74): avviso su Dropbox e sul consenso alla banca.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/banche/sessione_condivisa.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;
  late Directory tmp;
  late StatoApp stato;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('spegni');
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });
  tearDown(() async {
    await stato.fermaSinc();
    await db.close();
    await tmp.delete(recursive: true);
  });

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Schermata Banche con il budget sincronizzato e la condivisione accesa.
  Future<SessioneCondivisa> apri(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late SessioneCondivisa sessione;
    stato = StatoApp(db);
    await tester.runAsync(() async {
      await RegistroSinc(db).attiva(tmp.path);
      await stato.avviaSinc();
      sessione = (await stato.sessioneCondivisa())!;
      await sessione.accendi(segretiBanca, []);
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    await attendi(tester);
    return sessione;
  }

  Future<bool> accesa(WidgetTester tester, SessioneCondivisa s) async =>
      (await tester.runAsync(s.attiva))!;

  testWidgets('spegnere chiede conferma con l\'avviso su Dropbox e banca', (
    tester,
  ) async {
    final sessione = await apri(tester);
    expect(await accesa(tester, sessione), isTrue);
    final interruttore = find.byKey(const Key('condividi-sessione'));
    await tester.ensureVisible(interruttore);
    await tester.tap(interruttore);
    await attendi(tester);
    expect(find.text('Spegnere la condivisione?'), findsOneWidget);
    final avviso = tester.widget<Text>(
      find.byKey(const Key('avviso-spegnimento')),
    );
    expect(avviso.data, contains('Dropbox'));
    expect(avviso.data, contains('consenso alla banca'));
    // Il dialogo non ha ancora toccato nulla.
    expect(await accesa(tester, sessione), isTrue);
  });

  testWidgets('«Annulla» lascia la condivisione accesa', (tester) async {
    final sessione = await apri(tester);
    final interruttore = find.byKey(const Key('condividi-sessione'));
    await tester.ensureVisible(interruttore);
    await tester.tap(interruttore);
    await attendi(tester);
    await tester.tap(find.text('Annulla'));
    await attendi(tester);
    expect(find.text('Spegnere la condivisione?'), findsNothing);
    expect(await accesa(tester, sessione), isTrue);
    expect(find.textContaining('Condivisione spenta'), findsNothing);
  });

  testWidgets('«Spegni» cancella i file e spegne l\'opzione', (tester) async {
    final sessione = await apri(tester);
    final interruttore = find.byKey(const Key('condividi-sessione'));
    await tester.ensureVisible(interruttore);
    await tester.tap(interruttore);
    await attendi(tester);
    await tester.tap(find.byKey(const Key('conferma-spegnimento')));
    await attendi(tester);
    expect(await accesa(tester, sessione), isFalse);
    expect(find.textContaining('Condivisione spenta'), findsOneWidget);
  });
}
