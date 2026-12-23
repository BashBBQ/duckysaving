// SPDX-License-Identifier: GPL-3.0-or-later
// Importazione dei movimenti della banca nel database: doppioni, abbinamenti,
// categorie, collegamenti e "Da categorizzare".
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations_it.dart';
import 'package:duckysaving/ui/banche/movimenti_scaricati.dart';
import 'package:flutter_test/flutter_test.dart';

MovimentoBanca mov(String id, DateTime d, int importo, String? b) =>
    MovimentoBanca(
      idEsterno: id,
      data: d,
      importo: importo,
      beneficiario: b,
      causale: null,
      contabilizzato: true,
    );

void main() {
  mainOrdineCollegamenti();
  late DatabaseDuckySaving db;
  late String conto, altroConto, spesa, bar;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('ING', TipoConto.corrente);
    altroConto = await db.creaConto('Contanti', TipoConto.contanti);
    final g = await db.creaGruppo('Spese');
    spesa = await db.creaCategoria(g, 'Spesa');
    bar = await db.creaCategoria(g, 'Bar');
  });
  tearDown(() => db.close());

  test('scarico: nuove, abbinate, saltate e categorie', () async {
    // Inserita a mano il giorno prima, con lo stesso importo.
    final manuale = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 2),
      importo: -2500,
      beneficiario: 'Benzinaio',
      categoriaId: spesa,
    );
    // Storico: il Bar Sport è andato in Bar.
    await db.aggiungiTransazione(
      contoId: altroConto,
      data: DateTime(2026, 10, 1),
      importo: -300,
      beneficiario: 'Bar Sport',
      categoriaId: bar,
    );
    await db.salvaRegolaBeneficiario('esselunga', spesa);
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Conto Arancio',
      scadenzaConsenso: DateTime(2027, 5, 1),
    );

    final movimenti = [
      mov('m1', DateTime(2026, 11, 3), -2500, 'ENI 123'),
      mov('m2', DateTime(2026, 11, 3), -4210, 'ESSELUNGA MILANO'),
      mov('m3', DateTime(2026, 11, 4), -350, 'bar sport'),
      mov('m4', DateTime(2026, 11, 4), -999, 'Negozio nuovo'),
      mov('m5', DateTime(2026, 11, 5), 150000, 'Ditta Srl'),
    ];
    final ora = DateTime(2026, 11, 30, 10);
    final e = await db.importaMovimentiBanca(
      conto,
      movimenti,
      uid: 'h1',
      ora: ora,
    );
    expect(e, (
      nuove: 4,
      abbinate: 1,
      saltate: 0,
      daCategorizzare: 1,
      daAbbinare: 0,
      idNuove: e.idNuove,
    ));
    expect(e.idNuove, hasLength(4));

    final righe = await (db.select(
      db.transazioni,
    )..where((t) => t.contoId.equals(conto))).get();
    final per = {for (final t in righe) t.idEsterno: t};
    expect(per['m1']!.id, manuale);
    expect(per['m1']!.categoriaId, spesa);
    expect(per['m2']!.categoriaId, spesa);
    expect(per['m3']!.categoriaId, bar);
    expect(per['m4']!.categoriaId, isNull);
    expect(per['m5']!.categoriaId, isNull); // Entrata: va in Da assegnare.
    // Dalla banca: già riconciliate, anche l'abbinata.
    expect(per['m5']!.riconciliata, isTrue);
    expect(per['m1']!.riconciliata, isTrue);
    expect((await db.elencoCollegamentiBanca()).single.ultimoScarico, ora);

    // Secondo scarico con sovrapposizione: niente doppioni.
    final di2 = await db.importaMovimentiBanca(conto, movimenti);
    expect(di2, (
      nuove: 0,
      abbinate: 0,
      saltate: 5,
      daCategorizzare: 0,
      daAbbinare: 0,
      idNuove: di2.idNuove,
    ));
    expect(di2.idNuove, isEmpty);

    // Da categorizzare: solo l'uscita senza categoria.
    final da = await db.daCategorizzare();
    expect(da.map((t) => t.idEsterno), ['m4']);
  });

  test('scarico senza novità: data salvata, niente da annullare', () async {
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Conto Arancio',
      scadenzaConsenso: DateTime(2027, 5, 1),
    );
    final m = [mov('m1', DateTime(2026, 11, 3), -2500, 'ENI 123')];
    await db.importaMovimentiBanca(conto, m, uid: 'h1');
    await db.annulla.dimentica();
    final prima = await db.annulla.ultimo();
    final ora = DateTime(2026, 12, 6, 9, 40);
    final e = await db.importaMovimentiBanca(conto, m, uid: 'h1', ora: ora);
    expect(e.nuove + e.abbinate + e.daAbbinare, 0);
    expect((await db.elencoCollegamentiBanca()).single.ultimoScarico, ora);
    expect(await db.annulla.ultimo(), prima);
  });

  test('categorizza con regola la applica alle altre', () async {
    await db.importaMovimentiBanca(conto, [
      mov('a', DateTime(2026, 11, 1), -100, 'Amazon EU'),
      mov('b', DateTime(2026, 11, 2), -200, 'AMAZON Marketplace'),
      mov('c', DateTime(2026, 11, 2), -300, 'Altro'),
    ]);
    final a = (await db.daCategorizzare()).firstWhere(
      (t) => t.idEsterno == 'a',
    );
    final cambiate = await db.categorizza(a.id, spesa, regola: 'amazon');
    expect(cambiate, 2);
    expect((await db.daCategorizzare()).map((t) => t.idEsterno), ['c']);
    final regole = await db.elencoRegoleBeneficiario();
    expect(regole.single.testo, 'amazon');

    // Stesso testo: si aggiorna la regola, non se ne crea un'altra.
    await db.salvaRegolaBeneficiario(' Amazon ', bar);
    final dopo = await db.elencoRegoleBeneficiario();
    expect(dopo.single.categoriaId, bar);
  });

  test('collegamento: cambiando conto si riparte da capo', () async {
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027),
    );
    await db.importaMovimentiBanca(
      conto,
      [],
      uid: 'h1',
      ora: DateTime(2026, 11, 30),
    );
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027, 6),
    );
    var c = (await db.elencoCollegamentiBanca()).single;
    expect(c.ultimoScarico, DateTime(2026, 11, 30));
    expect(c.scadenzaConsenso, DateTime(2027, 6));
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: altroConto,
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027, 6),
    );
    c = (await db.elencoCollegamentiBanca()).single;
    expect(c.ultimoScarico, isNull);
    await db.eliminaCollegamentoBanca('h1');
    expect(await db.elencoCollegamentiBanca(), isEmpty);
  });

  test('dubbio: va in Da abbinare, poi stesso movimento o nuovo', () async {
    final a = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 2),
      importo: -1200,
      beneficiario: 'Pizzeria',
      categoriaId: spesa,
      nota: 'cena',
    );
    final b = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 6),
      importo: -1200,
      beneficiario: 'Cinema',
      categoriaId: bar,
    );
    final movimenti = [
      mov('d1', DateTime(2026, 11, 4), -1200, 'POS 1'),
      mov('d2', DateTime(2026, 11, 20), -1200, 'POS 2'),
    ];
    final e = await db.importaMovimentiBanca(conto, movimenti);
    expect(e.daAbbinare, 1);
    expect(e.nuove, 1);
    // Il movimento dubbio non entra nel registro.
    final prima = await db.select(db.transazioni).get();
    expect(prima.where((t) => t.idEsterno == 'd1'), isEmpty);

    var lista = await db.daAbbinare();
    expect(lista.single.movimento.idEsterno, 'd1');
    expect(lista.single.candidate.map((t) => t.id).toSet(), {a, b});

    // Nuovo scarico: il movimento in attesa non si duplica.
    final di2 = await db.importaMovimentiBanca(conto, movimenti);
    expect(di2.saltate, 2);
    expect(await db.daAbbinare(), hasLength(1));

    // Una transazione già della banca o sparita: il movimento resta in lista.
    final d2 = await (db.select(
      db.transazioni,
    )..where((t) => t.idEsterno.equals('d2'))).getSingle();
    await db.abbinaMovimento(lista.single.movimento.id, d2.id);
    await db.abbinaMovimento(lista.single.movimento.id, 'sparita');
    expect(await db.daAbbinare(), hasLength(1));
    expect(
      (await db.select(db.transazioni).get()).map((t) => t.idEsterno),
      contains('d2'),
    );

    await db.abbinaMovimento(lista.single.movimento.id, a);
    expect(await db.daAbbinare(), isEmpty);
    final pizza = await (db.select(
      db.transazioni,
    )..where((t) => t.id.equals(a))).getSingle();
    expect(pizza.idEsterno, 'd1');
    expect(pizza.categoriaId, spesa);
    // La dicitura della banca va in coda alla nota.
    expect(pizza.nota, 'cena · POS 1');
    expect(pizza.riconciliata, isTrue);

    // Un altro dubbio, risolto come nuovo.
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 7),
      importo: -1200,
    );
    await db.importaMovimentiBanca(conto, [
      mov('d3', DateTime(2026, 11, 9), -1200, 'Esselunga'),
    ]);
    lista = await db.daAbbinare();
    expect(lista.single.candidate, hasLength(2));
    await db.salvaRegolaBeneficiario('esselunga', spesa);
    await db.movimentoNuovo(lista.single.movimento.id);
    expect(await db.daAbbinare(), isEmpty);
    final nuova = await (db.select(
      db.transazioni,
    )..where((t) => t.idEsterno.equals('d3'))).getSingle();
    expect(nuova.importo, -1200);
    expect(nuova.categoriaId, spesa);
  });

  test('storico: esito di ogni movimento, ignora e ripristina', () async {
    Future<Map<String, MovimentoStorico>> storico() async => {
      for (final r in await db.storicoMovimentiBanca())
        r.movimento.idEsterno: r.movimento,
    };
    final manuale = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 2),
      importo: -2500,
      beneficiario: 'Benzinaio',
      categoriaId: spesa,
    );
    // Creata da una ricorrente.
    await db
        .into(db.transazioni)
        .insert(
          TransazioniCompanion.insert(
            id: 'ric',
            contoId: conto,
            data: DateTime(2026, 11, 1),
            importo: -5000,
            beneficiario: const Value('Affitto'),
            categoriaId: Value(spesa),
            ricorrenzaId: const Value('r1'),
          ),
        );
    // Due candidate per lo stesso importo: dubbio.
    for (final g in [5, 8]) {
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, g),
        importo: -1200,
        categoriaId: bar,
      );
    }
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Conto Arancio',
      scadenzaConsenso: DateTime(2027, 5, 1),
    );
    final movimenti = [
      mov('s1', DateTime(2026, 11, 3), -2500, 'ENI'),
      mov('s2', DateTime(2026, 11, 1), -5000, 'AFFITTO'),
      mov('s3', DateTime(2026, 11, 6), -1200, 'POS'),
      mov('s4', DateTime(2026, 11, 7), -800, 'Nuovo'),
    ];
    await db.importaMovimentiBanca(conto, movimenti, uid: 'h1');
    var s = await storico();
    expect(s['s1']!.esito, EsitoBanca.abbinataManuale);
    expect(s['s1']!.transazioneId, manuale);
    expect(s['s1']!.banca, 'ING');
    expect(s['s2']!.esito, EsitoBanca.abbinataRicorrente);
    expect(s['s2']!.transazioneId, 'ric');
    expect(s['s3']!.esito, EsitoBanca.daAbbinare);
    expect(s['s4']!.esito, EsitoBanca.nuova);
    final nuova = (await db.storicoMovimentiBanca()).firstWhere(
      (r) => r.movimento.idEsterno == 's4',
    );
    expect(nuova.transazione!.importo, -800);

    // Ignorato: esce da "Da abbinare" e non torna allo scarico dopo.
    await db.ignoraMovimento((await db.daAbbinare()).single.movimento.id);
    expect(await db.daAbbinare(), isEmpty);
    expect((await storico())['s3']!.esito, EsitoBanca.ignorato);
    final di2 = await db.importaMovimentiBanca(conto, movimenti, uid: 'h1');
    expect(di2.saltate, 4);
    expect(await db.daAbbinare(), isEmpty);
    expect(await db.select(db.storicoBanca).get(), hasLength(4));

    // Ripristinato: torna da abbinare, poi abbinato a mano.
    await db.ripristinaIgnorato((await storico())['s3']!.id);
    final lista = await db.daAbbinare();
    expect(lista.single.candidate, hasLength(2));
    await db.abbinaMovimento(
      lista.single.movimento.id,
      lista.single.candidate.first.id,
    );
    s = await storico();
    expect(s['s3']!.esito, EsitoBanca.abbinataManuale);
    expect(s['s3']!.transazioneId, lista.single.candidate.first.id);
  });

  test(
    'migrazione alla 13: lo storico parte dai movimenti già scaricati',
    () async {
      final dir = await Directory.systemTemp.createTemp('storico');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/b.sqlite');
      final vecchio = DatabaseDuckySaving(NativeDatabase(file));
      final c = await vecchio.creaConto('ING', TipoConto.corrente);
      await vecchio.salvaCollegamentoBanca(
        uid: 'h1',
        contoId: c,
        banca: 'ING',
        descrizione: 'Arancio',
        scadenzaConsenso: DateTime(2027, 5, 1),
      );
      await vecchio.aggiungiTransazione(
        contoId: c,
        data: DateTime(2026, 11, 2),
        importo: -1200,
      );
      await vecchio.aggiungiTransazione(
        contoId: c,
        data: DateTime(2026, 11, 4),
        importo: -1200,
      );
      await vecchio.importaMovimentiBanca(c, [
        mov('v1', DateTime(2026, 11, 3), -1200, 'POS'),
        mov('v2', DateTime(2026, 11, 20), -999, 'Negozio'),
      ]);
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement('DROP TABLE storico_banca');
      await vecchio.customStatement('PRAGMA user_version = 12');
      await vecchio.close();

      final nuovo = DatabaseDuckySaving(NativeDatabase(file));
      addTearDown(nuovo.close);
      final righe = {
        for (final r in await nuovo.storicoMovimentiBanca())
          r.movimento.idEsterno: r,
      };
      expect(righe['v1']!.movimento.esito, EsitoBanca.daAbbinare);
      expect(righe['v2']!.movimento.esito, EsitoBanca.registrato);
      expect(righe['v2']!.movimento.banca, 'ING');
      expect(righe['v2']!.transazione!.importo, -999);
    },
  );

  test(
    'migrazione alla 14: abbinate e scaricate riconciliate, dicitura in nota',
    () async {
      final dir = await Directory.systemTemp.createTemp('concilia');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/b.sqlite');
      final vecchio = DatabaseDuckySaving(NativeDatabase(file));
      final c = await vecchio.creaConto('ING', TipoConto.corrente);
      final manuale = await vecchio.aggiungiTransazione(
        contoId: c,
        data: DateTime(2026, 11, 2),
        importo: -1200,
        beneficiario: 'Bar',
        nota: 'caffè',
      );
      final libera = await vecchio.aggiungiTransazione(
        contoId: c,
        data: DateTime(2026, 11, 25),
        importo: -500,
      );
      await vecchio.importaMovimentiBanca(c, [
        mov('w1', DateTime(2026, 11, 3), -1200, 'POS BAR'),
        mov('w2', DateTime(2026, 11, 20), -999, 'Negozio'),
      ]);
      // Com'era prima della versione 14: niente riconciliata, nota intatta.
      await vecchio.annulla.rimuoviTrigger();
      await vecchio.customStatement(
        "UPDATE transazioni SET riconciliata = 0, nota = "
        "CASE WHEN id = '$manuale' THEN 'caffè' ELSE nota END",
      );
      await vecchio.customStatement('PRAGMA user_version = 13');
      await vecchio.close();

      final nuovo = DatabaseDuckySaving(NativeDatabase(file));
      addTearDown(nuovo.close);
      final per = {
        for (final t in await nuovo.select(nuovo.transazioni).get()) t.id: t,
      };
      expect(per[manuale]!.riconciliata, isTrue);
      expect(per[manuale]!.nota, 'caffè · POS BAR');
      expect(
        per.values.firstWhere((t) => t.idEsterno == 'w2').riconciliata,
        isTrue,
      );
      // Una spesa a mano non abbinata resta da riconciliare.
      expect(per[libera]!.riconciliata, isFalse);
    },
  );

  test('pulizia doppioni: unisce, tiene la manuale, si annulla', () async {
    final manuale = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 2),
      importo: -3000,
      beneficiario: 'Ristorante',
      categoriaId: bar,
      nota: 'compleanno',
    );
    final senzaCategoria = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 10),
      importo: -700,
    );
    // Doppioni nati prima dell'abbinamento: inseriti come dalla banca.
    for (final (id, giorno, importo, ben) in [
      ('x1', 4, -3000, 'POS RISTORANTE'),
      ('x2', 10, -700, 'TABACCHI'),
      ('x3', 20, -999, 'ALTRO'),
    ]) {
      await db
          .into(db.transazioni)
          .insert(
            TransazioniCompanion.insert(
              id: 'b-$id',
              contoId: conto,
              data: DateTime(2026, 11, giorno),
              importo: importo,
              beneficiario: Value(ben),
              categoriaId: Value(id == 'x2' ? spesa : null),
              idEsterno: Value(id),
            ),
          );
    }
    final coppie = await db.doppioniImportati();
    expect(
      {for (final c in coppie) c.banca.id: c.manuale.id},
      {'b-x1': manuale, 'b-x2': senzaCategoria},
    );
    await db.annulla.dimentica();
    final unite = await db.unisciDoppioni([
      for (final c in coppie) (banca: c.banca.id, manuale: c.manuale.id),
    ]);
    expect(unite, 2);
    var righe = await db.select(db.transazioni).get();
    expect(righe, hasLength(3));
    final r = righe.firstWhere((t) => t.id == manuale);
    expect(r.idEsterno, 'x1');
    expect(r.categoriaId, bar);
    expect(r.nota, 'compleanno · POS RISTORANTE');
    expect(r.riconciliata, isTrue);
    final s = righe.firstWhere((t) => t.id == senzaCategoria);
    expect(s.idEsterno, 'x2');
    expect(s.categoriaId, spesa); // Presa dalla copia della banca.
    expect(s.beneficiario, 'TABACCHI');
    expect(await db.doppioniImportati(), isEmpty);

    // Annulla: tutto torna com'era.
    expect(await db.annulla.annulla(), isTrue);
    righe = await db.select(db.transazioni).get();
    expect(righe, hasLength(5));
    expect(righe.firstWhere((t) => t.id == manuale).idEsterno, isNull);
    expect(await db.doppioniImportati(), hasLength(2));
  });

  test('trasferimenti: il lato del conto si abbina e si unisce', () async {
    final arancio = await db.creaConto('Conto Arancio', TipoConto.deposito);
    await db.aggiungiTrasferimento(
      daContoId: conto,
      aContoId: arancio,
      data: DateTime(2026, 11, 28),
      importo: 10000,
      nota: 'Giroconto arancio automatico',
    );
    final e = await db.importaMovimentiBanca(conto, [
      mov('g1', DateTime(2026, 11, 28), -10000, 'Giroconto automatico'),
    ]);
    expect((e.nuove, e.abbinate), (0, 1));
    final lato = await (db.select(
      db.transazioni,
    )..where((t) => t.contoId.equals(conto))).getSingle();
    expect(lato.trasferimentoId, isNotNull);
    expect(lato.idEsterno, 'g1');

    // Doppione già importato contro un trasferimento: resta il trasferimento.
    await db.aggiungiTrasferimento(
      daContoId: conto,
      aContoId: arancio,
      data: DateTime(2026, 11, 29),
      importo: 10000,
    );
    await db
        .into(db.transazioni)
        .insert(
          TransazioniCompanion.insert(
            id: 'b-g2',
            contoId: conto,
            data: DateTime(2026, 11, 29),
            importo: -10000,
            categoriaId: Value(spesa),
            idEsterno: const Value('g2'),
          ),
        );
    final coppie = await db.doppioniImportati();
    expect(coppie.single.banca.id, 'b-g2');
    expect(coppie.single.manuale.trasferimentoId, isNotNull);
    await db.unisciDoppioni([
      (banca: 'b-g2', manuale: coppie.single.manuale.id),
    ]);
    final unito = await (db.select(
      db.transazioni,
    )..where((t) => t.idEsterno.equals('g2'))).getSingle();
    expect(unito.trasferimentoId, isNotNull);
    expect(unito.categoriaId, isNull);
    expect(await db.doppioniImportati(), isEmpty);
  });

  test('un beneficiario scritto a mano non si riscrive allo scarico', () async {
    final e = await db.importaMovimentiBanca(conto, [
      mov('v1', DateTime(2026, 11, 24), -630, 'Stazione'),
    ]);
    await (db.update(
      db.transazioni,
    )..where((r) => r.id.equals(e.idNuove.single))).write(
      const TransazioniCompanion(
        beneficiario: Value('Bar presso Stazione'),
        nota: Value(null),
      ),
    );
    await db.importaMovimentiBanca(conto, []);
    final t = await db.select(db.transazioni).getSingle();
    expect(t.beneficiario, 'Bar presso Stazione');
    expect(t.nota, isNull);
  });

  test('salvato con il transaction_id: conta come già scaricato', () async {
    // Come lo salvava la versione di prima, senza entry_reference.
    await db.importaMovimentiBanca(conto, [
      mov('t1', DateTime(2026, 11, 24), -630, 'Bar'),
      mov('t2', DateTime(2026, 11, 25), -700, 'Edicola'),
    ]);
    // Uno resta solo nello storico.
    final eliminata = await (db.select(
      db.transazioni,
    )..where((r) => r.idEsterno.equals('t2'))).getSingle();
    await db.eliminaTransazione(eliminata.id);

    final e = await db.importaMovimentiBanca(
      conto,
      movimentiDaJson([
        for (final (id, giorno, importo) in [
          ('t1', '24', '6.30'),
          ('t2', '25', '7.00'),
          ('t3', '26', '8.00'),
        ])
          {
            'transaction_id': id,
            'status': 'BOOK',
            'booking_date': '2026-11-$giorno',
            'credit_debit_indicator': 'DBIT',
            'transaction_amount': {'amount': importo, 'currency': 'EUR'},
          },
      ]),
    );

    expect((e.saltate, e.nuove), (2, 1));
    final ids = [
      for (final t in await db.select(db.transazioni).get()) t.idEsterno,
    ];
    expect(ids, contains('t1'));
    expect(ids, isNot(contains('t3')));
    expect(ids, hasLength(2));
  });

  test('data di partenza: il passato registrato a mano non entra', () async {
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027),
    );
    var c = (await db.elencoCollegamentiBanca()).single;
    expect((c.inizioScelto, c.dataInizio), (false, null));

    await db.impostaDataInizio('h1', DateTime(2026, 11, 20, 15));
    final e = await db.importaMovimentiBanca(conto, [
      mov('p1', DateTime(2026, 11, 19), -100, 'Prima'),
      mov('p2', DateTime(2026, 11, 20), -200, 'Dal giorno'),
      mov('p3', DateTime(2026, 11, 25), -300, 'Dopo'),
    ], uid: 'h1');
    expect(e.nuove, 2);
    final ids = {
      for (final t in await db.select(db.transazioni).get()) t.idEsterno,
    };
    expect(ids, {'p2', 'p3'});

    // Il rinnovo del consenso tiene la scelta.
    await db.salvaCollegamentoBanca(
      uid: 'h1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027, 6),
    );
    c = (await db.elencoCollegamentiBanca()).single;
    expect((c.inizioScelto, c.dataInizio), (true, DateTime(2026, 11, 20)));
    expect(c.ultimoScarico, isNotNull);

    // "Tutto": nessun filtro, e lo scarico riparte da capo.
    await db.impostaDataInizio('h1', null);
    c = (await db.elencoCollegamentiBanca()).single;
    expect((c.inizioScelto, c.dataInizio, c.ultimoScarico), (true, null, null));
    final e2 = await db.importaMovimentiBanca(conto, [
      mov('p1', DateTime(2026, 11, 19), -100, 'Prima'),
      mov('p2', DateTime(2026, 11, 20), -200, 'Dal giorno'),
    ], uid: 'h1');
    expect((e2.nuove, e2.saltate), (1, 1));
  });

  test('bonifico tra due banche collegate diventa un trasferimento', () async {
    final webank = await db.creaConto('Webank', TipoConto.corrente);
    for (final (uid, c, banca) in [
      ('h-ing', conto, 'ING'),
      ('h-wb', webank, 'Webank'),
    ]) {
      await db.salvaCollegamentoBanca(
        uid: uid,
        contoId: c,
        banca: banca,
        descrizione: banca,
        scadenzaConsenso: DateTime(2027, 5, 1),
      );
    }
    await db.salvaRegolaBeneficiario('mario', spesa);
    final a = await db.importaMovimentiBanca(conto, [
      mov('i1', DateTime(2026, 11, 10), -30000, 'Mario Rossi'),
      mov('i2', DateTime(2026, 11, 10), -1500, 'Bar'),
    ], uid: 'h-ing');
    final b = await db.importaMovimentiBanca(webank, [
      mov('w1', DateTime(2026, 11, 11), 30000, 'Mario Rossi'),
    ], uid: 'h-wb');
    final n = await db.unisciTrasferimentiBanca([...a.idNuove, ...b.idNuove]);
    expect(n, 1);
    final righe = await db.select(db.transazioni).get();
    final coppia = [
      for (final t in righe)
        if (t.importo.abs() == 30000) t,
    ];
    expect(coppia, hasLength(2));
    expect(coppia[0].trasferimentoId, isNotNull);
    expect(coppia[0].trasferimentoId, coppia[1].trasferimentoId);
    expect(coppia.every((t) => t.categoriaId == null), isTrue);
    // Il trasferimento non resta tra le uscite da categorizzare.
    expect([for (final t in await db.daCategorizzare()) t.importo], [-1500]);
    // Una seconda volta non cambia nulla.
    expect(await db.unisciTrasferimentiBanca(a.idNuove), 0);
  });

  // L'altra metà arriva in un secondo scarico, tre giorni dopo, attraverso
  // il cambio dell'ora legale in Europa (28 marzo, 31 ottobre 2027) e negli
  // Stati Uniti (14 marzo, 7 novembre 2027).
  for (final (prima, dopo) in [
    (DateTime(2027, 3, 26), DateTime(2027, 3, 29)),
    (DateTime(2027, 10, 29), DateTime(2027, 11, 1)),
    (DateTime(2027, 3, 12), DateTime(2027, 3, 15)),
    (DateTime(2027, 11, 5), DateTime(2027, 11, 8)),
  ]) {
    test('bonifico del ${prima.day}/${prima.month} arrivato il '
        '${dopo.day}/${dopo.month}: trasferimento', () async {
      final webank = await db.creaConto('Webank', TipoConto.corrente);
      for (final (uid, c) in [('h-ing', conto), ('h-wb', webank)]) {
        await db.salvaCollegamentoBanca(
          uid: uid,
          contoId: c,
          banca: uid,
          descrizione: uid,
          scadenzaConsenso: DateTime(2028, 5, 1),
        );
      }
      await db.importaMovimentiBanca(conto, [
        mov('i1', prima, -30000, 'Mario Rossi'),
      ], uid: 'h-ing');
      final b = await db.importaMovimentiBanca(webank, [
        mov('w1', dopo, 30000, 'Mario Rossi'),
      ], uid: 'h-wb');
      expect(await db.unisciTrasferimentiBanca(b.idNuove), 1);
    });
  }

  test('trasferimento trasformato in spesa: l\'altra metà della banca '
      'resta', () async {
    final webank = await db.creaConto('Webank', TipoConto.corrente);
    for (final (uid, c) in [('h-ing', conto), ('h-wb', webank)]) {
      await db.salvaCollegamentoBanca(
        uid: uid,
        contoId: c,
        banca: uid,
        descrizione: uid,
        scadenzaConsenso: DateTime(2027, 5, 1),
      );
    }
    final a = await db.importaMovimentiBanca(conto, [
      mov('i1', DateTime(2026, 11, 10), -30000, 'Mario Rossi'),
    ], uid: 'h-ing');
    final b = await db.importaMovimentiBanca(webank, [
      mov('w1', DateTime(2026, 11, 11), 30000, 'Mario Rossi'),
    ], uid: 'h-wb');
    await db.unisciTrasferimentiBanca([...a.idNuove, ...b.idNuove]);

    await db.modificaTransazione(
      a.idNuove.single,
      tipo: TipoMovimento.uscita,
      importo: 30000,
      contoId: conto,
      categoriaId: bar,
      data: DateTime(2026, 11, 10),
    );

    final righe = {
      for (final t in await db.select(db.transazioni).get()) t.idEsterno: t,
    };
    expect(righe.keys, unorderedEquals(['i1', 'w1']));
    expect(righe['i1']!.categoriaId, bar);
    expect(righe['i1']!.trasferimentoId, isNull);
    final altra = righe['w1']!;
    expect((altra.contoId, altra.importo), (webank, 30000));
    expect(altra.trasferimentoId, isNull);
    expect(altra.categoriaId, isNull);
    expect(altra.riconciliata, isTrue);
  });

  test('cambiando conto a un trasferimento, il movimento della banca resta '
      'sul suo', () async {
    final webank = await db.creaConto('Webank', TipoConto.corrente);
    final cassa = await db.creaConto('Cassa', TipoConto.contanti);
    for (final (uid, c) in [('h-ing', conto), ('h-wb', webank)]) {
      await db.salvaCollegamentoBanca(
        uid: uid,
        contoId: c,
        banca: uid,
        descrizione: uid,
        scadenzaConsenso: DateTime(2027, 5, 1),
      );
    }
    final a = await db.importaMovimentiBanca(conto, [
      mov('i1', DateTime(2026, 11, 10), -30000, 'Mario Rossi'),
    ], uid: 'h-ing');
    final b = await db.importaMovimentiBanca(webank, [
      mov('w1', DateTime(2026, 11, 11), 30000, 'Mario Rossi'),
    ], uid: 'h-wb');
    await db.unisciTrasferimentiBanca([...a.idNuove, ...b.idNuove]);

    await db.modificaTransazione(
      a.idNuove.single,
      tipo: TipoMovimento.trasferimento,
      importo: 30000,
      contoId: conto,
      versoContoId: cassa,
      data: DateTime(2026, 11, 10),
    );

    final righe = await db.select(db.transazioni).get();
    final banca = righe.singleWhere((t) => t.idEsterno == 'w1');
    expect((banca.contoId, banca.importo), (webank, 30000));
    expect(banca.trasferimentoId, isNull);
    final uscita = righe.singleWhere((t) => t.idEsterno == 'i1');
    final entrata = righe.singleWhere((t) => t.contoId == cassa);
    expect((entrata.importo, entrata.idEsterno), (30000, null));
    expect(entrata.trasferimentoId, uscita.trasferimentoId);
    expect(uscita.trasferimentoId, isNotNull);
  });

  test(
    'conto fuori budget: niente categorie, trasferimenti con il budget',
    () async {
      final deposito = await db.creaConto(
        'Deposito',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      for (final (uid, c) in [('h-ing', conto), ('h-dep', deposito)]) {
        await db.salvaCollegamentoBanca(
          uid: uid,
          contoId: c,
          banca: 'ING',
          descrizione: uid,
          scadenzaConsenso: DateTime(2027, 5, 1),
        );
      }
      await db.salvaRegolaBeneficiario('esselunga', spesa);
      await db.salvaRegolaBeneficiario('risparmio', bar);
      // Spesa scritta a mano sul conto fuori budget: si abbina.
      final manuale = await db.aggiungiTransazione(
        contoId: deposito,
        data: DateTime(2026, 11, 3),
        importo: -800,
        beneficiario: 'Commissione',
      );
      final dep = await db.importaMovimentiBanca(deposito, [
        mov('f1', DateTime(2026, 11, 3), -800, 'Commissione'),
        // Una regola che varrebbe nel budget: fuori budget nessuna categoria.
        mov('f2', DateTime(2026, 11, 4), -4000, 'Esselunga'),
        mov('f3', DateTime(2026, 11, 10), 20000, 'Risparmio'),
      ], uid: 'h-dep');
      expect((dep.nuove, dep.abbinate, dep.daCategorizzare), (2, 1, 0));
      final abbinata = await (db.select(
        db.transazioni,
      )..where((t) => t.id.equals(manuale))).getSingle();
      expect(abbinata.idEsterno, 'f1');
      final esselunga = await (db.select(
        db.transazioni,
      )..where((t) => t.idEsterno.equals('f2'))).getSingle();
      expect(esselunga.categoriaId, isNull);
      // Le uscite fuori budget non vanno in "Da categorizzare".
      expect(await db.daCategorizzare(), isEmpty);

      // Bonifico dal conto nel budget al conto fuori budget: diventa un
      // trasferimento; la metà nel budget tiene la categoria (è una spesa).
      final ing = await db.importaMovimentiBanca(conto, [
        mov('i1', DateTime(2026, 11, 10), -20000, 'Risparmio'),
      ], uid: 'h-ing');
      final n = await db.unisciTrasferimentiBanca([
        ...ing.idNuove,
        ...dep.idNuove,
      ]);
      expect(n, 1);
      final righe = await db.select(db.transazioni).get();
      final uscita = righe.firstWhere((t) => t.idEsterno == 'i1');
      final entrata = righe.firstWhere((t) => t.idEsterno == 'f3');
      expect(uscita.trasferimentoId, isNotNull);
      expect(uscita.trasferimentoId, entrata.trasferimentoId);
      expect(uscita.categoriaId, bar);
      expect(entrata.categoriaId, isNull);
      // Nel budget conta come spesa della categoria Bar; il conto fuori
      // budget non tocca il budget.
      final b = await db.budgetDelMese(const Mese(2026, 11));
      expect(b.voce(bar)!.attivita, -20000);
      expect(b.voce(spesa)!.attivita, 0);
    },
  );

  test(
    'trasferimento verso fuori budget senza categoria: da categorizzare',
    () async {
      final deposito = await db.creaConto(
        'Deposito',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      for (final (uid, c) in [('h-ing', conto), ('h-dep', deposito)]) {
        await db.salvaCollegamentoBanca(
          uid: uid,
          contoId: c,
          banca: 'ING',
          descrizione: uid,
          scadenzaConsenso: DateTime(2027, 5, 1),
        );
      }
      final ing = await db.importaMovimentiBanca(conto, [
        mov('i1', DateTime(2026, 11, 10), -5000, 'Giroconto'),
      ], uid: 'h-ing');
      final dep = await db.importaMovimentiBanca(deposito, [
        mov('f1', DateTime(2026, 11, 10), 5000, 'Giroconto'),
      ], uid: 'h-dep');
      await db.unisciTrasferimentiBanca([...ing.idNuove, ...dep.idNuove]);
      expect([for (final t in await db.daCategorizzare()) t.idEsterno], ['i1']);
    },
  );

  group('ricorrenza e movimento già scaricato', () {
    Future<void> scarica(DateTime d, int importo) =>
        db.importaMovimentiBanca(conto, [mov('w1', d, importo, 'Wind')]);

    Future<String> ricorrenza() => db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 999,
      contoId: conto,
      categoriaId: bar,
      beneficiario: 'Wind Tre',
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 12, 1),
    );

    Future<List<Transazione>> registro() => (db.select(
      db.transazioni,
    )..where((t) => t.contoId.equals(conto))).get();

    test('si lega al movimento già scaricato, senza doppione', () async {
      await scarica(DateTime(2026, 12, 3), -999);
      final id = await ricorrenza();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 5));
      final righe = await registro();
      expect(righe, hasLength(1));
      expect(righe.single.idEsterno, 'w1');
      expect(righe.single.ricorrenzaId, id);
      expect(righe.single.categoriaId, bar);
      expect(righe.single.importo, -999);
    });

    test('importo o data diversi: la ricorrenza crea la sua riga', () async {
      await scarica(DateTime(2026, 12, 20), -999);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 12, 1),
        importo: -1000,
        beneficiario: 'Altro',
      );
      await ricorrenza();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 5));
      final righe = await registro();
      expect(righe, hasLength(3));
      expect(righe.where((t) => t.ricorrenzaId != null), hasLength(1));
    });

    test('un movimento già legato a una ricorrenza non si riusa', () async {
      await scarica(DateTime(2026, 12, 3), -999);
      await ricorrenza();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 5));
      await ricorrenza();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 5));
      expect(await registro(), hasLength(2));
    });
  });

  test('movimenti in attesa: solo quelli che la banca non ha ancora', () async {
    Future<String> t(
      DateTime d,
      int importo,
      String nome, {
      bool riconciliata = false,
      String? c,
    }) => db.aggiungiTransazione(
      contoId: c ?? conto,
      data: d,
      importo: importo,
      beneficiario: nome,
      riconciliata: riconciliata,
    );
    await t(DateTime(2026, 12, 5), -599, 'Telefono');
    await t(DateTime(2026, 11, 1), -100, 'Vecchia');
    await t(DateTime(2026, 12, 5), -200, 'Riconciliata', riconciliata: true);
    await t(DateTime(2026, 12, 5), -300, 'Altro conto', c: altroConto);
    final scaricata = await t(DateTime(2026, 12, 4), -400, 'Scaricata');
    await (db.update(db.transazioni)..where((r) => r.id.equals(scaricata)))
        .write(const TransazioniCompanion(idEsterno: Value('x1')));
    // Già arrivata dalla banca, in attesa di scelta in "Da abbinare".
    final candidata = await t(DateTime(2026, 12, 3), -500, 'Candidata');
    await db
        .into(db.movimentiDaAbbinare)
        .insert(
          MovimentiDaAbbinareCompanion.insert(
            id: 'm1',
            contoId: conto,
            idEsterno: 'x2',
            data: DateTime(2026, 12, 3),
            importo: -500,
            candidati: candidata,
          ),
        );

    final attesa = await db.movimentiInAttesaBanca(
      conto,
      oggi: DateTime(2026, 12, 7, 15),
    );
    expect([for (final m in attesa) (m.nome, m.importo)], [('Telefono', -599)]);
  });

  group('trasferimenti: etichetta e suggerimento', () {
    late String hype;
    setUp(() async {
      hype = await db.creaConto('HYPE', TipoConto.corrente);
      for (final (uid, c) in [('h-ing', conto), ('h-hy', hype)]) {
        await db.salvaCollegamentoBanca(
          uid: uid,
          contoId: c,
          banca: uid,
          descrizione: uid,
          scadenzaConsenso: DateTime(2027, 5, 1),
        );
      }
    });

    test('un giroconto unito non dice «Entrata, va in Da assegnare»', () async {
      final a = await db.importaMovimentiBanca(conto, [
        mov('i1', DateTime(2026, 12, 14), -40000, 'Giroconto'),
      ], uid: 'h-ing');
      final b = await db.importaMovimentiBanca(hype, [
        mov('y1', DateTime(2026, 12, 15), 40000, 'REGALI NATALE'),
      ], uid: 'h-hy');
      expect(
        await db.unisciTrasferimentiBanca([...a.idNuove, ...b.idNuove]),
        1,
      );
      final l = AppLocalizationsIt();
      final testi = [
        for (final r in await db.storicoMovimentiBanca()) testoEsito(l, r),
      ];
      expect(testi.any((t) => t.contains('Da assegnare')), isFalse);
      expect(testi, everyElement(contains('Trasferimento')));
    });

    test('entrata senza altra metà: dice che va in Da assegnare', () async {
      await db.importaMovimentiBanca(hype, [
        mov('y1', DateTime(2026, 12, 15), 40000, 'Regalo'),
      ], uid: 'h-hy');
      final r = (await db.storicoMovimentiBanca()).single;
      expect(
        testoEsito(AppLocalizationsIt(), r),
        contains('Entrata, va in Da assegnare'),
      );
    });

    test('suggerisce l\'altra metà e la conferma', () async {
      // Metà scritta a mano sul conto ING (non collegata, senza id).
      final manuale = await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 12, 10),
        importo: -40000,
        categoriaId: spesa,
      );
      final b = await db.importaMovimentiBanca(hype, [
        mov('y1', DateTime(2026, 12, 15), 40000, 'REGALI NATALE'),
      ], uid: 'h-hy');
      // Cinque giorni: oltre il limite, niente suggerimento.
      expect(await db.suggerimentiTrasferimento(b.idNuove), isEmpty);
      await (db.update(db.transazioni)..where((t) => t.id.equals(manuale)))
          .write(TransazioniCompanion(data: Value(DateTime(2026, 12, 13))));
      final sugg = await db.suggerimentiTrasferimento(b.idNuove);
      expect(sugg[b.idNuove.single]?.id, manuale);
      expect(
        await db.confermaTrasferimentoSuggerito(b.idNuove.single, manuale),
        isTrue,
      );
      final righe = await db.select(db.transazioni).get();
      final coppia = [
        for (final t in righe)
          if (t.importo.abs() == 40000) t,
      ];
      expect(coppia[0].trasferimentoId, isNotNull);
      expect(coppia[0].trasferimentoId, coppia[1].trasferimentoId);
      expect(coppia.every((t) => t.categoriaId == null), isTrue);
      // Ormai è un trasferimento: nessun altro suggerimento e niente bis.
      expect(await db.suggerimentiTrasferimento(b.idNuove), isEmpty);
      expect(
        await db.confermaTrasferimentoSuggerito(b.idNuove.single, manuale),
        isFalse,
      );
    });
  });
}

void mainOrdineCollegamenti() {
  late DatabaseDuckySaving db;
  late String conto;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('ING', TipoConto.corrente);
  });
  tearDown(() => db.close());

  Future<void> collega(String id, String descrizione) =>
      db.salvaCollegamentoBanca(
        uid: id,
        contoId: conto,
        banca: 'ING',
        descrizione: descrizione,
        scadenzaConsenso: DateTime(2027),
      );

  Future<List<String>> ordine() async => [
    for (final c in await db.elencoCollegamentiBanca()) c.id,
  ];

  test('conti collegati: ordine scelto a mano, nuovi in fondo', () async {
    await collega('b', 'Beta');
    await collega('a', 'Alfa');
    await collega('c', 'Gamma');
    // Senza una scelta, i nuovi vanno in fondo.
    expect(await ordine(), ['b', 'a', 'c']);
    await db.riordinaCollegamenti(['c', 'a', 'b']);
    expect(await ordine(), ['c', 'a', 'b']);
    // Rinnovare il consenso non sposta il conto.
    await collega('a', 'Alfa rinnovato');
    expect(await ordine(), ['c', 'a', 'b']);
    await collega('d', 'Delta');
    expect(await ordine(), ['c', 'a', 'b', 'd']);
  });
}
