// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quota del gruppo sul totale assegnato, un decimale con la virgola', () {
    expect(quotaAssegnato(142600, 242600), '58,8%');
    expect(quotaAssegnato(242600, 242600), '100,0%');
    expect(quotaAssegnato(0, 242600), '0,0%');
    expect(quotaAssegnato(1, 3), '33,3%');
    expect(quotaAssegnato(2, 3), '66,7%');
  });

  test('senza un totale assegnato positivo non si mostra nulla', () {
    expect(quotaAssegnato(0, 0), isNull);
    expect(quotaAssegnato(100, 0), isNull);
    expect(quotaAssegnato(100, -500), isNull);
    expect(quotaAssegnato(-100, 500), isNull);
  });
}
