// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/report/calendario_giorni.dart';
import 'package:flutter_test/flutter_test.dart';

RigaRegistro _riga(String id, int importo) => RigaRegistro(
  transazione: Transazione(
    id: id,
    contoId: 'c',
    data: DateTime(2026, 11, 12),
    importo: importo,
    riconciliata: false,
    saldoIniziale: false,
    meseSuccessivo: false,
  ),
  conto: 'Conto',
);

void main() {
  test('uscite dalla più grande, poi entrate dalla più grande', () {
    final r = ordinaPerSpesa([
      _riga('a', -4044),
      _riga('b', 2000),
      _riga('c', -10000),
      _riga('d', -5000),
      _riga('e', 9000),
    ]);
    expect([for (final x in r) x.transazione.id], ['c', 'd', 'a', 'e', 'b']);
  });
}
