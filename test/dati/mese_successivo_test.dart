// SPDX-License-Identifier: GPL-3.0-or-later
// Entrate "Da assegnare: mese prossimo": contano nel mese dopo la loro data.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

const ottobre = Mese(2026, 10);
const novembre = Mese(2026, 11);
const dicembre = Mese(2026, 12);

void main() {
  group('logica', () {
    final movimenti = [
      MovimentoBudget(data: DateTime(2026, 10, 1), importo: 50000),
      // Stipendio del 28 ottobre per novembre.
      MovimentoBudget(
        data: DateTime(2026, 10, 28),
        importo: 200000,
        meseSuccessivo: true,
      ),
      MovimentoBudget(
        data: DateTime(2026, 11, 3),
        importo: -4000,
        categoriaId: 'spesa',
      ),
    ];

    test('il mese del movimento', () {
      expect(movimenti[1].mese, novembre);
      expect(movimenti[0].mese, ottobre);
      // Con una categoria o in un trasferimento il segno non conta.
      expect(
        MovimentoBudget(
          data: DateTime(2026, 12, 31),
          importo: 100,
          categoriaId: 'spesa',
          meseSuccessivo: true,
        ).mese,
        dicembre,
      );
      expect(
        MovimentoBudget(
          data: DateTime(2026, 12, 31),
          importo: 100,
          trasferimento: true,
          meseSuccessivo: true,
        ).mese,
        dicembre,
      );
      // Da dicembre si passa a gennaio.
      expect(
        MovimentoBudget(
          data: DateTime(2026, 12, 31),
          importo: 100,
          meseSuccessivo: true,
        ).mese,
        const Mese(2027, 1),
      );
    });

    test('il Budget conta l\'entrata nel mese successivo', () {
      Assegnazione assegna(Mese mese, int importo) =>
          Assegnazione(categoriaId: 'spesa', mese: mese, importo: importo);
      final ott = calcolaBudget(
        mese: ottobre,
        categorie: ['spesa'],
        assegnazioni: [assegna(ottobre, 50000), assegna(novembre, 150000)],
        movimenti: movimenti,
      );
      expect(ott.daAssegnare, 0);
      final nov = calcolaBudget(
        mese: novembre,
        categorie: ['spesa'],
        assegnazioni: [assegna(ottobre, 50000), assegna(novembre, 150000)],
        movimenti: movimenti,
      );
      expect(nov.daAssegnare, 50000);
      expect(nov.voce('spesa')!.disponibile, 196000);
    });

    test('il Report conta l\'entrata nel mese successivo', () {
      Report r(Mese inizio, Mese fine) => calcolaReport(
        inizio: inizio,
        fine: fine,
        categorie: ['spesa'],
        movimenti: movimenti,
      );
      expect(r(ottobre, ottobre).entrate, 50000);
      expect(r(novembre, novembre).entrate, 200000);
      expect(r(novembre, novembre).uscite, 4000);
      expect(r(ottobre, novembre).entrate, 250000);
    });
  });

  group('database', () {
    late DatabaseDuckySaving db;
    late String conto;
    late String spesa;

    setUp(() async {
      db = DatabaseDuckySaving(NativeDatabase.memory());
      conto = await db.creaConto('Conto corrente', TipoConto.corrente);
      final gruppo = await db.creaGruppo('Vita quotidiana');
      spesa = await db.creaCategoria(gruppo, 'Spesa');
    });
    tearDown(() => db.close());

    test('Budget, Report e mese per mese', () async {
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 10, 2),
        importo: 30000,
      );
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 10, 27),
        importo: 200000,
        beneficiario: 'Stipendio',
        meseSuccessivo: true,
      );
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 27),
        importo: 210000,
        beneficiario: 'Stipendio',
        meseSuccessivo: true,
      );
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 5),
        importo: -5000,
        categoriaId: spesa,
      );
      await db.assegna(spesa, novembre, 60000);

      expect((await db.budgetDelMese(ottobre)).daAssegnare, 30000);
      expect((await db.budgetDelMese(novembre)).daAssegnare, 170000);
      expect((await db.budgetDelMese(dicembre)).daAssegnare, 380000);

      final nov = await db.reportPeriodo(novembre, novembre);
      expect(nov.report.entrate, 200000);
      expect(nov.report.uscite, 5000);
      // Un mese senza la sua data ma con l'entrata che vi cade.
      final dic = await db.reportPeriodo(dicembre, dicembre);
      expect(dic.report.entrate, 210000);

      final andamento = await db.andamentoMesi(ottobre, dicembre);
      expect(andamento.tabella.entrate.valori, [30000, 200000, 210000]);
      // Il patrimonio segue le date vere.
      expect(
        [for (final p in andamento.patrimonio) p.netto],
        [230000, 435000, 435000],
      );
    });

    test('vale solo senza categoria', () async {
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 10, 27),
        importo: 1000,
        categoriaId: spesa,
        meseSuccessivo: true,
      );
      final t = await db.select(db.transazioni).getSingle();
      expect(t.meseSuccessivo, isFalse);
    });

    test('la modifica cambia il mese, e un\'uscita non lo tiene', () async {
      final id = await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 10, 27),
        importo: 200000,
      );
      await db.modificaTransazione(
        id,
        tipo: TipoMovimento.entrata,
        importo: 200000,
        contoId: conto,
        data: DateTime(2026, 10, 27),
        meseSuccessivo: true,
      );
      final entrata = await db.select(db.transazioni).getSingle();
      expect(entrata.meseSuccessivo, isTrue);
      expect((await db.budgetDelMese(ottobre)).daAssegnare, 0);

      await db.modificaTransazione(
        entrata.id,
        tipo: TipoMovimento.uscita,
        importo: 1000,
        contoId: conto,
        data: DateTime(2026, 10, 27),
        meseSuccessivo: true,
      );
      expect(
        (await db.select(db.transazioni).getSingle()).meseSuccessivo,
        isFalse,
      );
    });

    test('verso un conto fuori budget vale sulla metà nel budget', () async {
      final fondo = await db.creaConto(
        'Fondo',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      await db.aggiungiTrasferimento(
        daContoId: fondo,
        aContoId: conto,
        data: DateTime(2026, 10, 30),
        importo: 50000,
        meseSuccessivo: true,
      );
      final righe = {
        for (final t in await db.select(db.transazioni).get())
          t.contoId: t.meseSuccessivo,
      };
      expect(righe, {fondo: false, conto: true});
      expect((await db.budgetDelMese(ottobre)).daAssegnare, 0);
      expect((await db.budgetDelMese(novembre)).daAssegnare, 50000);
    });

    test('le ricorrenti inseriscono entrate per il mese prossimo', () async {
      await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 200000,
        contoId: conto,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 10, 27),
        meseSuccessivo: true,
      );
      expect(await db.generaRicorrenti(oggi: DateTime(2026, 11, 30)), 2);
      final inserite = await db.select(db.transazioni).get();
      expect(inserite.every((t) => t.meseSuccessivo), isTrue);
      expect((await db.budgetDelMese(novembre)).daAssegnare, 200000);
      expect(
        (await db.elencoRicorrenze()).single.ricorrenza.meseSuccessivo,
        isTrue,
      );

      // Anche "Ripeti" dalla nuova transazione.
      final id = await db.ripetiTransazione(
        tipo: TipoMovimento.entrata,
        importo: 5000,
        contoId: conto,
        data: DateTime(2026, 11, 30),
        frequenza: Frequenza.mensile,
        meseSuccessivo: true,
      );
      final prima = await (db.select(
        db.transazioni,
      )..where((t) => t.ricorrenzaId.equals(id))).getSingle();
      expect(prima.meseSuccessivo, isTrue);
    });

    test('una ricorrente in uscita non lo tiene', () async {
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 1000,
        contoId: conto,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 10, 27),
        meseSuccessivo: true,
      );
      expect(
        (await db.elencoRicorrenze()).single.ricorrenza.meseSuccessivo,
        isFalse,
      );
    });
  });

  test('dalla versione 7 le transazioni restano nel loro mese', () async {
    final cartella = await Directory.systemTemp.createTemp('duckysaving');
    addTearDown(() => cartella.delete(recursive: true));
    final file = File('${cartella.path}/db.sqlite');

    final vecchio = DatabaseDuckySaving(NativeDatabase(file));
    final conto = await vecchio.creaConto('Conto', TipoConto.corrente);
    await vecchio.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 10, 27),
      importo: 1000,
    );
    await vecchio.salvaRicorrenza(
      tipo: TipoMovimento.entrata,
      importo: 1000,
      contoId: conto,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 12, 1),
    );
    // I trigger dell'annulla citano la colonna: si tolgono, come in un file
    // vecchio.
    for (final t in ['transazioni', 'ricorrenze']) {
      for (final tipo in ['ins', 'del', 'upd']) {
        await vecchio.customStatement(
          'DROP TRIGGER IF EXISTS annulla_${t}_$tipo',
        );
      }
    }
    await vecchio.customStatement(
      'ALTER TABLE transazioni DROP COLUMN mese_successivo',
    );
    await vecchio.customStatement(
      'ALTER TABLE ricorrenze DROP COLUMN mese_successivo',
    );
    await vecchio.customStatement('PRAGMA user_version = 7');
    await vecchio.close();

    final nuovo = DatabaseDuckySaving(NativeDatabase(file));
    addTearDown(nuovo.close);
    expect(
      (await nuovo.select(nuovo.transazioni).getSingle()).meseSuccessivo,
      isFalse,
    );
    expect(
      (await nuovo.elencoRicorrenze()).single.ricorrenza.meseSuccessivo,
      isFalse,
    );
    expect((await nuovo.budgetDelMese(ottobre)).daAssegnare, 1000);
  });
}
