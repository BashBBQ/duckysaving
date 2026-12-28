// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/movimenti_scaricati.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

RigaStorico _riga({
  int importo = -1250,
  String contoId = 'c',
  DateTime? data,
  String? beneficiario = 'Supermercato Rossi',
  String? causale,
  String? banca = 'Banca Uno',
}) => (
  movimento: MovimentoStorico(
    id: 'm',
    contoId: contoId,
    idEsterno: 'x',
    data: data ?? DateTime(2026, 12, 10),
    importo: importo,
    beneficiario: beneficiario,
    causale: causale,
    banca: banca,
    esito: EsitoBanca.daAbbinare,
  ),
  transazione: null,
  categoria: null,
);

void main() {
  test('ricerca vuota: passa tutto', () {
    expect(const RicercaStorico().vuota, isTrue);
    expect(passaRicerca(const RicercaStorico(), _riga(), null), isTrue);
  });

  test('testo: beneficiario, causale e banca, senza maiuscole', () {
    final r = _riga(causale: 'Spesa settimanale');
    expect(passaRicerca(const RicercaStorico(testo: 'ROSSI'), r, null), isTrue);
    expect(
      passaRicerca(const RicercaStorico(testo: ' settimanale '), r, null),
      isTrue,
    );
    expect(passaRicerca(const RicercaStorico(testo: 'uno'), r, null), isTrue);
    expect(
      passaRicerca(const RicercaStorico(testo: 'bianchi'), r, null),
      isFalse,
    );
  });

  test('importo: parte dalle prime cifre, in entrata e in uscita', () {
    bool passa(String q, int importo) =>
        passaRicerca(RicercaStorico(importo: q), _riga(importo: importo), null);
    expect(passa('3', -350), isTrue);
    expect(passa('3', 3200), isTrue);
    expect(passa('3', 30000), isTrue);
    expect(passa('3', 1300), isFalse);
    expect(passa('3', 13000), isFalse);
    expect(passa('3,5', 350), isTrue);
    expect(passa('3.5', 350), isTrue);
    expect(passa('3,5', 360), isFalse);
    expect(passa('-12,50', 1250), isTrue);
    expect(passa('12,51', 1250), isFalse);
  });

  test('date: estremi compresi', () {
    final q = RicercaStorico(
      date: DateTimeRange(
        start: DateTime(2026, 12, 10),
        end: DateTime(2026, 12, 12),
      ),
    );
    expect(passaRicerca(q, _riga(data: DateTime(2026, 12, 10)), null), isTrue);
    expect(
      passaRicerca(q, _riga(data: DateTime(2026, 12, 12, 15)), null),
      isTrue,
    );
    expect(passaRicerca(q, _riga(data: DateTime(2026, 12, 9)), null), isFalse);
    expect(passaRicerca(q, _riga(data: DateTime(2026, 12, 13)), null), isFalse);
  });

  test('conto: solo i movimenti di quel conto', () {
    expect(
      passaRicerca(const RicercaStorico(contoId: 'c'), _riga(), null),
      isTrue,
    );
    expect(
      passaRicerca(const RicercaStorico(contoId: 'altro'), _riga(), null),
      isFalse,
    );
  });
}
