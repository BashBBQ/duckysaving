// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/core/saldo_banca.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cifrario finto che conta le righe decifrate.
class _Conta implements Cifrario {
  var decifrate = 0;
  var rifiutaRotta = false;

  @override
  Future<String> cifra(String testo, String contesto) async => testo;

  @override
  Future<String?> decifra(String riga, String contesto) async {
    decifrate++;
    return rifiutaRotta && riga == 'rotta' ? null : riga;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late DatabaseDuckySaving db;
  late String conto;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('Banca', TipoConto.corrente);
  });
  tearDown(() => db.close());

  Future<List<String?>> nomi(DatabaseDuckySaving d) async => [
    for (final t in await d.select(d.transazioni).get()) t.beneficiario,
  ];

  Future<String> spesa(DatabaseDuckySaving d, String nome) =>
      d.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 12, 1),
        importo: -100,
        beneficiario: nome,
      );

  test('il saldo della banca non entra in «Annulla»', () async {
    await db.salvaCollegamentoBanca(
      uid: 'c1',
      contoId: conto,
      banca: 'ING',
      descrizione: 'IT00',
      scadenzaConsenso: DateTime(2027, 6, 1),
    );
    await db.annulla.dimentica();
    await spesa(db, 'PC');
    // Oltre l'intervallo che unisce le righe in una sola operazione.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await db.salvaSaldiBanca('c1', SaldiBanca(letti: DateTime(2026, 12, 28)));

    await db.annulla.annulla();

    expect(await nomi(db), isEmpty);
  });

  test(
    'annulla dopo la sincronizzazione non tocca le righe ricevute',
    () async {
      final tmp = await Directory.systemTemp.createTemp('audit');
      addTearDown(() => tmp.delete(recursive: true));
      final cartella = CartellaLocale(tmp.path);
      final b = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(b.close);
      final ra = RegistroSinc(db), rb = RegistroSinc(b);
      final info = await ra.attiva(tmp.path);
      await ra.invia(cartella, nomeBudget: 'x');
      await rb.attiva(tmp.path, budgetId: info.budgetId);
      await rb.ricevi(cartella);
      await db.annulla.dimentica();
      final id = await spesa(db, 'PC');
      await ra.invia(cartella);
      await rb.ricevi(cartella);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await b.eliminaTransazione(id);
      await spesa(b, 'telefono');
      await rb.invia(cartella);
      await ra.ricevi(cartella);

      await db.annulla.annulla();

      expect(await nomi(db), ['telefono']);
    },
  );

  test('dopo una ricorrente automatica annulla non va in errore', () async {
    await db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 500,
      contoId: conto,
      frequenza: Frequenza.unaVolta,
      prossima: DateTime(2026, 12, 11),
      beneficiario: 'ricorrente',
    );
    final id = await spesa(db, 'mia');
    await db.eliminaTransazione(id);

    await db.generaRicorrentiFuoriAnnulla(oggi: DateTime(2026, 12, 11));

    expect(await db.annulla.annulla(), isFalse);
    expect(await nomi(db), ['ricorrente']);
  });

  MovimentoBanca movimento() => MovimentoBanca(
    idEsterno: 'm1',
    data: DateTime(2026, 12, 1),
    importo: -100,
    beneficiario: 'Bar',
    causale: null,
    contabilizzato: true,
  );

  Future<void> collega() => db.salvaCollegamentoBanca(
    uid: 'u',
    contoId: conto,
    banca: 'ING',
    descrizione: 'c',
    scadenzaConsenso: DateTime(2027, 6, 1),
  );

  test('un conto collegato a una banca non si chiude', () async {
    await collega();

    await expectLater(
      db.chiudiConto(conto),
      throwsA(isA<OperazioneNonConsentita>()),
    );
  });

  test('un conto già chiuso non riceve movimenti', () async {
    await db.chiudiConto(conto);
    await collega();

    final esito = await db.importaMovimentiBanca(conto, [
      movimento(),
    ], uid: 'u');

    expect(esito.nuove, 0);
    expect(await nomi(db), isEmpty);
  });

  test('un movimento spostato o eliminato non ritorna', () async {
    final esito = await db.importaMovimentiBanca(conto, [movimento()]);
    await db.eliminaTransazione(esito.idNuove.single);

    final dopo = await db.importaMovimentiBanca(conto, [movimento()]);

    expect(dopo.nuove, 0);
    expect(await nomi(db), isEmpty);
  });

  test('i movimenti non in euro non si importano', () {
    Map<String, Object?> riga(String valuta) => {
      'entry_reference': valuta,
      'booking_date': '2026-12-01',
      'credit_debit_indicator': 'DBIT',
      'transaction_amount': {'amount': '10.00', 'currency': valuta},
    };
    final righe = [riga('EUR'), riga('USD')];

    expect([for (final m in movimentiDaJson(righe)) m.idEsterno], ['EUR']);
    expect(nonInEuro(righe), 1);
  });

  test('una lettura incompleta non resta in memoria', () async {
    final tmp = await Directory.systemTemp.createTemp('audit');
    addTearDown(() => tmp.delete(recursive: true));
    final interna = CartellaLocale(tmp.path);
    await interna.scrivi('b', 'x.jsonl', 'uno\nrotta\ndue\n');
    final cifrario = _Conta()..rifiutaRotta = true;
    final (p, chiave) = await ProtezioneBudget.nuova(
      'password1',
      memoria: 8192,
      iterazioni: 1,
    );
    final cartella = CartellaCifrata(
      interna,
      cifrario: cifrario,
      chiave: chiave,
      protezione: p,
    );
    expect(await cartella.leggi('b', 'x.jsonl'), 'uno\ndue\n');

    cifrario.rifiutaRotta = false;

    expect(await cartella.leggi('b', 'x.jsonl'), 'uno\nrotta\ndue\n');
  });

  test('un file cifrato invariato non si decifra di nuovo', () async {
    final tmp = await Directory.systemTemp.createTemp('audit');
    addTearDown(() => tmp.delete(recursive: true));
    final interna = CartellaLocale(tmp.path);
    await interna.scrivi('b', 'x.jsonl', 'uno\ndue\n');
    final cifrario = _Conta();
    final (p, chiave) = await ProtezioneBudget.nuova(
      'password1',
      memoria: 8192,
      iterazioni: 1,
    );
    final cartella = CartellaCifrata(
      interna,
      cifrario: cifrario,
      chiave: chiave,
      protezione: p,
    );

    await cartella.leggi('b', 'x.jsonl');
    expect(await cartella.leggi('b', 'x.jsonl'), 'uno\ndue\n');
    expect(cifrario.decifrate, 2);

    await interna.aggiungi('b', 'x.jsonl', 'tre\n');
    expect(
      const LineSplitter().convert((await cartella.leggi('b', 'x.jsonl'))!),
      ['uno', 'due', 'tre'],
    );
  });
}
