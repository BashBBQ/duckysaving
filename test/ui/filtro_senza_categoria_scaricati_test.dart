// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/movimenti_scaricati.dart';
import 'package:flutter_test/flutter_test.dart';

RigaStorico _riga({
  int importo = -1250,
  String? categoriaId,
  String? trasferimentoId,
  bool conTransazione = true,
}) => (
  movimento: MovimentoStorico(
    id: 'm',
    contoId: 'c',
    idEsterno: 'x',
    data: DateTime(2026, 12, 1),
    importo: importo,
    esito: EsitoBanca.nuova,
  ),
  transazione: conTransazione
      ? Transazione(
          id: 't',
          contoId: 'c',
          data: DateTime(2026, 12, 1),
          importo: importo,
          categoriaId: categoriaId,
          trasferimentoId: trasferimentoId,
          riconciliata: false,
          saldoIniziale: false,
          meseSuccessivo: false,
        )
      : null,
  categoria: null,
);

void main() {
  test('uscita senza categoria passa il filtro', () {
    expect(passaFiltro(FiltroEsito.senzaCategoria, _riga()), isTrue);
  });

  test('con categoria, entrata, trasferimento o senza transazione no', () {
    expect(
      passaFiltro(FiltroEsito.senzaCategoria, _riga(categoriaId: 'k')),
      isFalse,
    );
    expect(
      passaFiltro(FiltroEsito.senzaCategoria, _riga(importo: 5000)),
      isFalse,
    );
    expect(
      passaFiltro(FiltroEsito.senzaCategoria, _riga(trasferimentoId: 'tr')),
      isFalse,
    );
    expect(
      passaFiltro(FiltroEsito.senzaCategoria, _riga(conTransazione: false)),
      isFalse,
    );
  });

  test('i filtri per esito restano invariati', () {
    expect(passaFiltro(FiltroEsito.tutti, _riga()), isTrue);
    expect(passaFiltro(FiltroEsito.nuova, _riga()), isTrue);
    expect(passaFiltro(FiltroEsito.ignorato, _riga()), isFalse);
  });
}
