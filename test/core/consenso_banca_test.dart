// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Locale;

import 'package:duckysaving/core/consenso_banca.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  final adesso = DateTime(2026, 12, 7, 12);
  StatoConsenso tra(Duration d) => statoConsenso(adesso.add(d), adesso);

  test('stato del consenso rispetto alla scadenza', () {
    expect(tra(const Duration(minutes: -1)), StatoConsenso.scaduto);
    expect(tra(const Duration(hours: 1)), StatoConsenso.inScadenza);
    expect(
      tra(const Duration(days: 7) - const Duration(minutes: 1)),
      StatoConsenso.inScadenza,
    );
    expect(tra(const Duration(days: 7)), StatoConsenso.valido);
  });

  test('nessun avviso senza banche o con consensi validi', () {
    expect(testoAvvisoConsensi(l, const [], adesso), isNull);
    expect(
      testoAvvisoConsensi(l, [
        (banca: 'ING', scadenza: adesso.add(const Duration(days: 60))),
      ], adesso),
      isNull,
    );
  });

  test('l\'avviso nomina ogni banca una volta, prima le scadute', () {
    final scaduto = adesso.subtract(const Duration(days: 1));
    final presto = adesso.add(const Duration(days: 2));
    expect(
      testoAvvisoConsensi(l, [(banca: 'ING', scadenza: presto)], adesso),
      'Consenso in scadenza: ING',
    );
    expect(
      testoAvvisoConsensi(l, [
        (banca: 'Webank', scadenza: presto),
        (banca: 'ING', scadenza: scaduto),
        (banca: 'ING', scadenza: scaduto),
        (banca: 'N26', scadenza: scaduto),
      ], adesso),
      'Consenso scaduto: ING, N26 · in scadenza: Webank',
    );
  });
}
