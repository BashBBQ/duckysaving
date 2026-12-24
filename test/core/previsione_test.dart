// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/previsione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oggi = DateTime(2026, 12, 24, 15, 30);

  MovimentoPrevisto mov(
    DateTime data,
    int importo, {
    String conto = 'c',
    bool interno = false,
  }) => MovimentoPrevisto(
    data: data,
    contoId: conto,
    importo: importo,
    interno: interno,
  );

  PrevisioneSaldo prevedi(
    List<MovimentoPrevisto> movimenti, {
    int saldo = 10000,
    int mesi = 3,
    bool avvisa = true,
  }) => calcolaPrevisione(
    oggi: oggi,
    quantiMesi: mesi,
    conti: [
      ContoDaPrevedere(id: 'c', nome: 'Conto', saldo: saldo, avvisa: avvisa),
      const ContoDaPrevedere(id: 'd', nome: 'Deposito', saldo: 5000),
    ],
    movimenti: movimenti,
  );

  test('saldo a fine mese, entrate e uscite, a cavallo dell\'anno', () {
    final p = prevedi([
      mov(DateTime(2027, 1, 10), 20000),
      mov(DateTime(2026, 12, 31), -3000),
      mov(DateTime(2027, 2, 28), -500),
      mov(DateTime(2027, 3, 1), -99999), // oltre il periodo
      mov(DateTime(2027, 1, 1), -99999, conto: 'altro'),
    ]);
    expect(p.saldoOggi, 15000);
    expect(
      [for (final m in p.mesi) m.mese],
      const [Mese(2026, 12), Mese(2027, 1), Mese(2027, 2)],
    );
    expect([for (final m in p.mesi) m.saldo], [12000, 32000, 31500]);
    expect([for (final m in p.mesi) m.entrate], [0, 20000, 0]);
    expect([for (final m in p.mesi) m.uscite], [-3000, 0, -500]);
    expect(p.conti.first.fineMese, [7000, 27000, 26500]);
    expect(p.sottoZero, isEmpty);
  });

  test('le voci contate, in ordine, con il saldo dopo ognuna', () {
    final c = prevedi([
      mov(DateTime(2027, 1, 5), -12000),
      mov(DateTime(2027, 1, 5), 3000),
      mov(DateTime(2026, 12, 20), -500), // in ritardo: conta oggi
      mov(DateTime(2027, 3, 1), -99999), // oltre il periodo
    ]).conti.first;
    expect(
      [for (final v in c.voci) (v.giorno, v.movimento.importo, v.saldo)],
      [
        (DateTime(2026, 12, 24), -500, 9500),
        (DateTime(2027, 1, 5), 3000, 12500),
        (DateTime(2027, 1, 5), -12000, 500),
      ],
    );
    expect([for (final v in c.voci) v.inRitardo], [true, false, false]);
    expect(c.voci.last.saldo, c.fineMese.last);
    expect(c.minimo, 500);
  });

  test('sotto zero in mezzo al mese anche se a fine mese è in attivo', () {
    final p = prevedi([
      mov(DateTime(2027, 1, 5), -12000),
      mov(DateTime(2027, 1, 7), -1000),
      mov(DateTime(2027, 1, 20), 20000),
    ]);
    final c = p.sottoZero.single;
    expect(c.sottoZeroDal, DateTime(2027, 1, 5));
    expect(c.minimo, -3000);
    expect(c.giornoMinimo, DateTime(2027, 1, 7));
    expect(c.fineMese, [10000, 17000, 17000]);
    expect(c.giaSottoZero, isFalse);
  });

  test('entrata e uscita dello stesso giorno si sommano', () {
    final p = prevedi([
      mov(DateTime(2027, 1, 5), -12000),
      mov(DateTime(2027, 1, 5), 5000),
    ]);
    expect(p.sottoZero, isEmpty);
    expect(p.conti.first.minimo, 3000);
  });

  test('arrivare a zero esatto non è sotto zero', () {
    final p = prevedi([mov(DateTime(2027, 1, 5), -10000)]);
    expect(p.sottoZero, isEmpty);
  });

  test('un movimento in ritardo vale come se fosse di oggi', () {
    final p = prevedi([mov(DateTime(2026, 11, 2), -10001)]);
    expect(p.sottoZero.single.sottoZeroDal, DateTime(2026, 12, 24));
    expect(p.sottoZero.single.giaSottoZero, isFalse);
    expect(p.mesi.first.uscite, -10001);
  });

  test('conto già sotto zero, e carta di credito senza avviso', () {
    expect(prevedi([], saldo: -1).sottoZero.single.giaSottoZero, isTrue);
    final carta = prevedi([], saldo: -1, avvisa: false);
    expect(carta.sottoZero, isEmpty);
    expect(carta.saldoOggi, 4999);
  });

  test('i trasferimenti interni spostano soldi ma non sono entrate', () {
    final p = prevedi([
      mov(DateTime(2027, 1, 5), -4000, interno: true),
      mov(DateTime(2027, 1, 5), 4000, conto: 'd', interno: true),
    ]);
    expect([for (final m in p.mesi) m.saldo], [15000, 15000, 15000]);
    expect(p.mesi[1].entrate, 0);
    expect(p.mesi[1].uscite, 0);
    expect(p.conti.last.fineMese, [5000, 9000, 9000]);
  });

  test('media al centesimo, a metà lontano da zero', () {
    expect(mediaImporti([100, 101]), 101);
    expect(mediaImporti([-100, -101]), -101);
    expect(mediaImporti([10, 10, 11]), 10);
    expect(mediaImporti([7]), 7);
  });
}
