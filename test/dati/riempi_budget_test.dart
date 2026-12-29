// SPDX-License-Identifier: GPL-3.0-or-later
// "Riempi il budget": le sette opzioni, gli arrotondamenti e l'annulla.
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

const novembre = Mese(2026, 11);

void main() {
  late DatabaseDuckySaving db;
  late String conto;
  late String c1, c2, c3;

  Future<Map<String, int>> nuovi(RiempimentoBudget tipo) async => {
    for (final c in await db.anteprimaRiempimento([c1, c2, c3], novembre, tipo))
      c.categoriaId: c.nuovo,
  };

  Future<void> uscita(String cat, DateTime data, int importo) =>
      db.aggiungiTransazione(
        contoId: conto,
        data: data,
        importo: importo,
        categoriaId: cat,
      );

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    final g = await db.creaGruppo('Casa');
    c1 = await db.creaCategoria(g, 'Spesa');
    c2 = await db.creaCategoria(g, 'Extra', ordine: 1);
    c3 = await db.creaCategoria(g, 'Rimborsi', ordine: 2);
    conto = await db.creaConto('Cassa', TipoConto.contanti);
    final altro = await db.creaConto('Risparmi', TipoConto.corrente, ordine: 1);
    // Spesa: ottobre 3000, settembre 1000, agosto 1 (totale 3 mesi 4001).
    await uscita(c1, DateTime(2026, 10, 5), -3000);
    await uscita(c1, DateTime(2026, 9, 5), -1000);
    await uscita(c1, DateTime(2026, 8, 5), -1);
    // 6 centesimi in un anno: 0,5 al mese, arrotondato a 1.
    await uscita(c2, DateTime(2026, 10, 7), -6);
    // Un rimborso più grande della spesa conta zero.
    await uscita(c3, DateTime(2026, 10, 9), -3000);
    await uscita(c3, DateTime(2026, 10, 10), 4000);
    // Un trasferimento tra conti del budget non è spesa.
    await db.aggiungiTrasferimento(
      daContoId: conto,
      aContoId: altro,
      importo: 9999,
      data: DateTime(2026, 10, 11),
    );
    // Novembre: speso e assegnato di partenza.
    await uscita(c1, DateTime(2026, 11, 3), -1200);
    await uscita(c2, DateTime(2026, 11, 4), -500);
    await db.assegna(c1, Mese(2026, 10), 2000);
    await db.assegna(c2, Mese(2026, 10), 300);
    await db.assegna(c1, novembre, 5000);
    await db.assegna(c2, novembre, 100);
    await db.annulla.dimentica();
  });
  tearDown(() => db.close());

  test('come il mese scorso: l\'assegnato di ottobre', () async {
    expect(await nuovi(RiempimentoBudget.assegnatoMesePrecedente), {
      c1: 2000,
      c2: 300,
    });
  });

  test(
    'spese del mese scorso: netto, senza trasferimenti né rimborsi',
    () async {
      // c3 (rimborso oltre la spesa) vale 0 come adesso: non cambia.
      expect(await nuovi(RiempimentoBudget.spesaMesePrecedente), {
        c1: 3000,
        c2: 6,
      });
    },
  );

  test('media 3 mesi: divide per 3 e arrotonda (4001/3 = 1334)', () async {
    expect(await nuovi(RiempimentoBudget.mediaSpesaTreMesi), {c1: 1334, c2: 2});
  });

  test('media 12 mesi: 4001/12 = 333, 6/12 = 0,5 sale a 1', () async {
    expect(await nuovi(RiempimentoBudget.mediaSpesaAnno), {c1: 333, c2: 1});
  });

  test('ricorrenti: conta ogni scadenza del mese, solo uscite', () async {
    Future<void> serie(
      TipoMovimento tipo,
      int importo,
      String? cat,
      Frequenza f,
      DateTime inizio, {
      DateTime? fine,
    }) => db.salvaRicorrenza(
      tipo: tipo,
      importo: importo,
      contoId: conto,
      categoriaId: cat,
      frequenza: f,
      prossima: inizio,
      fine: fine,
      automatica: false,
    );
    // 4, 11, 18, 25 novembre: 4 volte.
    await serie(
      TipoMovimento.uscita,
      1000,
      c1,
      Frequenza.settimanale,
      DateTime(2026, 11, 4),
    );
    // Iniziata a ottobre, cade il 15 novembre.
    await serie(
      TipoMovimento.uscita,
      3000,
      c2,
      Frequenza.mensile,
      DateTime(2026, 10, 15),
    );
    // Finisce il 10: l'8, il 9 e il 10.
    await serie(
      TipoMovimento.uscita,
      500,
      c3,
      Frequenza.giornaliera,
      DateTime(2026, 11, 8),
      fine: DateTime(2026, 11, 10),
    );
    // Le entrate non contano.
    await serie(
      TipoMovimento.entrata,
      9000,
      c1,
      Frequenza.mensile,
      DateTime(2026, 11, 1),
    );
    expect(await nuovi(RiempimentoBudget.ricorrenti), {
      c1: 4000,
      c2: 3000,
      c3: 1500,
    });
  });

  test(
    'ricorrenti: un trasferimento verso un conto fuori budget conta',
    () async {
      final fondo = await db.creaConto(
        'Fondo',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.trasferimento,
        importo: 10000,
        contoId: conto,
        versoContoId: fondo,
        categoriaId: c2,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 20),
        automatica: false,
      );
      expect((await nuovi(RiempimentoBudget.ricorrenti))[c2], 10000);
    },
  );

  test('disponibile a zero: anche con categoria sforata', () async {
    // c1: 5000 − 1200 = 3800 → assegnato 1200. c2 riporta 294 da ottobre
    // (300 − 6): 294 + 100 − 500 = −106 → assegnato 206.
    // c3 riporta 1000 di rimborso netto: per azzerarlo l'assegnato diventa
    // negativo (il denaro torna in "Da assegnare").
    expect(await nuovi(RiempimentoBudget.disponibileZero), {
      c1: 1200,
      c2: 206,
      c3: -1000,
    });
    await db.riempiBudget(
      [c1, c2, c3],
      novembre,
      RiempimentoBudget.disponibileZero,
    );
    final b = await db.budgetDelMese(novembre);
    expect(b.voce(c1)!.disponibile, 0);
    expect(b.voce(c2)!.disponibile, 0);
    expect(b.voce(c3)!.disponibile, 0);
  });

  test('azzera: toglie tutto l\'assegnato e si annulla', () async {
    await db.riempiBudget([c1, c2, c3], novembre, RiempimentoBudget.azzera);
    var b = await db.budgetDelMese(novembre);
    expect(b.voce(c1)!.assegnato, 0);
    expect(b.voce(c2)!.assegnato, 0);
    expect(await db.annulla.annulla(), isTrue);
    b = await db.budgetDelMese(novembre);
    expect(b.voce(c1)!.assegnato, 5000);
    expect(b.voce(c2)!.assegnato, 100);
  });

  test('mediaSpesa: mesi mancanti valgono zero, metà verso l\'alto', () {
    expect(mediaSpesa({Mese(2026, 10): 1}, novembre, 2), 1); // 0,5 → 1
    expect(mediaSpesa({Mese(2026, 10): 1}, novembre, 3), 0); // 0,33 → 0
    expect(mediaSpesa({Mese(2026, 10): 2}, novembre, 3), 1); // 0,67 → 1
    expect(mediaSpesa({Mese(2025, 11): 600}, novembre, 12), 50);
    expect(mediaSpesa({Mese(2025, 10): 600}, novembre, 12), 0);
  });

  test('scadenzeNelPeriodo: fine mese e anno bisestile', () {
    final feb = scadenzeNelPeriodo(
      inizio: DateTime(2028, 1, 31),
      frequenza: Frequenza.mensile,
      da: DateTime(2028, 2, 1),
      a: DateTime(2028, 2, 29),
    );
    expect(feb, [DateTime(2028, 2, 29)]);
  });
}
