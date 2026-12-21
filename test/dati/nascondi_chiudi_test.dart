// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;
  late String a;
  late String b;
  late String categoria;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    final g = await db.creaGruppo('Casa');
    categoria = await db.creaCategoria(g, 'Spesa');
    a = await db.creaConto('Cassa', TipoConto.contanti);
    b = await db.creaConto('Banca', TipoConto.corrente, ordine: 1);
    await db.impostaSaldoIniziale(a, 10000, DateTime(2026, 11, 1));
    await db.aggiungiTransazione(
      contoId: a,
      data: DateTime(2026, 11, 2),
      importo: -2500,
      categoriaId: categoria,
    );
    await db.annulla.dimentica();
  });
  tearDown(() => db.close());

  test(
    'categoria: rinomina, nasconde e ripristina senza toccare gli importi',
    () async {
      final mese = Mese(2026, 11);
      await db.assegna(categoria, mese, 3000);
      await db.rinominaCategoria(categoria, 'Alimentari');
      await db.impostaNascosta(categoria, true);
      expect(await db.categorieOrdinate(), isEmpty);
      final nascoste = await db.categorieNascoste();
      expect(nascoste.single.$2.nome, 'Alimentari');
      final riep = await db.budgetDelMese(mese);
      expect(riep.daAssegnare, 10000 - 3000);
      await db.impostaNascosta(categoria, false);
      expect((await db.categorieOrdinate()).single.$2.nome, 'Alimentari');
      expect((await db.budgetDelMese(mese)).voce(categoria)!.assegnato, 3000);
    },
  );

  test('conto: con saldo serve la destinazione, poi si riapre', () async {
    await expectLater(
      db.chiudiConto(a),
      throwsA(isA<OperazioneNonConsentita>()),
    );
    await db.chiudiConto(a, trasferisciA: b, data: DateTime(2026, 11, 5));
    expect((await db.saldiConti()).map((s) => s.conto.id), [b]);
    expect(((await db.saldiConti()).single).saldo, 7500);
    final chiusi = await db.saldiConti(chiusi: true);
    expect(chiusi.single.saldo, 0);
    expect((await db.registroConto(a)).length, 3);
    await db.riapriConto(a);
    expect((await db.saldiConti()).length, 2);
  });

  test('conto in negativo: il trasferimento lo copre', () async {
    final carta = await db.creaConto('Carta', TipoConto.cartaDiCredito);
    await db.aggiungiTransazione(
      contoId: carta,
      data: DateTime(2026, 11, 3),
      importo: -1000,
      categoriaId: categoria,
    );
    await db.chiudiConto(carta, trasferisciA: b);
    expect((await db.saldiConti(chiusi: true)).single.saldo, 0);
    expect(
      (await db.saldiConti()).firstWhere((s) => s.conto.id == b).saldo,
      -1000,
    );
  });

  test('chiusura e nascondimento si annullano insieme', () async {
    await db.chiudiConto(a, trasferisciA: b);
    expect(await db.annulla.annulla(), isTrue);
    expect((await db.saldiConti()).length, 2);
    expect(
      (await db.saldiConti()).firstWhere((s) => s.conto.id == a).saldo,
      7500,
    );
  });

  test('conti chiusi: dal più recente, senza data in fondo', () async {
    final c = await db.creaConto('Vecchio', TipoConto.corrente, ordine: 2);
    final d = await db.creaConto('Nuovo', TipoConto.corrente, ordine: 3);
    final e = await db.creaConto('Senza data', TipoConto.corrente, ordine: 4);
    await db.chiudiConto(c);
    await db.chiudiConto(d);
    await db.chiudiConto(e);
    expect(
      (await (db.select(
        db.conti,
      )..where((x) => x.id.equals(c))).getSingle()).chiusoIl,
      isNotNull,
    );
    // La data si salva al secondo: la fisso per avere un ordine certo.
    Future<void> data(String id, DateTime? quando) =>
        (db.update(db.conti)..where((x) => x.id.equals(id))).write(
          ContiCompanion(chiusoIl: Value(quando)),
        );
    await data(c, DateTime(2026, 1, 1));
    await data(d, DateTime(2026, 6, 1));
    await data(e, null);
    expect((await db.saldiConti(chiusi: true)).map((s) => s.conto.nome), [
      'Nuovo',
      'Vecchio',
      'Senza data',
    ]);
    await db.riapriConto(d);
    expect(
      (await (db.select(
        db.conti,
      )..where((x) => x.id.equals(d))).getSingle()).chiusoIl,
      isNull,
    );
  });

  test(
    'ricorrenti attive bloccano il nascondere; in pausa o concluse no',
    () async {
      final oggi = DateTime(2026, 11, 10);
      final mensile = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 5000,
        contoId: a,
        beneficiario: 'Palestra',
        categoriaId: categoria,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 15),
      );
      // Conclusa: una volta sola, già passata.
      final passata = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 1000,
        contoId: a,
        categoriaId: categoria,
        frequenza: Frequenza.unaVolta,
        prossima: DateTime(2026, 11, 1),
      );
      await db.generaRicorrenti(oggi: oggi);
      expect((await db.ricorrentiAttive(categoria)).map((r) => r.id), [
        mensile,
      ]);
      await expectLater(
        db.impostaNascosta(categoria, true),
        throwsA(
          isA<CategoriaConRicorrenti>()
              .having((e) => e.attive, 'attive', 1)
              .having(
                (e) => e.messaggio,
                'messaggio',
                'C\'è 1 ricorrente attiva',
              ),
        ),
      );
      expect(passata, isNotEmpty);

      // In pausa: non prepara scadenze e la categoria si nasconde.
      await db.impostaPausa(mensile, true);
      expect(await db.generaRicorrenti(oggi: DateTime(2027, 1, 20)), 0);
      await db.impostaNascosta(categoria, true);
      await db.impostaNascosta(categoria, false);

      // Alla ripresa le volte passate in pausa si saltano.
      await db.impostaPausa(mensile, false, oggi: DateTime(2027, 1, 20));
      expect(await db.generaRicorrenti(oggi: DateTime(2027, 1, 20)), 0);
      expect(await db.generaRicorrenti(oggi: DateTime(2027, 2, 15)), 1);

      // Spostata in un'altra categoria, quella di prima si nasconde.
      final altra = await db.creaCategoria(
        (await db.categorieOrdinate()).first.$1.id,
        'Sport',
      );
      await db.spostaRicorrenza(mensile, altra);
      await db.impostaNascosta(categoria, true);
      expect((await db.ricorrentiAttive(altra)).single.id, mensile);
    },
  );
}
