// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/filtro_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('senza filtri passa tutto', () {
    const f = FiltroReport();
    expect(f.vuoto, isTrue);
    expect(
      f.accetta(contoId: 'a', categoriaId: null, beneficiario: null),
      isTrue,
    );
  });

  test('conti, categorie e beneficiari', () {
    const f = FiltroReport(
      conti: {'carta'},
      categorie: {'spesa'},
      beneficiari: {'supermercato'},
    );
    expect(f.attivi, 3);
    expect(
      f.accetta(
        contoId: 'carta',
        categoriaId: 'spesa',
        beneficiario: '  Supermercato ',
      ),
      isTrue,
    );
    expect(
      f.accetta(
        contoId: 'corrente',
        categoriaId: 'spesa',
        beneficiario: 'Supermercato',
      ),
      isFalse,
    );
    // Con il filtro sulle categorie le transazioni senza categoria escono.
    expect(
      f.accetta(
        contoId: 'carta',
        categoriaId: null,
        beneficiario: 'Supermercato',
      ),
      isFalse,
    );
    expect(
      f.accetta(contoId: 'carta', categoriaId: 'spesa', beneficiario: 'Bar'),
      isFalse,
    );
    expect(f.accettaConto('carta'), isTrue);
    expect(f.accettaConto('corrente'), isFalse);
  });

  test('uguaglianza indipendente dall\'ordine', () {
    expect(
      const FiltroReport(conti: {'a', 'b'}),
      const FiltroReport(conti: {'b', 'a'}),
    );
    expect(
      const FiltroReport(conti: {'a', 'b'}).hashCode,
      const FiltroReport(conti: {'b', 'a'}).hashCode,
    );
    expect(const FiltroReport(conti: {'a'}) == const FiltroReport(), isFalse);
    final f = const FiltroReport(conti: {'a'}).copiaCon(categorie: () => {'x'});
    expect(f.conti, {'a'});
    expect(f.copiaCon(conti: () => null).conti, isNull);
  });
}
