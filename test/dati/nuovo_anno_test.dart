// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/nuovo_anno.dart';
import 'package:flutter_test/flutter_test.dart';

import 'archivio_budget_test.dart' show archivioIn;

void main() {
  late DatabaseDuckySaving vecchio, nuovo;
  late String conto, deposito, chiuso, gruppo, cibo, auto;

  const partenza = Mese(2027, 1);
  const novembre = Mese(2026, 11);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    vecchio = DatabaseDuckySaving(NativeDatabase.memory());
    nuovo = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await vecchio.creaConto('Corrente', TipoConto.corrente);
    deposito = await vecchio.creaConto(
      'Deposito',
      TipoConto.deposito,
      ordine: 1,
      fuoriBudget: true,
    );
    chiuso = await vecchio.creaConto(
      'Vecchio',
      TipoConto.contanti,
      chiuso: true,
    );
    gruppo = await vecchio.creaGruppo('Vita');
    cibo = await vecchio.creaCategoria(gruppo, 'Cibo', spesaFissa: true);
    auto = await vecchio.creaCategoria(
      gruppo,
      'Auto',
      ordine: 1,
      sforamento: GestioneSforamento.categoria,
    );
    await vecchio.impostaSaldoIniziale(conto, 100000, DateTime(2026, 10, 1));
    await vecchio.impostaSaldoIniziale(deposito, 5000, DateTime(2026, 10, 1));
    await vecchio.assegna(cibo, novembre, 30000);
    await vecchio.assegna(auto, novembre, 1000);
    await vecchio.assegna(cibo, const Mese(2026, 12), 20000);
    await vecchio.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 5),
      importo: -12345,
      categoriaId: cibo,
    );
    await vecchio.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 5),
      importo: -4000,
      categoriaId: auto,
    );
  });
  tearDown(() async {
    await vecchio.close();
    await nuovo.close();
  });

  Future<void> prepara({bool riporta = true, Mese? modello = novembre}) =>
      preparaNuovoAnno(
        da: vecchio,
        a: nuovo,
        partenza: partenza,
        modello: modello,
        riporta: riporta,
      );

  Future<Map<String, VoceBudget>> voci(
    DatabaseDuckySaving db,
    Mese mese,
  ) async {
    final riepilogo = await db.budgetDelMese(mese);
    final nomi = {
      for (final (_, c) in await db.categorieOrdinate()) c.id: c.nome,
    };
    return {for (final v in riepilogo.voci) nomi[v.categoriaId]!: v};
  }

  Future<String> categoria(
    String nome, {
    Obiettivo? obiettivo,
    int ordine = 2,
  }) =>
      vecchio.creaCategoria(gruppo, nome, ordine: ordine, obiettivo: obiettivo);

  test('conti aperti con il saldo alla partenza, senza transazioni', () async {
    await vecchio.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 3),
      importo: -999,
      categoriaId: cibo,
    );
    await prepara();

    final saldi = await nuovo.saldiConti();
    expect(
      [
        for (final s in saldi)
          (s.conto.nome, s.conto.fuoriBudget, s.riconciliato),
      ],
      [('Corrente', false, 83655), ('Deposito', true, 5000)],
    );
    expect(await nuovo.saldiConti(chiusi: true), isEmpty);
    final righe = await nuovo.select(nuovo.transazioni).get();
    expect(righe.every((t) => t.saldoIniziale), isTrue);
    expect(righe.map((t) => t.data).toSet(), {DateTime(2027, 1, 1)});
    expect(chiuso, isNotEmpty);
  });

  test('il disponibile si riporta e Da assegnare torna', () async {
    // Fine dicembre: Cibo 300 + 200 − 123,45; Auto 10 − 40 (resta negativa).
    final prima = await vecchio.budgetDelMese(partenza);
    await prepara();

    final dopo = await voci(nuovo, partenza);
    expect(dopo['Cibo']!.assegnato, 30000 + 37655);
    expect(dopo['Auto']!.assegnato, 1000 - 3000);
    expect(
      (await nuovo.budgetDelMese(partenza)).daAssegnare,
      prima.daAssegnare - 31000,
    );
  });

  test('senza riporto resta solo il mese modello', () async {
    await prepara(riporta: false);

    final dopo = await voci(nuovo, partenza);
    expect(dopo['Cibo']!.assegnato, 30000);
    expect(dopo['Auto']!.assegnato, 1000);
    expect((await nuovo.budgetDelMese(partenza)).daAssegnare, 83655 - 31000);
    expect(await nuovo.select(nuovo.assegnazioni).get(), hasLength(2));
  });

  test('solo riporto: Da assegnare resta quello di prima', () async {
    final prima = await vecchio.budgetDelMese(partenza);
    await prepara(modello: null);

    final dopo = await voci(nuovo, partenza);
    expect(dopo['Cibo']!.assegnato, 37655);
    expect(dopo['Auto']!.assegnato, -3000);
    expect(
      (await nuovo.budgetDelMese(partenza)).daAssegnare,
      prima.daAssegnare,
    );
  });

  test('categorie con le loro impostazioni, anche nascoste', () async {
    final nascosta = await categoria('Palestra');
    await vecchio.assegna(nascosta, novembre, 700);
    await vecchio.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 8),
      importo: -700,
      categoriaId: nascosta,
    );
    await vecchio.impostaNascosta(nascosta, true);
    await prepara();

    expect(
      [for (final (g, c) in await nuovo.categorieOrdinate()) (g.nome, c.nome)],
      [('Vita', 'Cibo'), ('Vita', 'Auto')],
    );
    final tutte = await nuovo.categorieOrdinate();
    expect(tutte.first.$2.spesaFissa, isTrue);
    expect(tutte.last.$2.sforamento, GestioneSforamento.categoria);
    expect((await nuovo.categorieNascoste()).single.$2.nome, 'Palestra');
    // Nel mese modello aveva 700, ma è nascosta: non riceve nulla.
    expect(
      (await nuovo.select(nuovo.assegnazioni).get()).map((x) => x.categoriaId),
      isNot(contains(nascosta)),
    );
  });

  test('obiettivi: via quelli scaduti o raggiunti', () async {
    await categoria(
      'Scaduto',
      obiettivo: const Obiettivo(importo: 100, scadenza: Mese(2026, 12)),
    );
    await categoria(
      'Aperto',
      ordine: 3,
      obiettivo: const Obiettivo(importo: 90000, scadenza: Mese(2027, 1)),
    );
    final raggiunto = await categoria(
      'Raggiunto',
      ordine: 4,
      obiettivo: const Obiettivo(importo: 500),
    );
    await vecchio.assegna(raggiunto, novembre, 500);
    await prepara();

    final obiettivi = {
      for (final (_, c) in await nuovo.categorieOrdinate())
        c.nome: (c.obiettivoImporto, c.obiettivoScadenza),
    };
    expect(obiettivi['Scaduto'], (null, null));
    expect(obiettivi['Raggiunto'], (null, null));
    expect(obiettivi['Aperto'], (90000, 202701));
  });

  test('ricorrenti: prossima scadenza dalla partenza', () async {
    Future<void> ricorrente(
      String nome,
      Frequenza frequenza,
      DateTime prossima, {
      DateTime? fine,
    }) => vecchio.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 1000,
      contoId: conto,
      beneficiario: nome,
      categoriaId: cibo,
      frequenza: frequenza,
      prossima: prossima,
      fine: fine,
    );

    await ricorrente('Affitto', Frequenza.mensile, DateTime(2026, 10, 31));
    await ricorrente('Bollo', Frequenza.annuale, DateTime(2027, 5, 10));
    await ricorrente(
      'Rata finita',
      Frequenza.mensile,
      DateTime(2026, 10, 1),
      fine: DateTime(2026, 12, 31),
    );
    await ricorrente('Una volta', Frequenza.unaVolta, DateTime(2026, 12, 20));
    await vecchio.generaRicorrenti(oggi: DateTime(2026, 12, 8));
    final affitto = (await vecchio.elencoRicorrenze()).firstWhere(
      (r) => r.ricorrenza.beneficiario == 'Affitto',
    );
    await vecchio.impostaPausa(affitto.ricorrenza.id, true);
    await prepara();

    final copiate = {
      for (final r in await nuovo.select(nuovo.ricorrenze).get())
        r.beneficiario: r,
    };
    expect(copiate.keys.toSet(), {'Affitto', 'Bollo'});
    DateTime prossima(String nome) {
      final r = copiate[nome]!;
      return scadenza(r.inizio, r.frequenza, r.generate);
    }

    expect(prossima('Affitto'), DateTime(2027, 1, 31));
    expect(prossima('Bollo'), DateTime(2027, 5, 10));
    expect(copiate['Affitto']!.inPausa, isTrue);
    final nomi = {
      for (final (_, c) in await nuovo.categorieOrdinate()) c.id: c.nome,
    };
    expect(nomi[copiate['Affitto']!.categoriaId], 'Cibo');
    expect(await nuovo.generaRicorrenti(oggi: DateTime(2026, 12, 31)), 0);
  });

  test('trasferimento ricorrente e regole per beneficiario', () async {
    await vecchio.salvaRicorrenza(
      tipo: TipoMovimento.trasferimento,
      importo: 2000,
      contoId: conto,
      versoContoId: deposito,
      categoriaId: auto,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2027, 1, 2),
    );
    await vecchio.salvaRegolaBeneficiario('market', cibo);
    await prepara();

    final r = (await nuovo.elencoRicorrenze()).single;
    final conti = {
      for (final s in await nuovo.saldiConti()) s.conto.id: s.conto.nome,
    };
    expect(conti[r.ricorrenza.contoId], 'Corrente');
    expect(conti[r.ricorrenza.versoContoId], 'Deposito');
    expect(await nuovo.elencoRegoleBeneficiario(), hasLength(1));
    expect(await nuovo.elencoCollegamentiBanca(), isEmpty);
  });

  test('il budget vecchio resta com\'era', () async {
    Future<List<int>> conta() async => [
      for (final t in vecchio.allTables) (await vecchio.select(t).get()).length,
    ];
    final prima = await conta();
    await prepara();
    expect(await conta(), prima);
  });

  test('un budget protetto resta protetto con la stessa password', () async {
    final cartella = Directory.systemTemp.createTempSync('duckysaving');
    addTearDown(() => cartella.deleteSync(recursive: true));
    final archivio = archivioIn(cartella);
    final voce = await archivio.daAprire();
    final db = archivio.apri(voce);
    await db.creaConto('Cassa', TipoConto.contanti);
    final chiave = await archivio.proteggi(voce, db, 'password-lunga');

    final nuova = await creaNuovoAnno(
      archivio: archivio,
      voce: voce,
      db: db,
      chiave: chiave,
      nome: 'Anno nuovo',
      partenza: partenza,
      modello: novembre,
    );
    await db.close();

    expect(archivio.protetto(nuova), isTrue);
    final riaperta = await archivio.apriConChiave(
      nuova,
      await archivio.sblocca(nuova, 'password-lunga'),
    );
    expect((await riaperta.saldiConti()).single.conto.nome, 'Cassa');
    await riaperta.close();
  });

  test('chiave illeggibile: nessuna copia senza password', () async {
    final cartella = Directory.systemTemp.createTempSync('duckysaving');
    addTearDown(() => cartella.deleteSync(recursive: true));
    final archivio = archivioIn(cartella);
    final voce = await archivio.daAprire();
    final db = archivio.apri(voce);
    addTearDown(db.close);
    await db.creaConto('Cassa', TipoConto.contanti);
    final chiave = await archivio.proteggi(voce, db, 'password-lunga');
    final file = File('${cartella.path}/${voce.file}.chiave');
    Future<void> crea(List<int>? chiave) => creaNuovoAnno(
      archivio: archivio,
      voce: voce,
      db: db,
      chiave: chiave,
      nome: 'Anno nuovo',
      partenza: partenza,
      modello: novembre,
    );

    file.writeAsStringSync('rovinato');
    await expectLater(crea(chiave), throwsStateError);
    await expectLater(crea(null), throwsStateError);
    file.deleteSync();
    await expectLater(crea(chiave), throwsStateError);
    expect(await archivio.elenco(), hasLength(1));
  });

  test('nome proposto', () {
    expect(nomeNuovoAnno('Casa', 2027), 'Casa 2027');
    expect(nomeNuovoAnno('Casa 2026', 2027), 'Casa 2027');
    expect(nomeNuovoAnno('2026', 2027), '2027');
  });
}
