// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/mese.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('passa da un anno all altro', () {
    expect(const Mese(2026, 12).successivo, const Mese(2027, 1));
    expect(const Mese(2027, 1).precedente, const Mese(2026, 12));
  });

  test('chiave numerica andata e ritorno', () {
    expect(const Mese(2026, 11).chiave, 202611);
    expect(Mese.daChiave(202611), const Mese(2026, 11));
  });

  test('conta i mesi fino a una scadenza, estremi compresi', () {
    const novembre = Mese(2026, 11);
    expect(novembre.mesiFinoA(const Mese(2027, 3)), 5);
    expect(novembre.mesiFinoA(const Mese(2027, 6)), 8);
    expect(novembre.mesiFinoA(novembre), 1);
    expect(novembre.mesiFinoA(const Mese(2026, 10)), 0);
  });

  test('nome in italiano', () {
    expect(const Mese(2026, 11).nome, 'novembre 2026');
  });
}
