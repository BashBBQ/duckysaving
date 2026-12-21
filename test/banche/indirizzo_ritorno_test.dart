// SPDX-License-Identifier: GPL-3.0-or-later
// Indirizzo di ritorno di Enable Banking: predefinito, personalizzato, solo
// https, ripristino.
import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('predefinito, personalizzato e ripristino', () async {
    final segreti = SegretiBanca(PortachiaviMemoria());
    expect(await segreti.indirizzoRitorno(), indirizzoRitorno);
    await segreti.salvaIndirizzoRitorno(' https://esempio.it/cb ');
    expect(await segreti.indirizzoRitorno(), 'https://esempio.it/cb');
    await segreti.ripristinaIndirizzoRitorno();
    expect(await segreti.indirizzoRitorno(), indirizzoRitorno);
  });

  test('rifiuta indirizzi non https', () async {
    final segreti = SegretiBanca(PortachiaviMemoria());
    for (final v in ['http://esempio.it/cb', 'esempio.it', 'https://', '']) {
      expect(() => segreti.salvaIndirizzoRitorno(v), throwsFormatException);
    }
    expect(await segreti.indirizzoRitorno(), indirizzoRitorno);
  });
}
