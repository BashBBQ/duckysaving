// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/ricorrenti/schermata_ricorrenti.dart';
import 'package:flutter_test/flutter_test.dart';

RigaRicorrenza _riga(String id, String conto, {int importo = 1000}) =>
    RigaRicorrenza(
      ricorrenza: Ricorrenza(
        id: id,
        tipo: TipoMovimento.uscita,
        importo: importo,
        contoId: 'c-$conto',
        frequenza: Frequenza.mensile,
        inizio: DateTime(2026, 11, 1),
        generate: 0,
        automatica: true,
        meseSuccessivo: false,
        inPausa: false,
        importoDaBanca: false,
      ),
      conto: conto,
    );

void main() {
  final righe = [
    _riga('1', 'Webank'),
    _riga('2', 'banca ING'),
    _riga('3', 'Webank', importo: 2500),
    _riga('4', 'Contanti'),
  ];

  test('le ricorrenti si dividono per conto in ordine alfabetico', () {
    final gruppi = raggruppaPerConto(righe);
    expect(gruppi.map((g) => g.$1), ['banca ING', 'Contanti', 'Webank']);
    expect(gruppi.last.$2.map((r) => r.ricorrenza.id), ['1', '3']);
    expect(gruppi.last.$2.map((r) => r.ricorrenza.importo), [1000, 2500]);
  });

  test('con l\'ordine della barra laterale i conti seguono quello', () {
    final gruppi = raggruppaPerConto(righe, [
      'Webank',
      'Contanti',
      'banca ING',
    ]);
    expect(gruppi.map((g) => g.$1), ['Webank', 'Contanti', 'banca ING']);
    // Un conto non nell'ordine va in fondo.
    final altri = raggruppaPerConto(righe, ['Contanti']);
    expect(altri.map((g) => g.$1), ['Contanti', 'banca ING', 'Webank']);
  });

  test('il filtro per conto tiene solo quelle del conto', () {
    expect(ricorrentiDelConto(righe, 'Webank').map((r) => r.ricorrenza.id), [
      '1',
      '3',
    ]);
    expect(ricorrentiDelConto(righe, null), hasLength(4));
    expect(ricorrentiDelConto(righe, 'Altro'), isEmpty);
  });
}
