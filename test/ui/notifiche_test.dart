// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/core/promemoria.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/notifiche.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Finte implements Notifiche {
  _Finte({this.permesse = true});

  bool permesse;
  bool accese = false;
  final piani = <String, List<Promemoria>>{};

  @override
  bool get supportate => true;

  @override
  Future<bool> attive() async => accese;

  @override
  Future<bool> accendi() async => accese = permesse;

  @override
  Future<void> spegni() async {
    accese = false;
    piani.clear();
  }

  @override
  Future<void> pianifica(
    String budgetId,
    List<Promemoria> promemoria, {
    required String canale,
    required String budget,
  }) async => piani[budgetId] = promemoria;

  @override
  Future<void> togli(String budgetId) async => piani.remove(budgetId);
}

void main() {
  tearDown(() => notifiche = const NotificheNulle());

  Future<(StatoApp, VoceBudget)> prepara(WidgetTester tester) async {
    final (stato, voce) = (await tester.runAsync(() async {
      final cartella = await Directory.systemTemp.createTemp('notifiche');
      addTearDown(() => cartella.delete(recursive: true));
      final archivio = ArchivioBudget(
        cartella,
        apriDatabase: (_, _) => DatabaseDuckySaving(NativeDatabase.memory()),
      );
      final voce = await archivio.crea('Casa');
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      final conto = await db.creaConto('ING', TipoConto.corrente);
      final oggi = DateTime.now();
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 50000,
        contoId: conto,
        beneficiario: 'Affitto',
        frequenza: Frequenza.unaVolta,
        prossima: DateTime(oggi.year, oggi.month, oggi.day + 3),
        automatica: false,
      );
      return (StatoApp(db, archivio: archivio, budget: voce), voce);
    }))!;
    addTearDown(() => tester.runAsync(stato.db.close));
    addTearDown(stato.dispose);
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: const Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: InterruttoreNotifiche()),
        ),
      ),
    );
    await tester.pump();
    return (stato, voce);
  }

  Future<void> tocca(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('interruttore-notifiche')));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  bool acceso(WidgetTester tester) => tester
      .widget<SwitchListTile>(find.byKey(const Key('interruttore-notifiche')))
      .value;

  testWidgets('accese preparano i promemoria, spente li tolgono', (
    tester,
  ) async {
    final finte = _Finte();
    notifiche = finte;
    final (stato, voce) = await prepara(tester);
    expect(acceso(tester), isFalse);
    // Spente: niente da preparare.
    await tester.runAsync(() => aggiornaPromemoria(stato));
    expect(finte.piani, isEmpty);

    await tocca(tester);
    expect(acceso(tester), isTrue);
    expect(finte.piani[voce.id]!.single.testo, 'Affitto');

    await tocca(tester);
    expect(acceso(tester), isFalse);
    expect(finte.piani, isEmpty);
  });

  testWidgets('permesso negato: resta spento e lo dice', (tester) async {
    notifiche = _Finte(permesse: false);
    await prepara(tester);
    await tocca(tester);
    expect(acceso(tester), isFalse);
    expect(find.textContaining('Android non permette'), findsOneWidget);
  });

  testWidgets('dove non esistono la voce non c\'è', (tester) async {
    await prepara(tester);
    expect(find.byType(SwitchListTile), findsNothing);
  });
}
