// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/ui/transazioni/modulo_transazione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oggi = DateTime(2026, 11, 30, 15);

  test('una data diversa da oggi si ricorda, senza ora', () {
    ricordaDataUsata(DateTime(2026, 11, 25, 9, 30), oggi: oggi);
    expect(ultimaDataUsata, DateTime(2026, 11, 25));
  });

  test('con la data di oggi si dimentica e si riparte da oggi', () {
    ricordaDataUsata(DateTime(2026, 11, 25), oggi: oggi);
    ricordaDataUsata(DateTime(2026, 11, 30, 8), oggi: oggi);
    expect(ultimaDataUsata, isNull);
  });
}
