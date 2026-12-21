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
  beneficiario: 'Webgenesys',
  causale: 'Stipendio dicembre',
  contabilizzato: true,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late DatabaseDuckySaving db;
  late String conto;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('IngDirect', TipoConto.corrente);
  });
  tearDown(() => db.close());

  Future<String> stipendio({
    TipoMovimento tipo = TipoMovimento.entrata,
    DateTime? prossima,
    bool daBanca = true,
  }) => db.salvaRicorrenza(
    tipo: tipo,
    importo: 0,
    contoId: conto,
    beneficiario: 'WGS Stipendio',
    frequenza: Frequenza.mensile,
    prossima: prossima ?? DateTime(2026, 12, 15),
    importoDaBanca: daBanca,
  );

  test(
    'senza il movimento resta da confermare, niente promemoria a zero',
    () async {
      await stipendio();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 15));
      expect(await db.select(db.transazioni).get(), isEmpty);
      expect(await db.quanteDaConfermare(), 1);
    },
  );

  test(
    'il movimento dopo la scadenza prende la scadenza e l\'importo',
    () async {
      final r = await stipendio();
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 15));
      final esito = await db.importaMovimentiBanca(conto, [
        _mov('b1', DateTime(2026, 12, 17), 247700),
      ]);
      expect((esito.nuove, esito.abbinate, esito.daCategorizzare), (0, 1, 0));
      final t = await db.select(db.transazioni).getSingle();
      expect(t.importo, 247700);
      expect(t.ricorrenzaId, r);
      expect(t.idEsterno, 'b1');
      expect(t.riconciliata, isTrue);
      expect(t.beneficiario, 'WGS Stipendio');
      expect(await db.quanteDaConfermare(), 0);
      final storico = await db.select(db.storicoBanca).getSingle();
      expect(storico.esito, EsitoBanca.abbinataRicorrente);
      expect(storico.transazioneId, t.id);
      // Un secondo scarico non crea doppioni.
      await db.importaMovimentiBanca(conto, [
        _mov('b1', DateTime(2026, 12, 17), 247700),
      ]);
      expect(await db.select(db.transazioni).get(), hasLength(1));
    },
  );

  // Cinque giorni prima della scadenza, attraverso il cambio dell'ora
  // legale: in Europa il 28 marzo e il 31 ottobre 2027, negli Stati Uniti il
  // 14 marzo e il 7 novembre.
  for (final (movimento, scadenza) in [
    (DateTime(2027, 3, 24), DateTime(2027, 3, 29)),
    (DateTime(2027, 10, 27), DateTime(2027, 11, 1)),
    (DateTime(2027, 3, 10), DateTime(2027, 3, 15)),
    (DateTime(2027, 11, 3), DateTime(2027, 11, 8)),
  ]) {
    test(
      'movimento del ${movimento.day}/${movimento.month}, scadenza del '
      '${scadenza.day}/${scadenza.month}: cinque giorni, si abbina',
      () async {
        await stipendio(prossima: scadenza);
        final esito = await db.importaMovimentiBanca(conto, [
          _mov('b1', movimento, 247700),
        ]);
        expect(esito.abbinate, 1);
      },
    );
  }

  test('il movimento prima della scadenza la prepara e la usa', () async {
    final r = await stipendio(prossima: DateTime(2026, 12, 18));
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 14));
    final esito = await db.importaMovimentiBanca(conto, [
      _mov('b1', DateTime(2026, 12, 14), 247700),
    ]);
    expect(esito.abbinate, 1);
    final t = await db.select(db.transazioni).getSingle();
    expect((t.importo, t.ricorrenzaId), (247700, r));
    expect(await db.quanteDaConfermare(), 0);
    // La volta è consumata: oggi non ne prepara un'altra.
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 20));
    expect(await db.quanteDaConfermare(), 0);
    expect((await db.select(db.ricorrenze).getSingle()).generate, 1);
  });

  test('oltre 5 giorni, segno diverso o altro conto: resta nuovo', () async {
    await stipendio();
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 15));
    final altro = await db.creaConto('Altro', TipoConto.corrente);
    final e = await db.importaMovimentiBanca(conto, [
      _mov('lontano', DateTime(2026, 12, 21), 247700),
      _mov('uscita', DateTime(2026, 12, 15), -500),
    ]);
    expect((e.nuove, e.abbinate), (2, 0));
    await db.importaMovimentiBanca(altro, [
      _mov('altroconto', DateTime(2026, 12, 15), 100000),
    ]);
    expect(await db.quanteDaConfermare(), 1);
  });

  test('la banca arrivata prima della generazione si lega alla voce', () async {
    final r = await stipendio(prossima: DateTime(2026, 12, 20));
    // Movimento scaricato quando la ricorrente non esiste ancora per l'app.
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 18),
      importo: 247700,
      beneficiario: 'Webgenesys',
    );
    final t0 = await db.select(db.transazioni).getSingle();
    await (db.update(db.transazioni)..where((t) => t.id.equals(t0.id))).write(
      const TransazioniCompanion(idEsterno: Value('b1')),
    );
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 20));
    final t = await db.select(db.transazioni).getSingle();
    expect(t.ricorrenzaId, r);
    expect(t.importo, 247700);
    expect(await db.quanteDaConfermare(), 0);
  });

  test('senza l\'opzione il movimento resta una transazione nuova', () async {
    await stipendio(daBanca: false);
    final e = await db.importaMovimentiBanca(conto, [
      _mov('b1', DateTime(2026, 12, 15), 247700),
    ]);
    expect((e.nuove, e.abbinate), (1, 0));
  });

  test(
    'l\'opzione vale solo con importo variabile e non per trasferimenti',
    () async {
      final fisso = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 1000,
        contoId: conto,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2027, 1, 1),
        importoDaBanca: true,
      );
      final riga = await (db.select(
        db.ricorrenze,
      )..where((r) => r.id.equals(fisso))).getSingle();
      expect(riga.importoDaBanca, isFalse);
    },
  );

  test(
    'uscita variabile: segno negativo e categoria della ricorrente',
    () async {
      final g = await db.creaGruppo('Casa');
      final cat = await db.creaCategoria(g, 'Luce');
      final r = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 0,
        contoId: conto,
        categoriaId: cat,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 10),
        importoDaBanca: true,
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 12, 10));
      final e = await db.importaMovimentiBanca(conto, [
        _mov('b1', DateTime(2026, 12, 12), -8450),
      ]);
      expect((e.abbinate, e.daCategorizzare), (1, 0));
      final t = await db.select(db.transazioni).getSingle();
      expect((t.importo, t.categoriaId, t.ricorrenzaId), (-8450, cat, r));
    },
  );
}
