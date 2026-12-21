// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Locale;

// Scarico dalle banche con portachiavi e rete finti: credenziali mancanti,
// consenso scaduto, una banca che fallisce mentre un'altra riesce.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/banche/sessione_condivisa.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/banche/aggiorna_banche.dart';

import 'package:duckysaving/ui/banche/schermata_banche.dart';
import 'package:flutter_test/flutter_test.dart';

import '../banche/enable_banking_test.dart' show chiavePkcs1;

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  test('riepilogo: riga vuota dopo il sommario e un blocco per conto', () {
    const esito = EsitoScarico(
      problemi: ['HYPE · …5341\nConsenso scaduto: premi «Rinnova».'],
    );
    expect(
      esito.riepilogo(l),
      'Nuove: 0, confermate dalla banca: 0.\n\n'
      'Conti non aggiornati: 1\n\n'
      'HYPE · …5341\nConsenso scaduto: premi «Rinnova».',
    );
  });

  test('riepilogo: i movimenti non in euro non sono un errore', () {
    const esito = EsitoScarico(
      avvisi: ['HYPE · …5341\n1 movimento non in euro non importato.'],
    );
    expect(esito.problemi, isEmpty);
    expect(esito.riepilogo(l), isNot(contains('Conti non aggiornati')));
    expect(esito.riepilogo(l), contains('Da sapere'));
  });

  late DatabaseDuckySaving db;
  late PortachiaviMemoria portachiavi;
  late List<Uri> chiamate;
  late Map<String, ({int stato, String corpo})> risposte; // per uid
  late Trasporto trasportoPrima;
  late SegretiBanca segretiPrima;

  setUp(() async {
    segretiPrima = segretiBanca;
    trasportoPrima = trasportoBanca;
    portachiavi = PortachiaviMemoria();
    segretiBanca = SegretiBanca(portachiavi);
    chiamate = [];
    risposte = {};
    trasportoBanca = (metodo, uri, intestazioni, corpo) async {
      chiamate.add(uri);
      final uid = uri.pathSegments[1];
      return risposte[uid] ?? (stato: 200, corpo: '{"transactions": []}');
    };
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });

  tearDown(() async {
    segretiBanca = segretiPrima;
    trasportoBanca = trasportoPrima;
    await db.close();
  });

  Future<void> collega(
    String uid,
    String nome, {
    Duration scadenza = const Duration(days: 30),
    bool conSessione = true,
  }) async {
    final conto = await db.creaConto(nome, TipoConto.corrente);
    await db.salvaCollegamentoBanca(
      uid: uid,
      contoId: conto,
      banca: nome,
      descrizione: nome,
      scadenzaConsenso: DateTime.now().add(scadenza),
    );
    await db.impostaDataInizio(uid, DateTime(2026, 1, 1));
    if (conSessione) {
      await segretiBanca.salvaSessione(uid, (
        sessione: 's-$uid',
        uid: 'u-$uid',
      ));
    }
  }

  Future<void> credenziali() async {
    await segretiBanca.salvaIdApp('id-app');
    await segretiBanca.salvaChiavePem(chiavePkcs1);
  }

  String movimento(String id, String importo) => jsonEncode({
    'transactions': [
      {
        'entry_reference': id,
        'booking_date': '2026-11-20',
        'transaction_amount': {'amount': importo, 'currency': 'EUR'},
        'credit_debit_indicator': 'DBIT',
        'creditor': {'name': 'Bar Sport'},
      },
    ],
  });

  test('un errore imprevisto su una banca non ferma le altre', () async {
    await credenziali();
    await collega('h1', 'ING');
    await collega('h2', 'HYPE');
    trasportoBanca = (metodo, uri, intestazioni, corpo) async {
      final uid = uri.pathSegments[1];
      if (uid == 'u-h1') throw TimeoutException('lenta');
      return uri.pathSegments.last == 'transactions'
          ? (stato: 200, corpo: movimento('m1', '2.00'))
          : (stato: 200, corpo: '{}');
    };
    final esito = await AggiornatoreBanche().scarica(
      db,
      await db.elencoCollegamentiBanca(),
      l,
    );
    expect(esito!.nuove, 1);
    expect(esito.problemi.single, startsWith('ING'));
  });

  test('un conto chiuso ancora collegato non interroga la banca', () async {
    await credenziali();
    await collega('h1', 'ING');
    final c = (await db.elencoCollegamentiBanca()).single;
    // Chiuso prima che la chiusura chiedesse di scollegare la banca.
    await (db.update(db.conti)..where((x) => x.id.equals(c.contoId))).write(
      const ContiCompanion(chiuso: Value(true)),
    );

    final esito = await AggiornatoreBanche().scarica(
      db,
      await db.elencoCollegamentiBanca(),
      l,
    );

    expect(chiamate, isEmpty);
    expect(esito!.problemi, isEmpty);
  });

  test('un movimento in dollari non si importa e si segnala', () async {
    await credenziali();
    await collega('h1', 'ING');
    risposte['u-h1'] = (
      stato: 200,
      corpo: movimento('m1', '2.00').replaceAll('EUR', 'USD'),
    );

    final esito = await AggiornatoreBanche().scarica(
      db,
      await db.elencoCollegamentiBanca(),
      l,
    );

    expect(esito!.nuove, 0);
    expect(esito.problemi, isEmpty);
    expect(esito.avvisi.single, contains('non in euro'));
    expect(await segretiBanca.nonInEuro('h1'), 1);
  });

  test('movimenti in sospeso: tenuti da parte, non importati', () async {
    await credenziali();
    await collega('h1', 'HYPE');
    risposte['u-h1'] = (
      stato: 200,
      corpo: jsonEncode({
        'transactions': [
          {
            'status': 'PDNG',
            'transaction_amount': {'amount': '1.99', 'currency': 'EUR'},
            'credit_debit_indicator': 'DBIT',
            'creditor': {'name': 'Bar Sport'},
          },
        ],
      }),
    );
    final c = await db.elencoCollegamentiBanca();
    final esito = await AggiornatoreBanche().scarica(db, c, l);
    expect(esito!.nuove, 0);
    expect(await db.select(db.transazioni).get(), isEmpty);
    expect((await segretiBanca.sospesi('h1')).single.importo, -199);

    // Un saldo o uno scarico fallito non li cancella; uno scarico senza
    // sospesi sì.
    risposte['u-h1'] = (stato: 500, corpo: '{}');
    await AggiornatoreBanche().scarica(db, c, l);
    expect(await segretiBanca.sospesi('h1'), hasLength(1));
    risposte.remove('u-h1');
    await AggiornatoreBanche().scarica(db, c, l);
    expect(await segretiBanca.sospesi('h1'), isEmpty);
  });

  test('senza credenziali nel portachiavi: errore che dice cosa fare, nessuna rete', () async {
    await collega('h1', 'ING');
    final c = await db.elencoCollegamentiBanca();
    await expectLater(
      AggiornatoreBanche().scarica(db, c, l),
      throwsA(
        isA<ErroreBanca>().having(
          (e) => e.messaggio,
          'm',
          contains('Application ID'),
        ),
      ),
    );
    expect(chiamate, isEmpty);
  });

  test('chiave illeggibile nel portachiavi: errore, non un arresto', () async {
    await segretiBanca.salvaIdApp('id-app');
    await segretiBanca.salvaChiavePem('non è una chiave');
    await collega('h1', 'ING');
    final c = await db.elencoCollegamentiBanca();
    await expectLater(
      AggiornatoreBanche().scarica(db, c, l),
      throwsA(isA<ErroreBanca>()),
    );
  });

  test('consenso scaduto o sessione assente: «Rinnova» e nessuna chiamata di rete', () async {
    await credenziali();
    await collega('h1', 'ING', scadenza: const Duration(days: -1));
    await collega('h2', 'N26', conSessione: false);
    final esito = await AggiornatoreBanche().scarica(
      db,
      await db.elencoCollegamentiBanca(),
      l,
    );
    expect(chiamate, isEmpty);
    expect(esito!.nuove, 0);
    expect(esito.problemi, hasLength(2));
    expect(esito.problemi, everyElement(contains('premi «Rinnova»')));
    expect(esito.problemi, everyElement(contains('\n')));
    expect(esito.daRinnovare, ['ING', 'N26']);
    // Già segnate in rosso: a ogni giro l'elenco per la finestra c'è lo stesso.
    final ancora = await AggiornatoreBanche().scarica(
      db,
      await db.elencoCollegamentiBanca(),
      l,
    );
    expect(ancora!.daRinnovare, ['ING', 'N26']);
  });

  test('una banca ha il consenso revocato, l\'altra scarica: il problema è solo suo', () async {
    await credenziali();
    await collega('h1', 'ING');
    await collega('h2', 'N26');
    risposte['u-h1'] = (
      stato: 401,
      corpo: jsonEncode({'error': 'REVOKED_SESSION', 'message': 'x'}),
    );
    risposte['u-h2'] = (stato: 200, corpo: movimento('m1', '12.50'));
    final a = AggiornatoreBanche();
    final esito = await a.scarica(db, await db.elencoCollegamentiBanca(), l);
    expect(esito!.nuove, 1);
    expect(esito.problemi.single, allOf(contains('ING'), contains('Rinnova')));
    expect(esito.daRinnovare, ['ING']);
    expect(a.inCorso, isFalse);
    expect(a.nuovi, 1);
    expect(a.quando, isNotNull);
  });

  test('rete assente: il problema è per conto e il giro finisce', () async {
    await credenziali();
    await collega('h1', 'ING');
    trasportoBanca = (m, u, h, b) async => throw const ErroreBanca(
      'Nessuna connessione: riprova quando c\'è rete.',
    );
    final a = AggiornatoreBanche();
    final esito = await a.scarica(db, await db.elencoCollegamentiBanca(), l);
    expect(esito!.nuove, 0);
    expect(esito.problemi.single, contains('Nessuna connessione'));
    expect(a.inCorso, isFalse);
  });

  test('scaricare due volte lo stesso movimento non lo duplica (importi in centesimi)', () async {
    await credenziali();
    await collega('h1', 'ING');
    risposte['u-h1'] = (stato: 200, corpo: movimento('m1', '19.99'));
    final a = AggiornatoreBanche();
    final primo = await a.scarica(db, await db.elencoCollegamentiBanca(), l);
    final secondo = await a.scarica(db, await db.elencoCollegamentiBanca(), l);
    expect(primo!.nuove, 1);
    expect(secondo!.nuove, 0);
    final importi = await db
        .customSelect('SELECT importo FROM transazioni')
        .map((r) => r.read<int>('importo'))
        .get();
    expect(importi, [-1999]);
  });

  test('un secondo giro mentre il primo è in corso restituisce null', () async {
    await credenziali();
    await collega('h1', 'ING');
    final a = AggiornatoreBanche();
    final collegamenti = await db.elencoCollegamentiBanca();
    final primo = a.scarica(db, collegamenti, l);
    expect(a.inCorso, isTrue);
    expect(await a.scarica(db, collegamenti, l), isNull);
    expect(await primo, isNotNull);
  });

  group('sessione condivisa', () {
    late Directory tmp;
    late SessioneCondivisa altro;
    late SessioneCondivisa io;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('scarico_condiviso');
      final cartella = CartellaLocale(tmp.path);
      altro = SessioneCondivisa(
        cartella: cartella,
        budget: 'b1',
        dispositivo: 'altro',
      );
      io = SessioneCondivisa(
        cartella: cartella,
        budget: 'b1',
        dispositivo: 'io',
      );
      await altro.accendi(segretiBanca, const []);
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('REVOKED_SESSION con sessione più nuova in cartella: adottata e '
        'riprovato una volta', () async {
      await credenziali();
      await collega('h1', 'ING');
      await altro.pubblica(
        'h1',
        (sessione: 's-nuova', uid: 'u-nuova'),
        banca: 'ING',
        scadenza: DateTime.now().add(const Duration(days: 30)),
        creata: DateTime.now().add(const Duration(minutes: 1)),
      );
      risposte['u-h1'] = (
        stato: 401,
        corpo: '{"error": "REVOKED_SESSION", "message": "revocata"}',
      );
      final esito = await AggiornatoreBanche().scarica(
        db,
        await db.elencoCollegamentiBanca(),
        l,
        condivisa: io,
      );
      expect(esito!.problemi, isEmpty);
      expect((await segretiBanca.sessione('h1'))?.uid, 'u-nuova');
      expect(chiamate.where((u) => u.pathSegments[1] == 'u-nuova'), isNotEmpty);
    });

    test('REVOKED_SESSION senza alternativa: si propone «Rinnova»', () async {
      await credenziali();
      await collega('h1', 'ING');
      risposte['u-h1'] = (
        stato: 401,
        corpo: '{"error": "REVOKED_SESSION", "message": "revocata"}',
      );
      final esito = await AggiornatoreBanche().scarica(
        db,
        await db.elencoCollegamentiBanca(),
        l,
        condivisa: io,
      );
      expect(esito!.daRinnovare, ['ING']);
      expect(chiamate.length, 1);
    });

    test(
      'opzione spenta: nessuna adozione, REVOKED_SESSION va a «Rinnova»',
      () async {
        await altro.spegni();
        await credenziali();
        await collega('h1', 'ING');
        risposte['u-h1'] = (
          stato: 401,
          corpo: '{"error": "REVOKED_SESSION", "message": "revocata"}',
        );
        final esito = await AggiornatoreBanche().scarica(
          db,
          await db.elencoCollegamentiBanca(),
          l,
          condivisa: io,
        );
        expect(esito!.daRinnovare, ['ING']);
        expect(tmp.listSync(recursive: true).whereType<File>(), isEmpty);
      },
    );
  });
}
