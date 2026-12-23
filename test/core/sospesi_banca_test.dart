// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Locale;

import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> riga(
  String stato, {
  String importo = '1.99',
  String segno = 'DBIT',
  String? causale = 'PAGAMENTO PRESSO BAR SPORT',
}) => {
  'status': stato,
  'transaction_amount': {'amount': importo, 'currency': 'EUR'},
  'credit_debit_indicator': segno,
  if (causale != null) 'remittance_information': [causale],
};

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  test('in sospeso: PDNG e HOLD, anche senza data come li manda HYPE', () {
    final s = inSospesoDaJson([
      riga('PDNG'),
      riga('HOLD', importo: '5', segno: 'CRDT'),
      riga('BOOK'),
      riga('CNCL'),
      riga('RJCT'),
    ]);
    expect(s.map((m) => m.importo), [-199, 500]);
    expect(s.first.nome, pulisciBeneficiario('PAGAMENTO PRESSO BAR SPORT'));
  });

  test('in sospeso senza nome né causale; importo illeggibile scartato', () {
    final s = inSospesoDaJson([
      riga('PDNG', causale: null),
      riga('PDNG', importo: 'x'),
    ]);
    expect(s.single.nome, '');
    expect(testoInSospeso(l, s).single, endsWith('senza nome'));
  });

  test('righe da mostrare, una per movimento', () {
    expect(
      testoInSospeso(l, const [
        MovimentoSospeso(importo: -199, nome: 'Bar Sport'),
        MovimentoSospeso(importo: 500, nome: 'Rimborso'),
      ]),
      [
        'In sospeso in banca: −1,99 € · Bar Sport',
        'In sospeso in banca: 5,00 € · Rimborso',
      ],
    );
    expect(testoInSospeso(l, const []), isEmpty);
  });
}
