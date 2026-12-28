// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/filtro_report.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/giorno.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;
  late IdEsempio id;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    id = await caricaDatiEsempio(db);
  });

  tearDown(() => db.close());

  test('riordinaConti cambia l\'ordine dei saldi dei conti', () async {
    final ids = [for (final s in await db.saldiConti()) s.conto.id];
    final rovesciato = ids.reversed.toList();
    await db.riordinaConti(rovesciato);
    expect([for (final s in await db.saldiConti()) s.conto.id], rovesciato);
  });

  group('dati di esempio di docs/FUNZIONI.md', () {
    test('saldi dei conti', () async {
      final saldi = {
        for (final s in await db.saldiConti())
          s.conto.nome: formattaImporto(s.saldo),
      };
      expect(saldi, {
        'Conto corrente': '2.806,37',
        'Conto deposito': '6.000,00',
        'Contanti': '85,00',
        'Carta di credito': '−312,40',
      });
      final totale = (await db.saldiConti()).fold(0, (s, c) => s + c.saldo);
      expect(formattaImporto(totale), '8.578,97');
    });

    test('totali del budget di novembre', () async {
      final b = await db.budgetDelMese(meseEsempio);
      expect(formattaImporto(b.totaleAssegnato), '2.115,00');
      expect(formattaImporto(b.totaleSpeso), '1.446,03');
      expect(formattaImporto(b.totaleDisponibile), '8.438,97');
      expect(formattaImporto(b.daAssegnare), '140,00');
    });

    test('righe del budget di novembre, nell ordine dei mockup', () async {
      final b = await db.budgetDelMese(meseEsempio);
      final categorie = await db.categorieOrdinate();
      final righe = [
        for (final (g, c) in categorie)
          [
            g.nome,
            c.nome,
            formattaImporto(b.voce(c.id)!.assegnato),
            formattaImporto(b.voce(c.id)!.speso),
            formattaImporto(b.voce(c.id)!.disponibile),
          ].join(' | '),
      ];
      expect(righe, [
        'Spese fisse | Affitto | 750,00 | 750,00 | 0,00',
        'Spese fisse | Bollette | 140,00 | 96,40 | 43,60',
        'Spese fisse | Internet e telefono | 45,00 | 44,90 | 0,10',
        'Spese fisse | Abbonamenti | 30,00 | 27,98 | 2,02',
        'Vita quotidiana | Spesa alimentare | 400,00 | 268,35 | 131,65',
        'Vita quotidiana | Trasporti | 90,00 | 104,50 | −14,50',
        'Vita quotidiana | Ristoranti e bar | 120,00 | 87,00 | 33,00',
        'Vita quotidiana | Casa e igiene | 50,00 | 21,90 | 28,10',
        'Obiettivi | Fondo emergenze | 200,00 | 0,00 | 6.200,00',
        'Obiettivi | Vacanze estate | 150,00 | 0,00 | 1.350,00',
        'Obiettivi | Assicurazione auto | 60,00 | 0,00 | 480,00',
        'Obiettivi | Regali di Natale | 80,00 | 45,00 | 185,00',
      ]);
    });

    test('solo Trasporti è sforata', () async {
      final b = await db.budgetDelMese(meseEsempio);
      expect(b.sforate.map((v) => v.categoriaId), [id.categorie['Trasporti']]);
    });

    test('regola di controllo: conti = disponibile + Da assegnare', () async {
      final totale = (await db.saldiConti()).fold(0, (s, c) => s + c.saldo);
      for (final mese in [meseEsempio.precedente, meseEsempio]) {
        final b = await db.budgetDelMese(mese);
        final conti = mese == meseEsempio ? totale : 777000;
        expect(b.totaleDisponibile + b.daAssegnare, conti, reason: mese.nome);
      }
    });

    test('obiettivi: le quote coincidono con quanto assegnato', () async {
      final b = await db.budgetDelMese(meseEsempio);
      final vacanze = b.voce(id.categorie['Vacanze estate']!)!.obiettivo!;
      final assicurazione = b
          .voce(id.categorie['Assicurazione auto']!)!
          .obiettivo!;
      final emergenze = b.voce(id.categorie['Fondo emergenze']!)!.obiettivo!;

      expect(vacanze.quotaMensile, 15000);
      expect(assicurazione.quotaMensile, 6000);
      expect(emergenze.quotaMensile, isNull);
      expect(emergenze.mancante, 280000);
      expect(b.voce(id.categorie['Affitto']!)!.obiettivo, isNull);
    });

    test('a dicembre lo sforamento di Trasporti riduce Da assegnare', () async {
      final b = await db.budgetDelMese(meseEsempio.successivo);
      expect(b.voce(id.categorie['Trasporti']!)!.disponibile, 0);
      expect(b.voce(id.categorie['Bollette']!)!.riportato, 4360);
      expect(b.daAssegnare, 14000 - 1450);
    });
  });

  test('le spese di una categoria danno lo speso del Budget', () async {
    for (final mese in [meseEsempio.precedente, meseEsempio]) {
      final budget = await db.budgetDelMese(mese);
      for (final (_, c) in await db.categorieOrdinate()) {
        final righe = await db.movimentiCategoria(c.id, mese);
        final somma = righe.fold(0, (s, r) => s + r.transazione.importo);
        expect(-somma, budget.voce(c.id)!.speso, reason: '${c.nome}, $mese');
        for (final r in righe) {
          expect(mese.contiene(r.transazione.data), isTrue);
          expect(r.trasferimento, isFalse);
        }
      }
    }
    final alimentari = (await db.categorieOrdinate())
        .firstWhere((e) => e.$2.nome == 'Spesa alimentare')
        .$2;
    final righe = await db.movimentiCategoria(alimentari.id, meseEsempio);
    expect(
      [for (final r in righe) r.transazione.beneficiario],
      ['Mercato rionale', 'Supermercato', 'Supermercato'],
    );
  });

  test(
    'le spese di una categoria vanno dalla più recente alla più vecchia',
    () async {
      final cat = id.categorie['Spesa alimentare']!;
      final conto = id.conti['Contanti']!;
      final giorno = DateTime(meseEsempio.anno, meseEsempio.numero, 28);
      // Stessa data: l'ultima inserita deve venire prima, anche con importo minore.
      for (final importo in [-9000, -100, -5000]) {
        await db.aggiungiTransazione(
          contoId: conto,
          data: giorno,
          importo: importo,
          categoriaId: cat,
          beneficiario: 'Prova $importo',
        );
      }
      final righe = await db.movimentiCategoria(cat, meseEsempio);
      final date = [for (final r in righe) r.transazione.data];
      for (var i = 1; i < date.length; i++) {
        expect(date[i - 1].isBefore(date[i]), isFalse);
      }
      expect(
        [for (final r in righe.take(3)) r.transazione.importo],
        [-5000, -100, -9000],
      );
    },
  );

  group('operazioni sul database', () {
    test('saldo iniziale: correggerlo cambia saldo e Da assegnare', () async {
      final contanti = id.conti['Contanti']!;
      expect((await db.saldoInizialeConto(contanti))!.importo, 8000);

      // Da 80,00 a 100,00 in ottobre: 20,00 in più ovunque.
      await db.impostaSaldoIniziale(contanti, 10000, DateTime(2026, 10, 1));
      final saldi = {
        for (final s in await db.saldiConti()) s.conto.nome: s.saldo,
      };
      expect(saldi['Contanti'], 10500);
      expect((await db.budgetDelMese(meseEsempio)).daAssegnare, 16000);
      expect(
        (await db.budgetDelMese(meseEsempio.precedente)).daAssegnare,
        2000,
      );

      // A zero la transazione sparisce.
      await db.impostaSaldoIniziale(contanti, 0, DateTime(2026, 10, 1));
      expect(await db.saldoInizialeConto(contanti), isNull);
      expect((await db.budgetDelMese(meseEsempio)).daAssegnare, 6000);
    });

    test('saldo iniziale su un conto che non lo aveva', () async {
      final carta = id.conti['Carta di credito']!;
      expect(await db.saldoInizialeConto(carta), isNull);
      await db.impostaSaldoIniziale(carta, -5000, DateTime(2026, 11, 1));
      final t = (await db.saldoInizialeConto(carta))!;
      expect(t.importo, -5000);
      expect(t.saldoIniziale, isTrue);
      expect(t.beneficiario, 'Saldo iniziale');
      // Un debito iniziale riduce Da assegnare.
      expect((await db.budgetDelMese(meseEsempio)).daAssegnare, 14000 - 5000);
    });

    Future<Map<String, int>> saldiPerNome() async => {
      for (final s in await db.saldiConti()) s.conto.nome: s.saldo,
    };

    Future<Transazione> perBeneficiario(String b) => (db.select(
      db.transazioni,
    )..where((t) => t.beneficiario.equals(b))).getSingle();

    test('una transazione senza importo è un promemoria: non conta', () async {
      final prima = await saldiPerNome();
      final budget = await db.budgetDelMese(meseEsempio);
      await db.aggiungiTransazione(
        contoId: id.conti['Contanti']!,
        data: DateTime(2026, 11, 20),
        importo: 0,
        beneficiario: 'Prestato l\'ombrello a Luca',
      );
      await db.aggiungiTrasferimento(
        daContoId: id.conti['Conto corrente']!,
        aContoId: id.conti['Contanti']!,
        data: DateTime(2026, 11, 20),
        importo: 0,
      );
      expect(await saldiPerNome(), prima);
      expect(
        (await db.budgetDelMese(meseEsempio)).daAssegnare,
        budget.daAssegnare,
      );
    });

    test('modificare importo, categoria e data di una spesa', () async {
      final taxi = await perBeneficiario('Taxi');
      expect(taxi.riconciliata, isFalse);
      await db.segnaRiconciliata(taxi.id);
      await db.modificaTransazione(
        taxi.id,
        tipo: TipoMovimento.uscita,
        importo: 4500,
        contoId: id.conti['Contanti']!,
        beneficiario: 'Taxi',
        categoriaId: id.categorie['Ristoranti e bar'],
        nota: 'Andata e ritorno',
        data: DateTime(2026, 11, 10),
      );
      final nuova = await perBeneficiario('Taxi');
      expect(nuova.importo, -4500);
      expect(nuova.categoriaId, id.categorie['Ristoranti e bar']);
      expect(nuova.nota, 'Andata e ritorno');
      expect(nuova.data, DateTime(2026, 11, 10));
      // Stesso conto: resta riconciliata.
      expect(nuova.riconciliata, isTrue);
      expect((await saldiPerNome())['Contanti'], 8500 - 500);
      // La riga è la stessa, cambiata sul posto.
      expect(nuova.id, taxi.id);
      final b = await db.budgetDelMese(meseEsempio);
      expect(b.voce(id.categorie['Trasporti']!)!.attivita, -(2898 + 3552));
    });

    test('completare un promemoria con l\'importo', () async {
      await db.aggiungiTransazione(
        contoId: id.conti['Contanti']!,
        data: DateTime(2026, 11, 20),
        importo: 0,
        beneficiario: 'Parcheggio',
      );
      final t = await perBeneficiario('Parcheggio');
      await db.modificaTransazione(
        t.id,
        tipo: TipoMovimento.uscita,
        importo: 300,
        contoId: t.contoId,
        beneficiario: 'Parcheggio',
        categoriaId: id.categorie['Trasporti'],
        data: t.data,
      );
      expect((await saldiPerNome())['Contanti'], 8500 - 300);
    });

    test('modificare un trasferimento cambia entrambe le righe', () async {
      final prelievo = await (db.select(
        db.transazioni,
      )..where((t) => t.nota.equals('Prelievo bancomat'))).get();
      final arrivo = prelievo.firstWhere((t) => t.importo > 0);
      // Si apre dalla riga di arrivo: i conti vengono dalle due righe.
      final (da, a) = await db.righeTrasferimento(arrivo.trasferimentoId!);
      expect(da.contoId, id.conti['Conto corrente']);
      expect(a.contoId, id.conti['Contanti']);
      await db.modificaTransazione(
        arrivo.id,
        tipo: TipoMovimento.trasferimento,
        importo: 15000,
        contoId: da.contoId,
        versoContoId: a.contoId,
        nota: 'Prelievo bancomat',
        data: DateTime(2026, 11, 4),
      );
      final righe = await (db.select(
        db.transazioni,
      )..where((t) => t.nota.equals('Prelievo bancomat'))).get();
      expect(righe.map((t) => t.importo).toSet(), {-15000, 15000});
      expect(righe.map((t) => t.trasferimentoId).toSet(), hasLength(1));
      expect(righe.every((t) => t.data == DateTime(2026, 11, 4)), isTrue);
      expect((await saldiPerNome())['Contanti'], 8500 + 5000);
      expect(righe.map((t) => t.id).toSet(), prelievo.map((t) => t.id).toSet());
    });

    test('una spesa può diventare un trasferimento', () async {
      final taxi = await perBeneficiario('Taxi');
      await db.modificaTransazione(
        taxi.id,
        tipo: TipoMovimento.trasferimento,
        importo: 4000,
        contoId: id.conti['Contanti']!,
        versoContoId: id.conti['Conto deposito'],
        data: taxi.data,
      );
      final nuove =
          await (db.select(db.transazioni)..where(
                (t) =>
                    t.data.equalsValue(taxi.data) &
                    t.importo.abs().equals(4000),
              ))
              .get();
      expect(nuove, hasLength(2));
      expect(nuove.every((t) => t.trasferimentoId != null), isTrue);
      // La riga del conto di partenza è quella di prima.
      expect(nuove.singleWhere((t) => t.importo < 0).id, taxi.id);

      final b = await db.budgetDelMese(meseEsempio);
      expect(b.voce(id.categorie['Trasporti']!)!.attivita, -(2898 + 3552));

      // E torna una spesa: resta la stessa riga, l'altra metà sparisce.
      await db.modificaTransazione(
        taxi.id,
        tipo: TipoMovimento.uscita,
        importo: 4000,
        contoId: id.conti['Contanti']!,
        beneficiario: 'Taxi',
        categoriaId: id.categorie['Trasporti'],
        data: taxi.data,
      );
      final dopo = await perBeneficiario('Taxi');
      expect(dopo.id, taxi.id);
      expect(dopo.trasferimentoId, isNull);
      expect(
        await (db.select(db.transazioni)..where(
              (t) => t.trasferimentoId.equals(nuove.first.trasferimentoId!),
            ))
            .get(),
        isEmpty,
      );
    });

    test('il saldo iniziale non si modifica da qui', () async {
      final iniziale = (await db.saldoInizialeConto(id.conti['Contanti']!))!;
      expect(
        () => db.modificaTransazione(
          iniziale.id,
          tipo: TipoMovimento.entrata,
          importo: 1,
          contoId: iniziale.contoId,
          data: iniziale.data,
        ),
        throwsStateError,
      );
    });

    test('rinominare un conto e cambiarne il tipo', () async {
      final contanti = id.conti['Contanti']!;
      await db.aggiornaConto(contanti, 'Portafoglio', TipoConto.contanti);
      final nomi = [for (final s in await db.saldiConti()) s.conto.nome];
      expect(nomi, contains('Portafoglio'));
      expect(nomi, isNot(contains('Contanti')));
    });

    test('impostare e togliere un obiettivo', () async {
      final bollette = id.categorie['Bollette']!;
      await db.impostaObiettivo(
        bollette,
        const Obiettivo(importo: 50000, scadenza: Mese(2027, 2)),
      );
      var v = (await db.budgetDelMese(meseEsempio)).voce(bollette)!;
      expect(v.obiettivo!.obiettivo.importo, 50000);
      // (500,00 − 0 riportato) / 4 mesi, da novembre a febbraio.
      expect(v.obiettivo!.quotaMensile, 12500);

      await db.impostaObiettivo(bollette, null);
      v = (await db.budgetDelMese(meseEsempio)).voce(bollette)!;
      expect(v.obiettivo, isNull);
    });

    test('riordinare sposta le categorie anche tra gruppi', () async {
      final categorie = await db.categorieOrdinate();
      final gruppoObiettivi = categorie.last.$1.id;
      final ordine = [
        for (final (g, c) in categorie)
          if (c.nome != 'Affitto') (categoriaId: c.id, gruppoId: g.id),
      ];
      // Affitto in fondo, nel gruppo Obiettivi.
      ordine.add((
        categoriaId: id.categorie['Affitto']!,
        gruppoId: gruppoObiettivi,
      ));
      await db.riordinaCategorie(ordine);

      final dopo = await db.categorieOrdinate();
      expect(dopo.first.$2.nome, 'Bollette');
      expect(dopo.last.$2.nome, 'Affitto');
      expect(dopo.last.$1.nome, 'Obiettivi');
    });

    test('riordinare i gruppi', () async {
      final prima = await db.categorieOrdinate();
      final gruppi = {for (final (g, _) in prima) g.id}.toList();
      await db.riordinaGruppi(gruppi.reversed.toList());
      final dopo = await db.categorieOrdinate();
      expect(dopo.first.$2.nome, 'Fondo emergenze');
      expect(dopo.last.$2.nome, 'Abbonamenti');
      expect(dopo.length, prima.length);
    });

    test('assegnare come il mese scorso o con la media', () async {
      final ids = [id.categorie['Fondo emergenze']!, id.categorie['Affitto']!];
      final dicembre = meseEsempio.successivo;

      expect(
        await db.proposteDaStorico(
          ids,
          dicembre,
          RiferimentoAssegnazione.mesePrecedente,
        ),
        {ids[0]: 20000, ids[1]: 75000},
      );
      // Fondo emergenze: (0 + 6.000 + 200) / 3 = 2.066,666… → 2.066,67.
      expect(
        await db.proposteDaStorico(
          ids,
          dicembre,
          RiferimentoAssegnazione.mediaTreMesi,
        ),
        {ids[0]: 206667, ids[1]: 25000},
      );

      await db.assegnaDaStorico(
        ids,
        dicembre,
        RiferimentoAssegnazione.mesePrecedente,
      );
      final b = await db.budgetDelMese(dicembre);
      expect(b.voce(ids[0])!.assegnato, 20000);
      expect(b.voce(ids[1])!.assegnato, 75000);
      expect(b.voce(id.categorie['Bollette']!)!.assegnato, 0);
    });

    test(
      'il registro di tutti i conti contiene tutte le transazioni',
      () async {
        final tutte = await db.registroConto(null);
        final totale = (await db.saldiConti()).fold(0, (s, c) => s + c.saldo);
        expect(tutte.fold(0, (s, r) => s + r.transazione.importo), totale);
        expect(tutte.map((r) => r.conto).toSet(), {
          'Conto corrente',
          'Conto deposito',
          'Contanti',
          'Carta di credito',
        });
        final prelievo = tutte.where((r) => r.trasferimento).toList();
        expect(prelievo.map((r) => r.contoCollegato).toSet(), {
          'Conto corrente',
          'Contanti',
        });
      },
    );

    test('lo sforamento può restare nella categoria', () async {
      final trasporti = id.categorie['Trasporti']!;
      await db.impostaSforamento(trasporti, GestioneSforamento.categoria);
      final dicembre = await db.budgetDelMese(meseEsempio.successivo);
      expect(dicembre.voce(trasporti)!.riportato, -1450);
      expect(dicembre.voce(trasporti)!.disponibile, -1450);
      expect(dicembre.daAssegnare, 14000);

      final totale = (await db.saldiConti()).fold(0, (s, c) => s + c.saldo);
      expect(dicembre.totaleDisponibile + dicembre.daAssegnare, totale);

      // Si torna alla regola predefinita e il calcolo cambia anche per il passato.
      await db.impostaSforamento(trasporti, GestioneSforamento.daAssegnare);
      expect(
        (await db.budgetDelMese(meseEsempio.successivo)).daAssegnare,
        14000 - 1450,
      );
    });

    test('riassegnare sostituisce, assegnare zero cancella', () async {
      final affitto = id.categorie['Affitto']!;
      await db.assegna(affitto, meseEsempio, 80000);
      var b = await db.budgetDelMese(meseEsempio);
      expect(b.voce(affitto)!.assegnato, 80000);
      expect(b.daAssegnare, 14000 - 5000);

      await db.assegna(affitto, meseEsempio, 0);
      b = await db.budgetDelMese(meseEsempio);
      expect(b.voce(affitto)!.assegnato, 0);
      final righe = await (db.select(
        db.assegnazioni,
      )..where((a) => a.categoriaId.equals(affitto))).get();
      expect(righe, isEmpty);
    });

    test(
      'il trasferimento crea due righe opposte e lascia invariato il totale',
      () async {
        final prima = (await db.saldiConti()).fold(0, (s, c) => s + c.saldo);
        final daAssegnarePrima = (await db.budgetDelMese(meseEsempio))
            .daAssegnare;
        final trasferimentoId = await db.aggiungiTrasferimento(
          daContoId: id.conti['Conto corrente']!,
          aContoId: id.conti['Carta di credito']!,
          data: DateTime(2026, 11, 20),
          importo: 31240,
          nota: 'Pagamento carta',
        );
        final righe = await (db.select(
          db.transazioni,
        )..where((t) => t.trasferimentoId.equals(trasferimentoId))).get();
        expect(righe.map((r) => r.importo).toSet(), {-31240, 31240});

        final saldi = {
          for (final s in await db.saldiConti()) s.conto.nome: s.saldo,
        };
        expect(saldi['Carta di credito'], 0);
        expect(saldi.values.fold(0, (s, v) => s + v), prima);
        expect(
          (await db.budgetDelMese(meseEsempio)).daAssegnare,
          daAssegnarePrima,
        );
      },
    );

    test('trasferimenti non validi vengono rifiutati', () async {
      final corrente = id.conti['Conto corrente']!;
      expect(
        () => db.aggiungiTrasferimento(
          daContoId: corrente,
          aContoId: corrente,
          data: DateTime(2026, 11, 1),
          importo: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => db.aggiungiTrasferimento(
          daContoId: corrente,
          aContoId: id.conti['Contanti']!,
          data: DateTime(2026, 11, 1),
          importo: -100,
        ),
        throwsArgumentError,
      );
    });

    test('saldo riconciliato e da riconciliare', () async {
      final carta = (await db.saldiConti()).firstWhere(
        (s) => s.conto.nome == 'Carta di credito',
      );
      expect(carta.riconciliato, -2798);
      expect(carta.daRiconciliare, -28442);

      final daSegnare =
          await (db.select(db.transazioni)..where(
                (t) => t.contoId.equals(carta.conto.id) & t.riconciliata.not(),
              ))
              .get();
      for (final t in daSegnare) {
        await db.segnaRiconciliata(t.id);
      }
      final dopo = (await db.saldiConti()).firstWhere(
        (s) => s.conto.id == carta.conto.id,
      );
      expect(dopo.riconciliato, -31240);
      expect(dopo.daRiconciliare, 0);
    });

    test('le chiavi esterne sono attive', () async {
      expect(
        () => db.aggiungiTransazione(
          contoId: 'inesistente',
          data: DateTime(2026, 11, 1),
          importo: 100,
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('le date restano date anche nel mese', () async {
      expect(Mese.di(DateTime(2026, 11, 30, 23, 59)), meseEsempio);
    });
  });

  test('report di novembre come nel mockup', () async {
    final dati = await db.reportPeriodo(meseEsempio, meseEsempio);
    final r = dati.report;
    expect(formattaImporto(r.entrate), '2.255,00');
    expect(formattaImporto(r.uscite), '1.446,03');
    expect(formattaImporto(r.differenza), '808,97');
    expect(
      [
        for (final v in r.perCategoria)
          '${dati.nome(v, 'Senza categoria')} ${formattaImporto(v.uscite)} ${r.millesimi(v)}',
      ],
      [
        'Affitto 750,00 519',
        'Spesa alimentare 268,35 186',
        'Trasporti 104,50 72',
        'Bollette 96,40 67',
        'Ristoranti e bar 87,00 60',
        'Regali di Natale 45,00 31',
        'Internet e telefono 44,90 31',
        'Abbonamenti 27,98 19',
        'Casa e igiene 21,90 15',
      ],
    );
  });

  test('entrate, uscite e patrimonio mese per mese', () async {
    final dati = await db.andamentoMesi(meseEsempio.precedente, meseEsempio);
    final t = dati.tabella;
    // I saldi iniziali di ottobre non sono entrate.
    expect(t.entrate.valori, [0, 225500]);
    expect(t.uscite.valori, [0, 144603]);
    expect(t.netto.valori, [0, 80897]);
    expect(
      [for (final g in t.gruppi) dati.nomeGruppo(g.id, 'Senza categoria')],
      ['Spese fisse', 'Vita quotidiana', 'Obiettivi'],
    );
    // Il patrimonio conta anche i saldi iniziali; la carta è un debito.
    final p = dati.patrimonio;
    expect(p[0].netto, 777000);
    // Sono la partenza, non un guadagno di ottobre.
    expect(p[0].variazione, 0);
    expect(p[0].saldiIniziali, 777000);
    expect(p[1].debiti, -31240);
    expect(p[1].netto, 777000 + 80897);
    expect(p[1].variazione, 80897);
  });

  test('il patrimonio conta i conti fuori budget, il Report no', () async {
    final fondo = await db.creaConto(
      'Fondo pensione',
      TipoConto.deposito,
      fuoriBudget: true,
    );
    await db.aggiungiTrasferimento(
      daContoId: id.conti['Conto corrente']!,
      aContoId: fondo,
      data: DateTime(2026, 11, 20),
      importo: 10000,
    );
    await db.aggiungiTransazione(
      contoId: fondo,
      data: DateTime(2026, 11, 25),
      importo: 2500,
      beneficiario: 'Rendimento',
    );
    final dati = await db.andamentoMesi(meseEsempio, meseEsempio);
    // Il trasferimento verso il fondo esce dal budget come uscita senza
    // categoria; il rendimento del fondo non è un'entrata del budget.
    expect(dati.tabella.uscite.valori, [144603 + 10000]);
    expect(dati.tabella.entrate.valori, [225500]);
    expect(dati.patrimonio.single.netto, 777000 + 80897 + 2500);

    final b = await db.beneficiariPeriodo(meseEsempio, meseEsempio);
    expect(b.voci.first.nome, 'Proprietario');
    expect(
      b.voci.any((v) => v.nome == 'Trasferimento a Fondo pensione'),
      isTrue,
    );
    expect(b.voci.any((v) => v.nome == 'Rendimento'), isFalse);
  });

  test('spesa per beneficiario con le sue transazioni', () async {
    final b = await db.beneficiariPeriodo(meseEsempio, meseEsempio);
    // Niente stipendio (entrata), prelievo (trasferimento) né saldi iniziali.
    expect(b.totale, 144603);
    final supermercato = b.voci.firstWhere((v) => v.nome == 'Supermercato');
    expect(supermercato.uscite, 24835);
    expect(supermercato.transazioni, 2);
    expect(b.righe[supermercato.chiave]!.length, 2);
    expect(b.voci.any((v) => v.nome == 'Stipendio'), isFalse);
  });

  test('spesa per beneficiario: contano i giorni del periodo, estremi '
      'compresi', () async {
    final conto = await db.creaConto('Estremi', TipoConto.corrente);
    for (final (data, importo) in [
      (DateTime(2027, 2, 28, 23, 59), -1),
      (DateTime(2027, 3, 1), -10),
      (DateTime(2027, 4, 30, 23, 59), -100),
      (DateTime(2027, 5, 1), -1000),
    ]) {
      await db.aggiungiTransazione(
        contoId: conto,
        data: data,
        importo: importo,
        beneficiario: 'Estremo',
      );
    }
    final b = await db.beneficiariPeriodo(
      const Mese(2027, 3),
      const Mese(2027, 4),
    );
    expect(b.totale, 110);
  });

  test('report di ottobre e novembre insieme', () async {
    final r = (await db.reportPeriodo(
      meseEsempio.precedente,
      meseEsempio,
    )).report;
    // I saldi iniziali di ottobre non sono entrate.
    expect(formattaImporto(r.entrate), '2.255,00');
    expect(formattaImporto(r.uscite), '1.446,03');
  });

  test(
    'passando alla versione 2 i saldi iniziali vengono riconosciuti',
    () async {
      final cartella = await Directory.systemTemp.createTemp('duckysaving');
      addTearDown(() => cartella.delete(recursive: true));
      final file = File('${cartella.path}/db.sqlite');

      // Database come nella versione 1: senza la colonna saldo_iniziale.
      final vecchio = DatabaseDuckySaving(NativeDatabase(file));
      await caricaDatiEsempio(vecchio);
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE transazioni DROP COLUMN saldo_iniziale',
      );
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE categorie DROP COLUMN spesa_fissa',
      );
      await _togliRicorrenze(vecchio);
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE conti DROP COLUMN fuori_budget',
      );
      await vecchio.customStatement('PRAGMA user_version = 1');
      await vecchio.close();

      final nuovo = DatabaseDuckySaving(NativeDatabase(file));
      addTearDown(nuovo.close);
      final iniziali = await (nuovo.select(
        nuovo.transazioni,
      )..where((t) => t.saldoIniziale)).get();
      expect(iniziali, hasLength(3));
      final r = (await nuovo.reportPeriodo(
        meseEsempio.precedente,
        meseEsempio,
      )).report;
      expect(formattaImporto(r.entrate), '2.255,00');
    },
  );

  test(
    'passando alla versione 3 le Spese fisse diventano spese fisse',
    () async {
      final cartella = await Directory.systemTemp.createTemp('duckysaving');
      addTearDown(() => cartella.delete(recursive: true));
      final file = File('${cartella.path}/db.sqlite');

      final vecchio = DatabaseDuckySaving(NativeDatabase(file));
      await caricaDatiEsempio(vecchio);
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE categorie DROP COLUMN spesa_fissa',
      );
      await _togliRicorrenze(vecchio);
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE conti DROP COLUMN fuori_budget',
      );
      await vecchio.customStatement('PRAGMA user_version = 2');
      await vecchio.close();

      final nuovo = DatabaseDuckySaving(NativeDatabase(file));
      addTearDown(nuovo.close);
      final fisse = await (nuovo.select(
        nuovo.categorie,
      )..where((c) => c.spesaFissa)).get();
      expect(
        {for (final c in fisse) c.nome},
        {'Affitto', 'Bollette', 'Internet e telefono', 'Abbonamenti'},
      );
    },
  );

  test('dalla versione 15 le ricorrenti si mettono in pausa', () async {
    final cartella = await Directory.systemTemp.createTemp('duckysaving');
    addTearDown(() => cartella.delete(recursive: true));
    final file = File('${cartella.path}/db.sqlite');
    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    await caricaDatiEsempio(vecchio);
    await vecchio.annulla.rimuoviTrigger();
    await vecchio.customStatement(
      'ALTER TABLE ricorrenze DROP COLUMN in_pausa',
    );
    await vecchio.customStatement('PRAGMA user_version = 14');
    await vecchio.close();

    final nuovo = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(nuovo.close);
    final conto = (await nuovo.saldiConti()).first.conto.id;
    final id = await nuovo.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 1000,
      contoId: conto,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2099, 1, 1),
    );
    await nuovo.impostaPausa(id, true);
    expect((await nuovo.elencoRicorrenze()).single.ricorrenza.inPausa, isTrue);
  });

  test('passando alla versione 5 arrivano le ricorrenti', () async {
    final cartella = await Directory.systemTemp.createTemp('duckysaving');
    addTearDown(() => cartella.delete(recursive: true));
    final file = File('${cartella.path}/db.sqlite');

    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    await caricaDatiEsempio(vecchio);
    await _togliRicorrenze(vecchio);
    await vecchio.annulla.rimuoviTrigger();
    await vecchio.customStatement('ALTER TABLE conti DROP COLUMN fuori_budget');
    await vecchio.customStatement('PRAGMA user_version = 3');
    await vecchio.close();

    final nuovo = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(nuovo.close);
    expect(await nuovo.elencoRicorrenze(), isEmpty);
    final conto = (await nuovo.saldiConti()).first.conto.id;
    await nuovo.salvaRicorrenza(
      tipo: TipoMovimento.entrata,
      importo: 1000,
      contoId: conto,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 11, 1),
    );
    expect(await nuovo.generaRicorrenti(oggi: DateTime(2026, 11, 16)), 1);
  });

  test('dalla versione 5 i conti hanno "fuori budget"', () async {
    final cartella = await Directory.systemTemp.createTemp('duckysaving');
    addTearDown(() => cartella.delete(recursive: true));
    final file = File('${cartella.path}/db.sqlite');

    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    await caricaDatiEsempio(vecchio);
    await vecchio.annulla.rimuoviTrigger();
    await vecchio.customStatement('ALTER TABLE conti DROP COLUMN fuori_budget');
    await vecchio.customStatement('PRAGMA user_version = 5');
    await vecchio.close();

    final nuovo = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(nuovo.close);
    final saldi = await nuovo.saldiConti();
    expect(saldi, hasLength(4));
    expect(saldi.every((s) => !s.conto.fuoriBudget), isTrue);
  });

  test('dalla versione 4 si aggiungono le scadenze da confermare', () async {
    final cartella = await Directory.systemTemp.createTemp('duckysaving');
    addTearDown(() => cartella.delete(recursive: true));
    final file = File('${cartella.path}/db.sqlite');

    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    await caricaDatiEsempio(vecchio);
    await vecchio.customStatement('DROP TABLE scadenze_in_attesa');
    await vecchio.annulla.rimuoviTrigger();
    await vecchio.customStatement('ALTER TABLE conti DROP COLUMN fuori_budget');
    await vecchio.customStatement('PRAGMA user_version = 4');
    await vecchio.close();

    final nuovo = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(nuovo.close);
    expect(await nuovo.quanteDaConfermare(), 0);
  });

  test(
    'dalla versione 6 le ricorrenti esistenti restano da confermare',
    () async {
      final cartella = await Directory.systemTemp.createTemp('duckysaving');
      addTearDown(() => cartella.delete(recursive: true));
      final file = File('${cartella.path}/db.sqlite');

      final vecchio = DatabaseDuckySaving(NativeDatabase(file));
      await caricaDatiEsempio(vecchio);
      final conto = (await vecchio.saldiConti()).first.conto.id;
      await vecchio.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 1000,
        contoId: conto,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 1),
      );
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        'ALTER TABLE ricorrenze DROP COLUMN automatica',
      );
      await vecchio.customStatement('PRAGMA user_version = 6');
      await vecchio.close();

      final nuovo = DatabaseDuckySaving(NativeDatabase(file));
      addTearDown(nuovo.close);
      expect(
        (await nuovo.elencoRicorrenze()).single.ricorrenza.automatica,
        isFalse,
      );
      expect(await nuovo.generaRicorrenti(oggi: DateTime(2026, 12, 1)), 1);
      expect(await nuovo.quanteDaConfermare(), 1);
    },
  );

  group('transazioni ricorrenti', () {
    Future<List<Transazione>> inserite(String ricorrenzaId) =>
        (db.select(db.transazioni)
              ..where((t) => t.ricorrenzaId.equals(ricorrenzaId))
              ..orderBy([(t) => OrderingTerm(expression: t.data)]))
            .get();

    Future<int> totaleConti() async =>
        (await db.saldiConti()).fold<int>(0, (s, c) => s + c.saldo);

    test(
      'le volte arretrate restano da confermare, ognuna con la sua data',
      () async {
        final totale = await totaleConti();
        final rid = await db.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: 75000,
          contoId: id.conti['Conto corrente']!,
          categoriaId: id.categorie['Affitto'],
          beneficiario: 'Proprietario',
          frequenza: Frequenza.mensile,
          prossima: DateTime(2026, 12, 1),
          automatica: false,
        );
        expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 30)), 0);

        // L'app resta chiusa da novembre a febbraio.
        expect(await db.generaRicorrenti(oggi: DateTime(2027, 2, 3)), 3);
        // Riaprire lo stesso giorno non crea doppioni.
        expect(await db.generaRicorrenti(oggi: DateTime(2027, 2, 3)), 0);

        final attesa = await db.elencoDaConfermare();
        expect(attesa.map((r) => r.scadenza.data), [
          DateTime(2026, 12, 1),
          DateTime(2027, 1, 1),
          DateTime(2027, 2, 1),
        ]);
        expect(attesa.first.ricorrenza.categoria, 'Affitto');
        expect(await db.quanteDaConfermare(), 3);
        expect(
          (await db.elencoRicorrenze()).single.prossima,
          DateTime(2027, 3, 1),
        );

        // Finché non sono confermate non contano.
        expect(await inserite(rid), isEmpty);
        expect(await totaleConti(), totale);

        // Dicembre confermato con un importo diverso, gennaio scartato,
        // febbraio confermato così com'è.
        await db.confermaScadenza(attesa[0].scadenza.id, importo: 76000);
        await db.scartaScadenza(attesa[1].scadenza.id);
        await db.confermaScadenza(attesa[2].scadenza.id);
        expect(await db.quanteDaConfermare(), 0);

        final righe = await inserite(rid);
        expect(righe.map((t) => (t.data, t.importo)), [
          (DateTime(2026, 12, 1), -76000),
          (DateTime(2027, 2, 1), -75000),
        ]);
        expect(righe.every((t) => !t.riconciliata), isTrue);
        expect(righe.first.beneficiario, 'Proprietario');
        expect(await totaleConti(), totale - 151000);

        final dicembre = await db.budgetDelMese(meseEsempio.successivo);
        expect(dicembre.voce(id.categorie['Affitto']!)!.attivita, -76000);
      },
    );

    test('confermare con un altra data', () async {
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: id.conti['Conto corrente']!,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 27),
        automatica: false,
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 28));
      final s = (await db.elencoDaConfermare()).single;
      await db.confermaScadenza(s.scadenza.id, data: DateTime(2026, 12, 24));
      expect((await inserite(rid)).single.data, DateTime(2026, 12, 24));
    });

    test(
      'importo variabile: sempre da confermare, scrivendo l\'importo',
      () async {
        final rid = await db.salvaRicorrenza(
          tipo: TipoMovimento.entrata,
          importo: 0,
          contoId: id.conti['Conto corrente']!,
          beneficiario: 'Stipendio',
          frequenza: Frequenza.mensile,
          prossima: DateTime(2026, 12, 27),
          automatica: false,
        );
        await db.generaRicorrenti(oggi: DateTime(2027, 1, 28));
        expect(await inserite(rid), isEmpty);
        final attesa = await db.elencoDaConfermare();
        expect(attesa, hasLength(2));
        // "Conferma tutte" le lascia: manca l'importo.
        await db.confermaTutteLeScadenze();
        expect(await db.quanteDaConfermare(), 2);
        expect(
          () => db.confermaScadenza(attesa.first.scadenza.id),
          throwsArgumentError,
        );
        await db.confermaScadenza(attesa.first.scadenza.id, importo: 231742);
        expect((await inserite(rid)).single.importo, 231742);
        // Si può confermare anche senza importo, come promemoria.
        await db.confermaScadenza(attesa.last.scadenza.id, importo: 0);
        expect((await inserite(rid)).map((t) => t.importo), [231742, 0]);
      },
    );

    test('variabile e automatica: entra da sola come promemoria', () async {
      final totale = await totaleConti();
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 0,
        contoId: id.conti['Conto corrente']!,
        beneficiario: 'Visita dal dentista',
        frequenza: Frequenza.semestrale,
        prossima: DateTime(2026, 12, 1),
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 12, 1)), 1);
      expect(await db.quanteDaConfermare(), 0);
      final riga = (await inserite(rid)).single;
      expect(riga.importo, 0);
      expect(riga.categoriaId, isNull);
      expect(await totaleConti(), totale);
    });

    test('un trasferimento ricorrente muove entrambi i conti', () async {
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.trasferimento,
        importo: 20000,
        contoId: id.conti['Conto corrente']!,
        versoContoId: id.conti['Conto deposito'],
        categoriaId: id.categorie['Affitto'],
        frequenza: Frequenza.settimanale,
        prossima: DateTime(2026, 11, 2),
        automatica: false,
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 16)), 3);
      await db.confermaTutteLeScadenze();
      final righe = await inserite(rid);
      expect(righe, hasLength(6));
      expect(righe.every((t) => t.trasferimentoId != null), isTrue);
      expect(righe.every((t) => t.categoriaId == null), isTrue);
      expect(righe.fold(0, (s, t) => s + t.importo), 0);
      expect((await db.elencoRicorrenze()).single.versoConto, 'Conto deposito');
    });

    test('la data di fine conclude la serie', () async {
      await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 5000,
        contoId: id.conti['Contanti']!,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 9, 5),
        fine: DateTime(2026, 10, 31),
        automatica: false,
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 12, 31)), 2);
      expect((await db.elencoRicorrenze()).single.prossima, isNull);
    });

    test(
      'modificare l importo tiene il calendario, cambiare data no',
      () async {
        final conto = id.conti['Conto corrente']!;
        final rid = await db.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: 1000,
          contoId: conto,
          categoriaId: id.categorie['Abbonamenti'],
          frequenza: Frequenza.mensile,
          prossima: DateTime(2027, 1, 31),
          automatica: false,
        );
        await db.generaRicorrenti(oggi: DateTime(2027, 2, 28));
        await db.confermaTutteLeScadenze();
        var r = (await db.elencoRicorrenze()).single;
        expect(r.prossima, DateTime(2027, 3, 31));

        // Stessa prossima scadenza: resta agganciata al 31.
        await db.salvaRicorrenza(
          id: rid,
          tipo: TipoMovimento.uscita,
          importo: 1299,
          contoId: conto,
          categoriaId: id.categorie['Abbonamenti'],
          frequenza: Frequenza.mensile,
          prossima: r.prossima!,
          automatica: false,
        );
        r = (await db.elencoRicorrenze()).single;
        expect(r.ricorrenza.importo, 1299);
        expect(r.ricorrenza.generate, 2);
        expect(r.ricorrenza.inizio, DateTime(2027, 1, 31));

        // Nuova data: la serie riparte da lì, senza ripetere le volte
        // passate.
        await db.salvaRicorrenza(
          id: rid,
          tipo: TipoMovimento.uscita,
          importo: 1299,
          contoId: conto,
          categoriaId: id.categorie['Abbonamenti'],
          frequenza: Frequenza.mensile,
          prossima: DateTime(2027, 3, 10),
          automatica: false,
        );
        await db.generaRicorrenti(oggi: DateTime(2027, 4, 10));
        await db.confermaTutteLeScadenze();
        expect((await inserite(rid)).map((t) => (t.data, t.importo)), [
          (DateTime(2027, 1, 31), -1000),
          (DateTime(2027, 2, 28), -1000),
          (DateTime(2027, 3, 10), -1299),
          (DateTime(2027, 4, 10), -1299),
        ]);
      },
    );

    test('eliminare la ricorrente toglie le volte in attesa e lascia le '
        'transazioni confermate', () async {
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: id.conti['Conto corrente']!,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 27),
        automatica: false,
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 27));
      await db.confermaTutteLeScadenze();
      await db.generaRicorrenti(oggi: DateTime(2027, 1, 27));
      expect(await db.quanteDaConfermare(), 1);
      await db.eliminaRicorrenza(rid);
      expect(await db.elencoRicorrenze(), isEmpty);
      expect(await db.quanteDaConfermare(), 0);
      expect(await inserite(rid), isEmpty);
      final stipendi =
          await (db.select(db.transazioni)..where(
                (t) =>
                    t.beneficiario.equals('Stipendio') &
                    t.data.dalGiorno(DateTime(2026, 12)),
              ))
              .get();
      expect(stipendi.map((t) => t.data), [DateTime(2026, 12, 27)]);
      expect(stipendi.single.ricorrenzaId, isNull);
    });

    test('ripetere una transazione: è la prima volta della serie', () async {
      final rid = await db.ripetiTransazione(
        tipo: TipoMovimento.uscita,
        importo: 1299,
        contoId: id.conti['Carta di credito']!,
        beneficiario: 'Streaming',
        categoriaId: id.categorie['Abbonamenti'],
        data: DateTime(2026, 10, 31),
        frequenza: Frequenza.mensile,
        automatica: false,
      );
      final prima = await inserite(rid);
      expect(prima.single.data, DateTime(2026, 10, 31));
      expect(prima.single.importo, -1299);
      expect(prima.single.categoriaId, id.categorie['Abbonamenti']);
      expect(
        (await db.elencoRicorrenze()).single.prossima,
        DateTime(2026, 11, 30),
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 30)), 1);
      expect(
        (await db.elencoDaConfermare()).single.scadenza.data,
        DateTime(2026, 11, 30),
      );
    });

    test('di norma le volte arretrate entrano da sole nel registro', () async {
      final totale = await totaleConti();
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 75000,
        contoId: id.conti['Conto corrente']!,
        categoriaId: id.categorie['Affitto'],
        beneficiario: 'Proprietario',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 1),
      );
      expect(
        (await db.elencoRicorrenze()).single.ricorrenza.automatica,
        isTrue,
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 30)), 0);
      expect(await db.generaRicorrenti(oggi: DateTime(2027, 2, 3)), 3);
      expect(await db.generaRicorrenti(oggi: DateTime(2027, 2, 3)), 0);

      expect(await db.quanteDaConfermare(), 0);
      final righe = await inserite(rid);
      expect(righe.map((t) => (t.data, t.importo)), [
        (DateTime(2026, 12, 1), -75000),
        (DateTime(2027, 1, 1), -75000),
        (DateTime(2027, 2, 1), -75000),
      ]);
      expect(righe.every((t) => !t.riconciliata), isTrue);
      expect(await totaleConti(), totale - 225000);
      final dicembre = await db.budgetDelMese(meseEsempio.successivo);
      expect(dicembre.voce(id.categorie['Affitto']!)!.attivita, -75000);
    });

    test('spegnendo "inserisci da sola" le prossime volte vanno confermate, '
        'e riaccendendolo tornano automatiche', () async {
      final conto = id.conti['Conto corrente']!;
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: conto,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 27),
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 27));
      expect(await inserite(rid), hasLength(1));

      final prossima = (await db.elencoRicorrenze()).single.prossima!;
      await db.salvaRicorrenza(
        id: rid,
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: conto,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: prossima,
        automatica: false,
      );
      await db.generaRicorrenti(oggi: DateTime(2027, 1, 27));
      expect(await inserite(rid), hasLength(1));
      expect(await db.quanteDaConfermare(), 1);

      await db.salvaRicorrenza(
        id: rid,
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: conto,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: (await db.elencoRicorrenze()).single.prossima!,
      );
      await db.generaRicorrenti(oggi: DateTime(2027, 2, 27));
      // La volta di gennaio resta da confermare, febbraio entra da sola.
      expect(await db.quanteDaConfermare(), 1);
      expect((await inserite(rid)).map((t) => t.data), [
        DateTime(2026, 12, 27),
        DateTime(2027, 2, 27),
      ]);
    });

    test(
      'ripetere una transazione: di norma le prossime entrano da sole',
      () async {
        final rid = await db.ripetiTransazione(
          tipo: TipoMovimento.uscita,
          importo: 1299,
          contoId: id.conti['Carta di credito']!,
          beneficiario: 'Streaming',
          categoriaId: id.categorie['Abbonamenti'],
          data: DateTime(2026, 10, 31),
          frequenza: Frequenza.mensile,
        );
        expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 30)), 1);
        expect(await db.quanteDaConfermare(), 0);
        expect((await inserite(rid)).map((t) => t.data), [
          DateTime(2026, 10, 31),
          DateTime(2026, 11, 30),
        ]);
      },
    );

    test('importi e trasferimenti non validi vengono rifiutati', () async {
      final conto = id.conti['Contanti']!;
      expect(
        // Zero è l'importo variabile; negativo non è valido.
        () => db.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: -100,
          contoId: conto,
          frequenza: Frequenza.mensile,
          prossima: DateTime(2026, 12, 1),
        ),
        throwsArgumentError,
      );
      expect(
        () => db.salvaRicorrenza(
          tipo: TipoMovimento.trasferimento,
          importo: 100,
          contoId: conto,
          versoContoId: conto,
          frequenza: Frequenza.mensile,
          prossima: DateTime(2026, 12, 1),
        ),
        throwsArgumentError,
      );
    });
  });

  test('spesa per mese, per il semaforo del calendario', () async {
    final anno = await db.spesaPerMese(2026);
    expect(anno, hasLength(12));
    expect(anno[meseEsempio], (assegnato: 211500, speso: 144603));
    expect(anno[meseEsempio.precedente]!.speso, 0);
    expect(anno[const Mese(2026, 1)], (assegnato: 0, speso: 0));
  });

  test('calendario dei giorni di novembre', () async {
    final dati = await db.calendarioDelMese(
      meseEsempio,
      oggi: DateTime(2026, 12, 5),
    );
    final c = dati.calendario;
    expect(c.giorniContati, 30);
    // Spesa variabile: tutto tranne le Spese fisse (affitto, bollette...).
    expect(formattaImporto(c.totaleVariabile), '526,75');
    expect(c.giorni[2].fissa, 75000); // affitto il 3
    expect(formattaImporto(c.giorni[11].variabile), '151,90'); // il 12
    // Il 3 c'è anche il prelievo (trasferimento): nel registro sì, nei
    // colori no.
    expect(
      dati.movimenti.where((r) => r.transazione.data.day == 3),
      hasLength(3),
    );
  });

  test('report con i filtri per conto, categoria e beneficiario', () async {
    final carta = id.conti['Carta di credito']!;
    final perConto = await db.reportPeriodo(
      meseEsempio,
      meseEsempio,
      filtro: FiltroReport(conti: {carta}),
    );
    expect(formattaImporto(perConto.report.uscite), '312,40');
    expect(perConto.report.entrate, 0);

    final trasporti = id.categorie['Trasporti']!;
    final perCategoria = await db.reportPeriodo(
      meseEsempio,
      meseEsempio,
      filtro: FiltroReport(categorie: {trasporti}),
    );
    expect(formattaImporto(perCategoria.report.uscite), '104,50');
    expect(perCategoria.report.entrate, 0);
    expect(perCategoria.assegnato, {trasporti: 9000});

    final perBeneficiario = await db.reportPeriodo(
      meseEsempio,
      meseEsempio,
      filtro: const FiltroReport(beneficiari: {'supermercato'}),
    );
    expect(formattaImporto(perBeneficiario.report.uscite), '248,35');

    final beneficiari = await db.beneficiariPeriodo(
      meseEsempio,
      meseEsempio,
      filtro: FiltroReport(conti: {carta}),
    );
    expect(beneficiari.voci.first.nome, 'Supermercato');
    expect(formattaImporto(beneficiari.totale), '312,40');

    // L'andamento, con lo stesso filtro, conta le stesse uscite del report.
    final andamento = await db.andamentoMesi(
      meseEsempio,
      meseEsempio,
      filtro: FiltroReport(conti: {carta}),
    );
    final report = await db.reportPeriodo(
      meseEsempio,
      meseEsempio,
      filtro: FiltroReport(conti: {carta}),
    );
    expect(andamento.tabella.uscite.valori, [report.report.uscite]);
    expect(report.report.uscite, isPositive);

    final calendario = await db.calendarioDelMese(
      meseEsempio,
      oggi: DateTime(2026, 12, 5),
      filtro: FiltroReport(conti: {carta}),
    );
    expect(
      calendario.movimenti.every((r) => r.transazione.contoId == carta),
      isTrue,
    );

    final noti = await db.beneficiariNoti();
    expect(noti.map((b) => b.nome), contains('Supermercato'));
    expect(noti.where((b) => b.chiave == 'supermercato'), hasLength(1));
  });

  test('flusso delle uscite di novembre per conto', () async {
    final dati = await db.reportPeriodo(meseEsempio, meseEsempio);
    final f = dati.flussoUscite;
    expect(
      [
        for (final c in f.conti)
          '${dati.nomiConti[c.contoId]} ${formattaImporto(c.totale)}',
      ],
      ['Conto corrente 1.038,63', 'Carta di credito 312,40', 'Contanti 95,00'],
    );
    expect(formattaImporto(f.distribuzione.totale), '1.446,03');
  });

  test('spese previste fino a fine mese', () async {
    final vuoto = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(vuoto.close);
    final conto = await vuoto.creaConto('Conto', TipoConto.corrente);
    final fuori = await vuoto.creaConto(
      'Risparmi',
      TipoConto.deposito,
      fuoriBudget: true,
    );
    Future<void> uscita(String c, int importo, int giorno) =>
        vuoto.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: importo,
          contoId: c,
          frequenza: Frequenza.mensile,
          prossima: DateTime(2026, 11, giorno),
        );
    await uscita(conto, 10000, 25); // ancora da pagare
    await uscita(conto, 5000, 30); // ancora da pagare
    await uscita(conto, 7000, 22); // oggi: già dovuta, non prevista
    await uscita(conto, 0, 28); // importo variabile: contata a parte
    await uscita(fuori, 9000, 28); // conto fuori budget: non conta
    await vuoto.salvaRicorrenza(
      tipo: TipoMovimento.entrata,
      importo: 20000,
      contoId: conto,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 11, 27),
    );
    final previste = await vuoto.spesePreviste(oggi: DateTime(2026, 11, 22));
    expect(previste.totale, 15000);
    expect(previste.variabili, 1);
    final elenco = await vuoto.elencoSpesePreviste(
      oggi: DateTime(2026, 11, 22),
    );
    expect([for (final s in elenco) s.data.day], [25, 28, 30]);
    expect(elenco.fold(0, (t, s) => t + s.importo), previste.totale);
    expect(elenco.where((s) => s.importo == 0).length, previste.variabili);
    final dopo = await vuoto.spesePreviste(oggi: DateTime(2026, 11, 30));
    expect((dopo.totale, dopo.variabili), (0, 0));
  });
}

/// Riporta un database allo schema precedente alla versione 4.
Future<void> _togliRicorrenze(DatabaseDuckySaving db) async {
  await db.customStatement('DROP TABLE scadenze_in_attesa');
  await db.annulla.rimuoviTrigger();
  await db.customStatement('ALTER TABLE transazioni DROP COLUMN ricorrenza_id');
  await db.customStatement('DROP TABLE ricorrenze');
}
