// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:flutter_test/flutter_test.dart';

const ottobre = Mese(2026, 10);
const novembre = Mese(2026, 11);
const dicembre = Mese(2026, 12);

MovimentoBudget entrata(DateTime data, int importo) =>
    MovimentoBudget(data: data, importo: importo);

MovimentoBudget spesa(DateTime data, int importo, String categoria) =>
    MovimentoBudget(data: data, importo: -importo, categoriaId: categoria);

Assegnazione assegna(String categoria, Mese mese, int importo) =>
    Assegnazione(categoriaId: categoria, mese: mese, importo: importo);

/// Somma dei movimenti fino alla fine di [mese]: è il totale dei conti.
int totaleConti(List<MovimentoBudget> movimenti, Mese mese) => movimenti
    .where((m) => m.data.isBefore(mese.fine))
    .fold(0, (s, m) => s + m.importo);

void main() {
  test('entrate e assegnazioni determinano Da assegnare', () {
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['spesa', 'affitto'],
      assegnazioni: [
        assegna('spesa', novembre, 30000),
        assegna('affitto', novembre, 70000),
      ],
      movimenti: [entrata(DateTime(2026, 11, 1), 120000)],
    );
    expect(b.daAssegnare, 20000);
    expect(b.totaleAssegnato, 100000);
    expect(b.voce('spesa')!.disponibile, 30000);
  });

  test('il disponibile positivo passa al mese successivo', () {
    final movimenti = [
      entrata(DateTime(2026, 10, 1), 50000),
      spesa(DateTime(2026, 10, 20), 12000, 'spesa'),
    ];
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['spesa'],
      assegnazioni: [
        assegna('spesa', ottobre, 30000),
        assegna('spesa', novembre, 10000),
      ],
      movimenti: movimenti,
    );
    final v = b.voce('spesa')!;
    expect(v.riportato, 18000);
    expect(v.assegnato, 10000);
    expect(v.disponibile, 28000);
    expect(b.daAssegnare, 10000);
    expect(
      b.totaleDisponibile + b.daAssegnare,
      totaleConti(movimenti, novembre),
    );
  });

  test('lo sforamento resta visibile nel mese e passa a Da assegnare dopo', () {
    final movimenti = [
      entrata(DateTime(2026, 10, 1), 50000),
      spesa(DateTime(2026, 10, 15), 10450, 'trasporti'),
    ];
    final assegnazioni = [assegna('trasporti', ottobre, 9000)];

    final ott = calcolaBudget(
      mese: ottobre,
      categorie: ['trasporti'],
      assegnazioni: assegnazioni,
      movimenti: movimenti,
    );
    expect(ott.voce('trasporti')!.disponibile, -1450);
    expect(ott.voce('trasporti')!.sforata, isTrue);
    expect(ott.sforate.length, 1);
    expect(ott.daAssegnare, 41000);

    final nov = calcolaBudget(
      mese: novembre,
      categorie: ['trasporti'],
      assegnazioni: assegnazioni,
      movimenti: movimenti,
    );
    expect(nov.voce('trasporti')!.riportato, 0);
    expect(nov.voce('trasporti')!.disponibile, 0);
    expect(nov.daAssegnare, 41000 - 1450);

    for (final b in [ott, nov]) {
      expect(
        b.totaleDisponibile + b.daAssegnare,
        totaleConti(movimenti, b.mese),
      );
    }
  });

  test('sforamento a scelta: resta nella categoria del mese successivo', () {
    final movimenti = [
      entrata(DateTime(2026, 10, 1), 50000),
      spesa(DateTime(2026, 10, 15), 10450, 'trasporti'),
      spesa(DateTime(2026, 10, 16), 2000, 'bar'),
    ];
    final assegnazioni = [
      assegna('trasporti', ottobre, 9000),
      assegna('bar', ottobre, 1000),
      assegna('trasporti', novembre, 9000),
    ];

    final nov = calcolaBudget(
      mese: novembre,
      categorie: ['trasporti', 'bar'],
      assegnazioni: assegnazioni,
      movimenti: movimenti,
      sforamento: {'trasporti': GestioneSforamento.categoria},
    );
    // Trasporti porta con sé lo sforamento, Bar usa la regola predefinita.
    expect(nov.voce('trasporti')!.riportato, -1450);
    expect(nov.voce('trasporti')!.disponibile, 9000 - 1450);
    expect(nov.voce('bar')!.riportato, 0);
    // Entrate − assegnato (9000 + 1000 + 9000) − sforamento di Bar.
    expect(nov.daAssegnare, 50000 - 19000 - 1000);
    expect(
      nov.totaleDisponibile + nov.daAssegnare,
      totaleConti(movimenti, novembre),
    );

    // Se resta sforata, lo sforamento continua a passare di mese in mese.
    final dic = calcolaBudget(
      mese: dicembre,
      categorie: ['trasporti', 'bar'],
      assegnazioni: [assegna('trasporti', ottobre, 9000)],
      movimenti: movimenti,
      sforamento: {'trasporti': GestioneSforamento.categoria},
    );
    expect(dic.voce('trasporti')!.riportato, -1450);
    expect(dic.voce('trasporti')!.sforata, isTrue);
    expect(
      dic.totaleDisponibile + dic.daAssegnare,
      totaleConti(movimenti, dicembre),
    );
  });

  test('i rimborsi aumentano il disponibile della categoria', () {
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['casa'],
      assegnazioni: [assegna('casa', novembre, 5000)],
      movimenti: [
        entrata(DateTime(2026, 11, 1), 5000),
        spesa(DateTime(2026, 11, 2), 3000, 'casa'),
        MovimentoBudget(
          data: DateTime(2026, 11, 3),
          importo: 1000,
          categoriaId: 'casa',
        ),
      ],
    );
    expect(b.voce('casa')!.speso, 2000);
    expect(b.voce('casa')!.disponibile, 3000);
  });

  test('i trasferimenti non toccano il budget', () {
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['spesa'],
      assegnazioni: const [],
      movimenti: [
        entrata(DateTime(2026, 11, 1), 10000),
        MovimentoBudget(
          data: DateTime(2026, 11, 2),
          importo: -5000,
          trasferimento: true,
        ),
        MovimentoBudget(
          data: DateTime(2026, 11, 2),
          importo: 5000,
          trasferimento: true,
        ),
      ],
    );
    expect(b.daAssegnare, 10000);
    expect(b.voce('spesa')!.disponibile, 0);
  });

  test('movimenti e assegnazioni dei mesi successivi sono ignorati', () {
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['spesa'],
      assegnazioni: [
        assegna('spesa', novembre, 1000),
        assegna('spesa', dicembre, 9999),
      ],
      movimenti: [
        entrata(DateTime(2026, 11, 30), 5000),
        entrata(DateTime(2026, 12, 1), 7777),
        spesa(DateTime(2026, 12, 2), 500, 'spesa'),
      ],
    );
    expect(b.daAssegnare, 4000);
    expect(b.voce('spesa')!.disponibile, 1000);
  });

  test('un mese senza dati restituisce tutto a zero', () {
    final b = calcolaBudget(
      mese: novembre,
      categorie: ['spesa'],
      assegnazioni: const [],
      movimenti: const [],
    );
    expect(b.daAssegnare, 0);
    expect(b.voce('spesa')!.disponibile, 0);
  });

  group('obiettivi', () {
    test('quota mensile per arrivare in tempo alla scadenza', () {
      // Assicurazione auto dei mockup: 720,00 entro marzo, 420,00 accantonati.
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 72000, scadenza: Mese(2027, 3)),
        mese: novembre,
        riportato: 42000,
        disponibile: 48000,
      );
      expect(s.quotaMensile, 6000);
      expect(s.mancante, 24000);
      expect(s.percentuale, 66);
      expect(s.raggiunto, isFalse);
    });

    test('il mese del pagamento chiude la raccolta (bollo pagato)', () {
      // Bollo: 240,00 entro aprile 2027. A inizio dicembre 220,00 riportati,
      // assegnati 21,00 e speso 240,75: disponibile 0,25.
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 24000, scadenza: Mese(2027, 4)),
        mese: const Mese(2026, 12),
        riportato: 22000,
        attivita: -24075,
        disponibile: 25,
      );
      // Il mese del pagamento chiude la raccolta: (240,00 - 0,25) / 4 mesi,
      // da gennaio ad aprile.
      expect(s.quotaMensile, 5994);
      expect(s.quotaDalMeseSuccessivo, isTrue);
      expect(s.mancante, 23975);
    });

    test('la quota si arrotonda per eccesso al centesimo', () {
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 1000, scadenza: Mese(2027, 1)),
        mese: novembre,
        riportato: 0,
        disponibile: 0,
      );
      expect(s.quotaMensile, 334);
    });

    test('senza scadenza non c è quota', () {
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 900000),
        mese: novembre,
        riportato: 600000,
        disponibile: 620000,
      );
      expect(s.quotaMensile, isNull);
      expect(s.percentuale, 68);
    });

    test('scadenza superata: la quota è quanto manca', () {
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 10000, scadenza: Mese(2026, 6)),
        mese: novembre,
        riportato: 4000,
        disponibile: 4000,
      );
      expect(s.quotaMensile, 6000);
    });

    test('obiettivo superato', () {
      final s = statoObiettivo(
        obiettivo: const Obiettivo(importo: 10000, scadenza: Mese(2027, 6)),
        mese: novembre,
        riportato: 12000,
        disponibile: 12000,
      );
      expect(s.raggiunto, isTrue);
      expect(s.mancante, 0);
      expect(s.percentuale, 100);
      expect(s.quotaMensile, 0);
    });
  });

  group('assegnare come in passato', () {
    final storico = {
      ottobre: 10000,
      const Mese(2026, 9): 20000,
      const Mese(2026, 7): 99999, // fuori dai tre mesi
    };

    test('mese precedente', () {
      expect(
        importoDaStorico(
          storico,
          novembre,
          RiferimentoAssegnazione.mesePrecedente,
        ),
        10000,
      );
      expect(
        importoDaStorico(
          storico,
          dicembre,
          RiferimentoAssegnazione.mesePrecedente,
        ),
        0,
      );
    });

    test('media dei tre mesi, i mesi vuoti contano zero', () {
      // Novembre: (ottobre 10000 + settembre 20000 + agosto 0) / 3.
      expect(
        importoDaStorico(
          storico,
          novembre,
          RiferimentoAssegnazione.mediaTreMesi,
        ),
        10000,
      );
      // Dicembre: (novembre 0 + ottobre 10000 + settembre 20000) / 3.
      expect(
        importoDaStorico(
          storico,
          dicembre,
          RiferimentoAssegnazione.mediaTreMesi,
        ),
        10000,
      );
    });

    test('arrotondamento al centesimo più vicino, metà lontano da zero', () {
      expect(dividiArrotondando(100, 3), 33); // 33,33
      expect(dividiArrotondando(200, 3), 67); // 66,67
      expect(dividiArrotondando(5, 2), 3); // 2,5
      expect(dividiArrotondando(-5, 2), -3);
      expect(dividiArrotondando(0, 3), 0);
      expect(dividiArrotondando(-10, 3), -3); // -3,33
      expect(dividiArrotondando(-11, 2), -6); // -5,5
    });
  });

  group('conto di Da assegnare', () {
    // Ottobre: entrate 100000, assegnati 90000, la spesa sfora di 4000.
    // Novembre: entrate 20000 (di cui 5000 arrivate per il mese dopo), 40000
    // assegnati.
    final movimenti = [
      entrata(DateTime(2026, 10, 1), 100000),
      spesa(DateTime(2026, 10, 20), 54000, 'spesa'),
      entrata(DateTime(2026, 11, 3), 15000),
      MovimentoBudget(
        data: DateTime(2026, 10, 28),
        importo: 5000,
        meseSuccessivo: true,
      ),
    ];
    final assegnazioni = [
      assegna('spesa', ottobre, 50000),
      assegna('affitto', ottobre, 40000),
      assegna('spesa', novembre, 40000),
    ];

    RiepilogoBudget mese(Mese m, [Map<String, GestioneSforamento>? sf]) =>
        calcolaBudget(
          mese: m,
          categorie: ['spesa', 'affitto'],
          assegnazioni: assegnazioni,
          movimenti: movimenti,
          sforamento: sf ?? const {},
        );

    test('le quattro voci sommano a Da assegnare', () {
      final nov = mese(novembre);
      expect(nov.entrateMese, 20000);
      expect(nov.sforamentoMesePrecedente, -4000);
      expect(nov.assegnatoMese, 40000);
      expect(nov.rimastoMesePrecedente, mese(ottobre).daAssegnare);
      expect(
        nov.rimastoMesePrecedente +
            nov.sforamentoMesePrecedente +
            nov.entrateMese -
            nov.assegnatoMese,
        nov.daAssegnare,
      );
    });

    test(
      'con la regola della categoria lo sforamento non tocca Da assegnare',
      () {
        final nov = mese(novembre, {'spesa': GestioneSforamento.categoria});
        expect(nov.sforamentoMesePrecedente, 0);
        expect(
          nov.rimastoMesePrecedente + nov.entrateMese - nov.assegnatoMese,
          nov.daAssegnare,
        );
      },
    );

    test('nel primo mese non c\'è nulla dal mese prima', () {
      final ott = mese(ottobre);
      expect(ott.rimastoMesePrecedente, 0);
      expect(ott.sforamentoMesePrecedente, 0);
      expect(ott.entrateMese, 100000);
    });
  });

  test(
    'le uscite senza categoria sono contate a parte, senza cambiare i totali',
    () {
      final b = calcolaBudget(
        mese: dicembre,
        categorie: ['spesa'],
        assegnazioni: const [],
        movimenti: [
          entrata(DateTime(2026, 12, 1), 10000),
          entrata(DateTime(2026, 12, 5), -6000),
          entrata(DateTime(2026, 12, 6), -2897),
          entrata(DateTime(2026, 12, 7), 0),
          entrata(DateTime(2026, 11, 7), -500),
        ],
      );
      expect(b.entrateMese, 1103);
      expect(b.usciteSenzaCategoria, -8897);
      expect(b.numeroUsciteSenzaCategoria, 2);
      expect(b.entrateSole, 10000);
      expect(b.daAssegnare, 10000 - 8897 - 500);
    },
  );

  test('i saldi iniziali sono a parte, anche quelli negativi', () {
    MovimentoBudget saldo(int importo) => MovimentoBudget(
      data: DateTime(2026, 12, 1),
      importo: importo,
      saldoIniziale: true,
    );
    final b = calcolaBudget(
      mese: dicembre,
      categorie: ['spesa'],
      assegnazioni: const [],
      movimenti: [
        saldo(889137),
        saldo(-31240),
        entrata(DateTime(2026, 12, 27), 225500),
      ],
    );
    expect(b.saldiIniziali, 857897);
    expect(b.entrateSole, 225500);
    expect(b.usciteSenzaCategoria, 0);
    expect(b.numeroUsciteSenzaCategoria, 0);
    expect(b.daAssegnare, 857897 + 225500);
  });
}
