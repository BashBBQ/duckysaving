// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gli euro interi trovano tutti i centesimi di quell\'importo', () {
    expect(importoCorrisponde(-4000, '40'), isTrue);
    expect(importoCorrisponde(-4050, '40'), isTrue);
    expect(importoCorrisponde(14000, '40'), isFalse);
    expect(importoCorrisponde(1240, '40'), isFalse);
  });

  test('con i decimali, virgola o punto', () {
    expect(importoCorrisponde(-1250, '12,5'), isTrue);
    expect(importoCorrisponde(-1259, '12,5'), isTrue);
    expect(importoCorrisponde(-1260, '12,5'), isFalse);
    expect(importoCorrisponde(-1250, '12.50'), isTrue);
    expect(importoCorrisponde(-1250, '12,'), isTrue);
  });

  test('migliaia, segno e simbolo dell\'euro', () {
    expect(importoCorrisponde(125000, '1.250'), isTrue);
    expect(importoCorrisponde(125000, '1250'), isTrue);
    expect(importoCorrisponde(125050, '1.250,5'), isTrue);
    expect(importoCorrisponde(-4000, '−40'), isTrue);
    expect(importoCorrisponde(-4000, '40 €'), isTrue);
  });

  test('un testo non è un importo', () {
    expect(importoCorrisponde(4000, 'taxi'), isFalse);
    expect(importoCorrisponde(4000, ''), isFalse);
    expect(importoCorrisponde(4000, '40a'), isFalse);
  });
}
