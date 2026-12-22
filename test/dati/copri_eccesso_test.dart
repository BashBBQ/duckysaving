// SPDX-License-Identifier: GPL-3.0-or-later
// «Copri eccesso»: suggerimento, spostamento e annulla.
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

const mese = Mese(2026, 11);

void main() {
  test('suggerisce dalle categorie con più disponibile', () {
    expect(suggerisciCopertura(1500, {'a': 1000, 'b': 800, 'c': 200}), {
      'a': 1000,
      'b': 500,
    });
  });

  test('suggerisce tutto il possibile se non basta', () {
    expect(suggerisciCopertura(5000, {'a': 1000, 'b': 0, 'c': -5, 'd': 200}), {
      'a': 1000,
      'd': 200,
    });
    expect(suggerisciCopertura(0, {'a': 1000}), isEmpty);
  });

  group('database', () {
    late DatabaseDuckySaving db;
    late String ricca, altra, rossa;

    Future<RiepilogoBudget> riepilogo() async =>
        (await db.budgetDeiMesi(mese, 1, [
          [ricca, altra, rossa],
        ])).single.first;

    setUp(() async {
      db = DatabaseDuckySaving(NativeDatabase.memory());
      final g = await db.creaGruppo('Casa');
      ricca = await db.creaCategoria(g, 'Ricca');
      altra = await db.creaCategoria(g, 'Altra', ordine: 1);
      rossa = await db.creaCategoria(g, 'Rossa', ordine: 2);
      final conto = await db.creaConto('Cassa', TipoConto.contanti);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 1),
        importo: 100000,
      );
      await db.assegna(ricca, mese, 50000);
      await db.assegna(altra, mese, 30000);
      await db.assegna(rossa, mese, 10000);
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 3),
        importo: -15000,
        categoriaId: rossa,
      );
      await db.annulla.dimentica();
    });
    tearDown(() => db.close());

    test('copre uno sforamento e si annulla in un colpo', () async {
      var r = await riepilogo();
      expect(r.voce(rossa)!.disponibile, -5000);
      expect(r.daAssegnare, 10000);
      await db.copriEccesso(mese, {
        ricca: 3000,
        altra: 2000,
      }, destinazione: rossa);
      r = await riepilogo();
      expect(r.voce(rossa)!.disponibile, 0);
      expect(r.voce(ricca)!.assegnato, 47000);
      expect(r.voce(altra)!.assegnato, 28000);
      expect(r.daAssegnare, 10000);
      expect(await db.annulla.annulla(), isTrue);
      r = await riepilogo();
      expect(r.voce(rossa)!.disponibile, -5000);
      expect(r.voce(ricca)!.assegnato, 50000);
      expect(r.voce(altra)!.assegnato, 30000);
    });

    test('copre un assegnato in eccesso: torna in Da assegnare', () async {
      await db.assegna(altra, mese, 130000);
      var r = await riepilogo();
      expect(r.daAssegnare, -90000);
      await db.copriEccesso(mese, {altra: 90000});
      r = await riepilogo();
      expect(r.daAssegnare, 0);
      expect(r.voce(altra)!.assegnato, 40000);
    });

    test(
      'ignora importi non positivi e la categoria di destinazione',
      () async {
        await db.copriEccesso(mese, {
          ricca: 0,
          altra: -5,
          rossa: 100,
        }, destinazione: rossa);
        final r = await riepilogo();
        expect(r.voce(rossa)!.assegnato, 10000);
        expect(r.voce(ricca)!.assegnato, 50000);
        expect(r.voce(altra)!.assegnato, 30000);
      },
    );
  });
}
