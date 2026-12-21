// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/ordine_spese.dart';
import 'package:flutter_test/flutter_test.dart';

RigaRegistro _riga(String id, DateTime data, int importo) => RigaRegistro(
  transazione: Transazione(
    id: id,
    contoId: 'c',
    data: data,
    importo: importo,
    riconciliata: false,
    saldoIniziale: false,
    meseSuccessivo: false,
  ),
  conto: 'Conto',
);

void main() {
  final righe = [
    _riga('a', DateTime(2026, 1, 5), -1000),
    _riga('b', DateTime(2026, 1, 20), -250),
    _riga('c', DateTime(2026, 1, 10), -5000),
  ];
  List<String> ids(OrdineSpese o) => [
    for (final r in o.ordina(righe)) r.transazione.id,
  ];

  test('data: dalla più recente, secondo tocco inverte', () {
    const o = OrdineSpese();
    expect(ids(o), ['b', 'c', 'a']);
    expect(ids(o.tocca(CriterioSpese.data)), ['a', 'c', 'b']);
  });

  test('importo: parte dalla spesa più alta, secondo tocco inverte', () {
    final o = const OrdineSpese().tocca(CriterioSpese.importo);
    expect(ids(o), ['c', 'a', 'b']);
    expect(ids(o.tocca(CriterioSpese.importo)), ['b', 'a', 'c']);
  });
}
