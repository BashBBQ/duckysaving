// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/sincronizzazione/ricerca_budget.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Monta l'app e apre la finestra di ricerca; il risultato arriva alla fine.
Future<Future<List<BudgetCondiviso>?>> _apri(
  WidgetTester tester,
  Future<List<BudgetCondiviso>> Function() cerca,
) async {
  late BuildContext contesto;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale('it'),
      localizationsDelegates: delegatiLocalizzazione,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (c) {
          contesto = c;
          return const SizedBox();
        },
      ),
    ),
  );
  return cercaBudgetCondivisi(contesto, cartella: '/Budget', cerca: cerca);
}

void main() {
  testWidgets('mostra il caricamento e poi restituisce i budget', (
    tester,
  ) async {
    final c = Completer<List<BudgetCondiviso>>();
    final risultato = await _apri(tester, () => c.future);
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      find.textContaining('Cerco i budget nella cartella «/Budget»'),
      findsOneWidget,
    );

    c.complete([const BudgetCondiviso(id: 'x', nome: 'Casa')]);
    await tester.pumpAndSettle();
    expect((await risultato)!.single.nome, 'Casa');
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('nessun risultato: avvisa e si chiude con null', (tester) async {
    final risultato = await _apri(tester, () async => []);
    await tester.pumpAndSettle();
    expect(find.textContaining('non ci sono budget condivisi'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();
    expect(await risultato, isNull);
  });

  testWidgets('errore: mostra il messaggio e Riprova rifà la ricerca', (
    tester,
  ) async {
    var n = 0;
    final risultato = await _apri(tester, () async {
      if (++n == 1) throw Exception('rete assente');
      return [const BudgetCondiviso(id: 'x', nome: 'Casa')];
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('rete assente'), findsOneWidget);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect((await risultato)!.single.id, 'x');
    expect(n, 2);
  });
}
