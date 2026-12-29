// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/ui/barra_operatori.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String dopo(String testo) {
    final c = TextEditingController(text: testo);
    calcolaNelCampo(c);
    return c.text;
  }

  test('calcola un\'espressione', () {
    expect(dopo('1 + 1'), '2,00');
    expect(dopo('12,50×3'), '37,50');
    expect(dopo('(100-20)/4'), '20,00');
  });

  test('lascia com\'è numeri semplici, vuoti, non validi', () {
    expect(dopo('12,50'), '12,50');
    expect(dopo('−5,00'), '−5,00');
    expect(dopo(''), '');
    expect(dopo('1 +'), '1 +');
    expect(dopo('+50'), '+50');
  });

  test('con un valore attuale il meno iniziale resta da calcolare', () {
    final c = TextEditingController(text: '-50+10');
    calcolaNelCampo(c, parteDalValore: true);
    expect(c.text, '-50+10');
    expect(dopo('-50+10'), '−40,00');
  });
}
