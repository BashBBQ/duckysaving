import 'package:duckysaving/core/andamento.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:flutter_test/flutter_test.dart';

const settembre = Mese(2026, 9);
const ottobre = Mese(2026, 10);
const novembre = Mese(2026, 11);

MovimentoBudget mov(DateTime data, int importo, [String? categoria]) =>
    MovimentoBudget(data: data, importo: importo, categoriaId: categoria);

const gruppi = [
  (gruppoId: 'fisse', categorie: ['affitto', 'bollette']),
  (gruppoId: 'vita', categorie: ['spesa', 'bar']),
  (gruppoId: 'vuoto', categorie: ['regali']),
];

void main() {
  test('media intera arrotondata, anche per i negativi', () {
    expect(mediaIntera(10, 3), 3);
    expect(mediaIntera(11, 2), 6);
    expect(mediaIntera(-11, 2), -6);
    expect(mediaIntera(-10, 3), -3);
    expect(mediaIntera(5, 0), 0);
  });

  test('periodi di sei e dodici mesi, anche a cavallo d\'anno', () {
    expect(PeriodoReport.seiMesi.inizio(novembre), const Mese(2026, 6));
    expect(PeriodoReport.dodiciMesi.inizio(novembre), const Mese(2025, 12));
    expect(
      PeriodoReport.seiMesi.inizio(const Mese(2026, 3)),
      const Mese(2025, 10),
    );
    expect(mesiTra(ottobre, const Mese(2027, 1)), [
      ottobre,
      novembre,
      const Mese(2026, 12),
      const Mese(2027, 1),
    ]);
  });

  group('tabella mese per mese', () {
    final mesi = reportMensili(
      inizio: settembre,
      fine: novembre,
      categorie: const ['affitto', 'bollette', 'spesa', 'bar', 'regali'],
      movimenti: [
        mov(DateTime(2026, 9, 1), 200000),
        mov(DateTime(2026, 9, 3), -75000, 'affitto'),
        mov(DateTime(2026, 9, 9), -3000, 'bar'),
        mov(DateTime(2026, 10, 1), 210000),
        mov(DateTime(2026, 10, 3), -75000, 'affitto'),
        mov(DateTime(2026, 10, 5), -9000, 'bollette'),
        mov(DateTime(2026, 10, 20), -150000, 'spesa'),
        // Rimborso nel mese dopo: entrata di novembre, non riduce ottobre.
        mov(DateTime(2026, 11, 2), 2000, 'spesa'),
        mov(DateTime(2026, 11, 3), -75000, 'affitto'),
        mov(DateTime(2026, 11, 7), -1500),
      ],
    );
    final t = tabellaMensile(mesi: mesi, gruppi: gruppi);

    test('un report per mese', () {
      expect(t.mesi, [settembre, ottobre, novembre]);
      expect(t.entrate.valori, [200000, 210000, 2000]);
    });

    test(
      'gruppi nell\'ordine del Budget, senza i vuoti, senza categoria in fondo',
      () {
        expect([for (final g in t.gruppi) g.id], ['fisse', 'vita', null]);
        final fisse = t.gruppi[0];
        expect(fisse.valori, [75000, 84000, 75000]);
        expect([for (final c in fisse.figlie) c.id], ['affitto', 'bollette']);
        expect(fisse.figlie[1].valori, [0, 9000, 0]);
        expect(t.gruppi[1].valori, [3000, 150000, 0]);
        expect(t.gruppi[2].valori, [0, 0, 1500]);
        expect(t.gruppi[2].posizione, 3);
      },
    );

    test('totali, medie e netto', () {
      expect(t.uscite.valori, [78000, 234000, 76500]);
      expect(t.uscite.totale, 388500);
      expect(t.uscite.media, 129500);
      expect(t.netto.valori, [122000, -24000, -74500]);
      expect(t.netto.totale, 412000 - 388500);
      expect(t.meseMassimo, 234000);
    });
  });

  test('patrimonio a fine mese con attività, debiti e variazione', () {
    final p = calcolaPatrimonio(
      inizio: ottobre,
      fine: novembre,
      movimenti: [
        (
          contoId: 'c',
          data: DateTime(2026, 9, 1),
          importo: 100000,
          saldoIniziale: false,
        ),
        (
          contoId: 'c',
          data: DateTime(2026, 10, 2),
          importo: -20000,
          saldoIniziale: false,
        ),
        (
          contoId: 'carta',
          data: DateTime(2026, 10, 12),
          importo: -5000,
          saldoIniziale: false,
        ),
        (
          contoId: 'fuori',
          data: DateTime(2026, 11, 30),
          importo: 300000,
          saldoIniziale: false,
        ),
        (
          contoId: 'carta',
          data: DateTime(2026, 11, 3),
          importo: 5000,
          saldoIniziale: false,
        ),
        // Dicembre: fuori dal periodo.
        (
          contoId: 'c',
          data: DateTime(2026, 12, 1),
          importo: 99,
          saldoIniziale: false,
        ),
      ],
    );
    expect([for (final m in p) m.mese], [ottobre, novembre]);
    expect(p[0].attivita, 80000);
    expect(p[0].debiti, -5000);
    expect(p[0].netto, 75000);
    expect(p[0].variazione, -25000);
    expect(p[1].attivita, 380000);
    expect(p[1].debiti, 0);
    expect(p[1].variazione, 305000);
  });

  test(
    'spesa per beneficiario: nomi uniti, rimborsi sottratti, dal più grande',
    () {
      final voci = spesaPerBeneficiario([
        (nome: 'Lidl', importo: -3000),
        (nome: 'lidl ', importo: -2000),
        (nome: 'Amazon', importo: -8000),
        (nome: 'Amazon', importo: 1000),
        (nome: '', importo: -500),
        (nome: 'Negozio', importo: -1000),
        (nome: 'Negozio', importo: 1500),
        (nome: 'Bar', importo: -7000),
      ]);
      expect(
        [for (final v in voci) v.nome],
        ['Amazon', 'Bar', 'Lidl', senzaBeneficiario],
      );
      expect([for (final v in voci) v.uscite], [7000, 7000, 5000, 500]);
      expect(voci[2].transazioni, 2);
    },
  );
}
