// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:flutter_test/flutter_test.dart';

const settembre = Mese(2026, 9);
const ottobre = Mese(2026, 10);
const novembre = Mese(2026, 11);

MovimentoBudget mov(DateTime data, int importo, [String? categoria]) =>
    MovimentoBudget(data: data, importo: importo, categoriaId: categoria);

Report calcola(List<MovimentoBudget> movimenti, {Mese inizio = novembre}) =>
    calcolaReport(
      inizio: inizio,
      fine: novembre,
      categorie: const ['affitto', 'spesa', 'bar'],
      movimenti: movimenti,
    );

void main() {
  test('entrate, uscite e differenza ignorano i trasferimenti', () {
    final r = calcola([
      mov(DateTime(2026, 11, 2), 200000),
      mov(DateTime(2026, 11, 3), -75000, 'affitto'),
      mov(DateTime(2026, 11, 8), -12000, 'spesa'),
      MovimentoBudget(
        data: DateTime(2026, 11, 3),
        importo: -10000,
        trasferimento: true,
      ),
      MovimentoBudget(
        data: DateTime(2026, 11, 3),
        importo: 10000,
        trasferimento: true,
      ),
    ]);
    expect(r.entrate, 200000);
    expect(r.uscite, 87000);
    expect(r.differenza, 113000);
    expect(
      [for (final v in r.perCategoria) v.categoriaId],
      ['affitto', 'spesa'],
    );
  });

  test('solo i movimenti del periodo', () {
    final movimenti = [
      mov(DateTime(2026, 9, 30), -1000, 'bar'),
      mov(DateTime(2026, 10, 1), -2000, 'bar'),
      mov(DateTime(2026, 11, 30, 23, 59), -3000, 'bar'),
      mov(DateTime(2026, 12, 1), -4000, 'bar'),
    ];
    expect(calcola(movimenti).uscite, 3000);
    expect(calcola(movimenti, inizio: ottobre).uscite, 5000);
    expect(calcola(movimenti, inizio: settembre).uscite, 6000);
  });

  test('i rimborsi si sottraggono; il saldo positivo è un\'entrata', () {
    final r = calcola([
      mov(DateTime(2026, 11, 5), -5000, 'spesa'),
      mov(DateTime(2026, 11, 6), 1500, 'spesa'),
      mov(DateTime(2026, 11, 7), -1000, 'bar'),
      mov(DateTime(2026, 11, 8), 3000, 'bar'),
    ]);
    expect(r.perCategoria.single.categoriaId, 'spesa');
    expect(r.perCategoria.single.uscite, 3500);
    expect(r.entrate, 2000);
    // La differenza è la variazione del totale dei conti.
    expect(r.differenza, -5000 + 1500 - 1000 + 3000);
  });

  test('uscite senza categoria in fondo; parità nell\'ordine del budget', () {
    final r = calcola([
      mov(DateTime(2026, 11, 5), -99999),
      mov(DateTime(2026, 11, 5), -2000, 'bar'),
      mov(DateTime(2026, 11, 5), -2000, 'spesa'),
      mov(DateTime(2026, 11, 5), -2000, 'sconosciuta'),
    ]);
    expect(
      [for (final v in r.perCategoria) v.categoriaId],
      ['spesa', 'bar', 'sconosciuta', null],
    );
    expect(r.entrate, 0);
    expect(r.perCategoria.last.uscite, 99999);
  });

  test('quote in millesimi arrotondati', () {
    final r = calcola([
      mov(DateTime(2026, 11, 5), -1, 'affitto'),
      mov(DateTime(2026, 11, 5), -2, 'spesa'),
    ]);
    expect([for (final v in r.perCategoria) r.millesimi(v)], [667, 333]);
    expect(calcola([]).perCategoria, isEmpty);
  });

  test('inizio dei periodi', () {
    const gennaio = Mese(2027, 1);
    expect(PeriodoReport.mese.inizio(novembre), novembre);
    expect(PeriodoReport.treMesi.inizio(novembre), settembre);
    expect(PeriodoReport.treMesi.inizio(gennaio), const Mese(2026, 11));
    expect(PeriodoReport.anno.inizio(novembre), const Mese(2026, 1));
    expect(PeriodoReport.anno.inizio(gennaio), gennaio);
  });

  test('distribuzione per gruppi', () {
    final d = distribuisci(
      entrate: 100000,
      gruppi: [
        (gruppoId: 'fisse', categorie: ['affitto', 'bollette']),
        (gruppoId: 'vuoto', categorie: ['nulla']),
        (gruppoId: 'svago', categorie: ['bar']),
      ],
      importi: {'affitto': 50000, 'bollette': 0, 'bar': 20000, 'nulla': -500},
      senzaCategoria: 3000,
    );
    expect([for (final g in d.gruppi) g.gruppoId], ['fisse', 'svago', null]);
    expect([for (final g in d.gruppi) g.posizione], [0, 2, 3]);
    expect(d.gruppi.first.voci.single.categoriaId, 'affitto');
    expect(d.totale, 73000);
    expect(d.resto, 27000);
    expect(d.vocePiuGrande, 50000);
    expect(Distribuzione.millesimi(20000, d.totale), 274);
    expect(Distribuzione.millesimi(1, 0), 0);
  });

  test('gruppi e voci dal più grande, a parità nell\'ordine del Budget', () {
    final d = distribuisci(
      entrate: 0,
      gruppi: [
        (gruppoId: 'a', categorie: ['a1', 'a2', 'a3']),
        (gruppoId: 'b', categorie: ['b1']),
        (gruppoId: 'c', categorie: ['c1']),
      ],
      importi: {'a1': 100, 'a2': 300, 'a3': 100, 'b1': 900, 'c1': 500},
    );
    // a e c valgono 500: resta l'ordine del Budget.
    expect([for (final g in d.gruppi) g.gruppoId], ['b', 'a', 'c']);
    expect(
      [for (final v in d.gruppi[1].voci) v.categoriaId],
      ['a2', 'a1', 'a3'],
    );
  });

  test('flusso delle uscite per conto', () {
    final f = calcolaFlussoUscite(
      gruppi: [
        (gruppoId: 'fisse', categorie: ['affitto']),
        (gruppoId: 'svago', categorie: ['bar']),
      ],
      perConto: {
        'carta': {'bar': 3000, 'affitto': -500},
        'corrente': {'affitto': 75000, 'bar': 1000, null: 2000},
        'vuoto': {'bar': -100},
      },
    );
    expect([for (final c in f.conti) c.contoId], ['corrente', 'carta']);
    expect(f.conti.first.perGruppo, {
      'fisse': 75000,
      'svago': 1000,
      null: 2000,
    });
    expect(f.conti.last.totale, 3000);
    expect(
      [for (final g in f.distribuzione.gruppi) g.gruppoId],
      ['fisse', 'svago', null],
    );
    expect(f.distribuzione.totale, 81000);
  });
}
