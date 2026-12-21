// SPDX-License-Identifier: GPL-3.0-or-later
// Valori nel portachiavi: in base64, così la chiave .pem su più righe non
// rompe il JSON del plugin su Linux.
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('codifica senza a capo e ritorno al testo originale', () {
    const pem =
        '-----BEGIN PRIVATE KEY-----\nAB\r\nCD"\\\n-----END PRIVATE KEY-----\n';
    final c = codificaValore(pem);
    expect(c, startsWith('b64:'));
    expect(c, isNot(contains('\n')));
    expect(c, matches(RegExp(r'^[ -~]+$')));
    expect(decodificaValore(c), pem);
    expect(decodificaValore(codificaValore('àè €')), 'àè €');
  });

  test('valori vecchi senza prefisso restano come sono', () {
    expect(decodificaValore('1a2b3c4d'), '1a2b3c4d');
    expect(decodificaValore(null), isNull);
    expect(decodificaValore('b64:%%%'), isNull);
  });
}
