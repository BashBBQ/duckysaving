// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;
  late String gruppoA, gruppoB, cibo, bar, casa, conto;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    gruppoA = await db.creaGruppo('Vita');
    gruppoB = await db.creaGruppo('Fissi', ordine: 1);
    cibo = await db.creaCategoria(gruppoA, 'Cibo');
    bar = await db.creaCategoria(gruppoA, 'Bar', ordine: 1);
    casa = await db.creaCategoria(gruppoB, 'Casa');
    conto = await db.creaConto('Cassa', TipoConto.contanti);
    await db.impostaSaldoIniziale(conto, 100000, DateTime(2026, 11, 1));
    await db.annulla.dimentica();
  });
  tearDown(() => db.close());

  test('rinomina: nome vuoto rifiutato', () async {
    await db.rinominaGruppo(gruppoA, '  Svago ');
    expect(
      (await db.select(db.gruppiCategorie).get()).map((g) => g.nome),
      contains('Svago'),
    );
    await expectLater(
      db.rinominaGruppo(gruppoA, ' '),
      throwsA(isA<OperazioneNonConsentita>()),
    );
  });

  test('elimina gruppo vuoto e senza movimenti', () async {
    final vuoto = await db.creaGruppo('Vuoto', ordine: 2);
    await db.eliminaGruppo(vuoto);
    expect((await db.select(db.gruppiCategorie).get()).length, 2);
  });

  test('elimina gruppo: sposta tutto e somma le assegnazioni', () async {
    final m = Mese(2026, 11);
    await db.assegna(cibo, m, 3000);
    await db.assegna(bar, m, 500);
    await db.assegna(casa, m, 1000);
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 3),
      importo: -700,
      categoriaId: bar,
    );
    await db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 900,
      contoId: conto,
      beneficiario: 'Colazione',
      categoriaId: bar,
      frequenza: Frequenza.mensile,
      prossima: DateTime(2027, 1, 5),
    );
    await db.salvaRegolaBeneficiario('caffè', cibo);
    // Due assegnazioni, una transazione, una ricorrente e una regola.
    expect(await db.movimentiDelGruppo(gruppoA), 5);
    expect(await db.movimentiDelGruppo('sconosciuto'), 0);
    final spesoBar = (await db.budgetDelMese(m)).voce(bar)!.speso;
    final daAssegnareDopo = (await db.budgetDelMese(m)).daAssegnare;

    await expectLater(
      db.eliminaGruppo(gruppoA),
      throwsA(isA<OperazioneNonConsentita>()),
    );
    await expectLater(
      db.eliminaGruppo(gruppoA, destinazioneId: cibo),
      throwsA(isA<OperazioneNonConsentita>()),
    );

    await db.eliminaGruppo(gruppoA, destinazioneId: casa);
    expect((await db.select(db.gruppiCategorie).get()).single.id, gruppoB);
    expect((await db.select(db.categorie).get()).single.id, casa);
    final riep = await db.budgetDelMese(m);
    expect(riep.voce(casa)!.assegnato, 4500);
    expect(riep.voce(casa)!.speso, spesoBar);
    expect(riep.daAssegnare, daAssegnareDopo);
    expect(
      (await db.select(db.transazioni).get())
          .where((t) => t.categoriaId != null)
          .single
          .categoriaId,
      casa,
    );
    expect((await db.select(db.assegnazioni).get()).length, 1);
  });
}
