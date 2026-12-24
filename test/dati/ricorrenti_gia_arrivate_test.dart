// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

MovimentoBanca _mov(String id, DateTime data, int importo) => MovimentoBanca(
  idEsterno: id,
  data: data,
  importo: importo,
  beneficiario: 'Mario Rossi',
  causale: 'End To End Id: $id',
  contabilizzato: true,
);

/// La banca porta un movimento qualche giorno prima della ricorrente.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final oggi = DateTime(2026, 12, 24);
  final scadenza = DateTime(2026, 12, 25);
  late DatabaseDuckySaving db;
  late String ing, webank;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    ing = await db.creaConto('IngDirect', TipoConto.corrente);
    webank = await db.creaConto('WeBank', TipoConto.corrente);
    for (final c in [ing, webank]) {
      await db.salvaCollegamentoBanca(
        uid: 'h-$c',
        contoId: c,
        banca: c,
        descrizione: c,
        scadenzaConsenso: DateTime(2027, 5, 1),
      );
    }
  });
  tearDown(() => db.close());

  Future<String> giroconto(int importo, {bool automatica = true}) =>
      db.salvaRicorrenza(
        tipo: TipoMovimento.trasferimento,
        importo: importo,
        contoId: ing,
        versoContoId: webank,
        frequenza: Frequenza.mensile,
        prossima: scadenza,
        automatica: automatica,
      );

  Future<void> scarica(List<int> importi, {DateTime? data}) async {
    final giorno = data ?? oggi;
    final a = await db.importaMovimentiBanca(ing, [
      for (final i in importi) _mov('i$i', giorno, -i),
    ]);
    final b = await db.importaMovimentiBanca(webank, [
      for (final i in importi) _mov('w$i', giorno, i),
    ]);
    await db.unisciTrasferimentiBanca([...a.idNuove, ...b.idNuove]);
  }

  Future<List<Transazione>> righe() => db.select(db.transazioni).get();

  Future<DateTime?> prossima(String id) async => (await db.elencoRicorrenze())
      .firstWhere((r) => r.ricorrenza.id == id)
      .prossima;

  test('i giroconti già arrivati si legano alle loro ricorrenti', () async {
    final a = await giroconto(45000);
    final b = await giroconto(33200);
    await scarica([45000, 33200]);

    // Prima di legarli la previsione li toglierebbe di nuovo il giorno dopo.
    expect(await db.legaRicorrentiArrivate(oggi: oggi), 2);
    expect(
      {for (final t in await righe()) (t.importo, t.ricorrenzaId)},
      {(-45000, a), (45000, a), (-33200, b), (33200, b)},
    );
    expect(await prossima(a), DateTime(2027, 1, 25));
    expect(await prossima(b), DateTime(2027, 1, 25));
    expect(
      {for (final s in await db.select(db.storicoBanca).get()) s.esito},
      {EsitoBanca.abbinataRicorrente},
    );

    final p = await db.previsioneSaldo(quantiMesi: 1, oggi: oggi);
    expect(p.mesi.single.uscite, 0);
    expect(
      p.conti.firstWhere((c) => c.conto.id == ing).fineMese.single,
      -78200,
    );

    // Il giorno della scadenza non nasce un doppione.
    expect(await db.generaRicorrenti(oggi: scadenza), 0);
    expect(await righe(), hasLength(4));
  });

  test('l\'apertura dell\'app lega quelli scaricati in passato', () async {
    final r = await giroconto(45000);
    await scarica([45000]);
    expect(await db.generaRicorrenti(oggi: oggi), 1);
    expect(await prossima(r), DateTime(2027, 1, 25));
    expect(await righe(), hasLength(2));
  });

  test('alla scadenza un giroconto già arrivato non si ripete', () async {
    final r = await giroconto(45000);
    await scarica([45000]);
    // L'app è rimasta chiusa fino a dopo la scadenza.
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 28));
    final tutte = await righe();
    expect(tutte, hasLength(2));
    expect(tutte.every((t) => t.ricorrenzaId == r), isTrue);
  });

  test('due ricorrenti uguali e un solo movimento: ne lega una', () async {
    await giroconto(30000);
    await giroconto(30000);
    await scarica([30000]);
    expect(await db.legaRicorrentiArrivate(oggi: oggi), 1);
    await db.generaRicorrenti(oggi: scadenza);
    expect(await righe(), hasLength(4));
  });

  test('una scadenza da confermare già arrivata esce dall\'elenco', () async {
    await giroconto(45000, automatica: false);
    await db.generaRicorrenti(oggi: scadenza);
    expect(await db.quanteDaConfermare(), 1);
    await scarica([45000], data: DateTime(2026, 12, 27));
    await db.legaRicorrentiArrivate(oggi: DateTime(2026, 12, 27));
    expect(await db.quanteDaConfermare(), 0);
    expect(await righe(), hasLength(2));
  });

  test('altro importo, altro conto o più di cinque giorni: niente', () async {
    final r = await giroconto(45000);
    await scarica([45001]);
    await scarica([45000], data: DateTime(2026, 12, 19));
    final altro = await db.creaConto('Hype', TipoConto.corrente);
    await db.aggiungiTrasferimento(
      daContoId: ing,
      aContoId: altro,
      data: oggi,
      importo: 45000,
    );
    expect(await db.legaRicorrentiArrivate(oggi: oggi), 0);
    expect(await prossima(r), scadenza);
  });

  test('vale anche per una spesa fissa pagata in anticipo', () async {
    final gruppo = await db.creaGruppo('Casa');
    final categoria = await db.creaCategoria(gruppo, 'Internet');
    final r = await db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 999,
      contoId: ing,
      beneficiario: 'Wind',
      categoriaId: categoria,
      frequenza: Frequenza.mensile,
      prossima: scadenza,
    );
    await db.importaMovimentiBanca(ing, [_mov('i1', oggi, -999)]);
    expect(await db.legaRicorrentiArrivate(oggi: oggi), 1);
    final t = (await righe()).single;
    expect((t.ricorrenzaId, t.categoriaId), (r, categoria));
    expect(await prossima(r), DateTime(2027, 1, 25));
  });

  test('verso un conto fuori budget prende la categoria', () async {
    final gruppo = await db.creaGruppo('Risparmi');
    final categoria = await db.creaCategoria(gruppo, 'Fondo');
    await (db.update(db.conti)..where((c) => c.id.equals(webank))).write(
      const ContiCompanion(fuoriBudget: Value(true)),
    );
    await db.salvaRicorrenza(
      tipo: TipoMovimento.trasferimento,
      importo: 10000,
      contoId: ing,
      versoContoId: webank,
      categoriaId: categoria,
      frequenza: Frequenza.mensile,
      prossima: scadenza,
    );
    await scarica([10000]);
    await db.legaRicorrentiArrivate(oggi: oggi);
    expect(
      {for (final t in await righe()) (t.importo, t.categoriaId)},
      {(-10000, categoria), (10000, null)},
    );
  });
}
