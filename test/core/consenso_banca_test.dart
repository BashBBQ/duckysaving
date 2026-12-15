import 'package:duckysaving/core/consenso_banca.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    expect(testoAvvisoConsensi(const [], adesso), isNull);
    expect(
      testoAvvisoConsensi([
        (banca: 'ING', scadenza: adesso.add(const Duration(days: 60))),
      ], adesso),
      isNull,
    );
  });

  test('l\'avviso nomina ogni banca una volta, prima le scadute', () {
    final scaduto = adesso.subtract(const Duration(days: 1));
    final presto = adesso.add(const Duration(days: 2));
    expect(
      testoAvvisoConsensi([(banca: 'ING', scadenza: presto)], adesso),
      'Consenso in scadenza: ING',
    );
    expect(
      testoAvvisoConsensi([
        (banca: 'Webank', scadenza: presto),
        (banca: 'ING', scadenza: scaduto),
        (banca: 'ING', scadenza: scaduto),
        (banca: 'N26', scadenza: scaduto),
      ], adesso),
      'Consenso scaduto: ING, N26 · in scadenza: Webank',
    );
  });
}
