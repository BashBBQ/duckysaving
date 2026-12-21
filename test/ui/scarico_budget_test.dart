// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io';

import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/sincronizzazione/scarico_budget.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<Future<bool>> _apri(
  WidgetTester tester,
  Future<void> Function() scarica,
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
  return scaricaBudgetCondiviso(contesto, nome: 'Casa', scarica: scarica);
}

void main() {
  testWidgets('mostra il messaggio di scarico e poi si chiude', (tester) async {
    final c = Completer<void>();
    final risultato = await _apri(tester, () => c.future);
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Scarico il budget «Casa»…'), findsOneWidget);
    c.complete();
    await tester.pumpAndSettle();
    expect(await risultato, isTrue);
  });

  testWidgets('senza rete: errore chiaro, Riprova rifà lo scarico', (
    tester,
  ) async {
    var n = 0;
    final risultato = await _apri(tester, () async {
      if (++n == 1) throw const SocketException('niente rete');
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('controlla la connessione'), findsOneWidget);
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(n, 2);
    expect(await risultato, isTrue);
  });

  testWidgets('errore e Chiudi: restituisce false', (tester) async {
    final risultato = await _apri(tester, () async => throw 'guasto');
    await tester.pumpAndSettle();
    expect(find.textContaining('Non riesco a scaricare'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();
    expect(await risultato, isFalse);
  });
}
