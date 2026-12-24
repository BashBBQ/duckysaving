// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/promemoria.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final adesso = DateTime(2026, 12, 24, 10);

  List<Promemoria> calcola({
    List<({DateTime giorno, String nome})> volte = const [],
    List<({String banca, DateTime scadenza})> consensi = const [],
    bool riservato = false,
  }) => calcolaPromemoria(
    lCorrente,
    adesso: adesso,
    volte: volte,
    consensi: consensi,
    data: (d) => '${d.day}/${d.month}',
    riservato: riservato,
  );

  test('un promemoria al giorno per le ricorrenti, alle nove', () {
    final p = calcola(
      volte: [
        (giorno: DateTime(2027, 1, 12), nome: 'Luce'),
        (giorno: DateTime(2026, 12, 30), nome: 'Affitto'),
        (giorno: DateTime(2027, 1, 12), nome: 'Gas'),
        (giorno: DateTime(2026, 12, 24), nome: 'Oggi, già passate le nove'),
        (giorno: DateTime(2027, 6), nome: 'Troppo lontana'),
      ],
    );
    expect(
      [for (final x in p) (x.quando, x.titolo, x.testo)],
      [
        (DateTime(2026, 12, 30, 9), '1 ricorrente da confermare', 'Affitto'),
        (DateTime(2027, 1, 12, 9), '2 ricorrenti da confermare', 'Luce, Gas'),
      ],
    );
  });

  test('consenso: sette giorni prima e il giorno stesso, banche unite', () {
    final p = calcola(
      consensi: [
        (banca: 'ING', scadenza: DateTime(2027, 1, 10, 15)),
        (banca: 'ING', scadenza: DateTime(2027, 1, 10, 15)),
        (banca: 'Webank', scadenza: DateTime(2027, 1, 10, 18)),
        (banca: 'N26', scadenza: DateTime(2026, 12, 27)),
        (banca: 'Scaduta', scadenza: DateTime(2026, 12, 1)),
      ],
    );
    expect(
      [for (final x in p) (x.quando, x.testo)],
      [
        (
          DateTime(2026, 12, 27, 9),
          'N26: il consenso scade il 27/12. Rinnovalo in Banche.',
        ),
        for (final g in [3, 10])
          (
            DateTime(2027, 1, g, 9),
            'ING, Webank: il consenso scade il 10/1. Rinnovalo in Banche.',
          ),
      ],
    );
    expect({for (final x in p) x.chiave}, hasLength(3));
  });

  test('budget con password: nessun nome nei testi', () {
    final p = calcola(
      volte: [(giorno: DateTime(2026, 12, 30), nome: 'Affitto')],
      consensi: [(banca: 'ING', scadenza: DateTime(2027, 1, 10))],
      riservato: true,
    );
    expect(p, hasLength(3));
    for (final x in p) {
      expect('${x.titolo} ${x.testo}', isNot(contains('Affitto')));
      expect('${x.titolo} ${x.testo}', isNot(contains('ING')));
    }
  });
}
