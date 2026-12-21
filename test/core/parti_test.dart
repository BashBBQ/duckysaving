// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/budget.dart';
import 'package:flutter_test/flutter_test.dart';

NuovaParte p(int importo) => NuovaParte(categoriaId: 'k', importo: importo);

void main() {
  test('una divisione valida', () {
    expect(erroreParti(-10000, [p(-8000), p(-2000)]), isNull);
    expect(erroreParti(500, [p(200), p(300)]), isNull);
  });

  test('divisioni non valide', () {
    expect(erroreParti(0, [p(1), p(-1)]), isNotNull);
    expect(erroreParti(-100, [p(-100)]), isNotNull);
    expect(erroreParti(-100, [p(-100), p(0)]), isNotNull);
    expect(erroreParti(-100, [p(-150), p(50)]), isNotNull);
    expect(erroreParti(-100, [p(-60), p(-30)]), isNotNull);
  });

  test('importi per categoria: intera o parte per parte', () {
    expect(ripartisci(categoriaId: 'a', importo: -100), [
      (categoriaId: 'a', importo: -100),
    ]);
    final parti = <ImportoCategoria>[
      (categoriaId: 'a', importo: -80),
      (categoriaId: 'b', importo: -20),
    ];
    expect(ripartisci(categoriaId: null, importo: -100, parti: parti), parti);
  });

  test('se le parti non tornano la differenza resta senza categoria', () {
    final voci = ripartisci(
      categoriaId: 'x',
      importo: -100,
      parti: [(categoriaId: 'a', importo: -80)],
    );
    expect(voci, [
      (categoriaId: 'a', importo: -80),
      (categoriaId: null, importo: -20),
    ]);
  });
}
