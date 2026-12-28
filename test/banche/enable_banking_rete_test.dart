// SPDX-License-Identifier: GPL-3.0-or-later
// Enable Banking senza rete: errori di rete, di chiave e di consenso.
import 'dart:convert';

import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:flutter_test/flutter_test.dart';

import 'enable_banking_test.dart' show chiavePkcs1;

typedef _Risp = ({int stato, String corpo});

_Risp _err(int stato, String codice, [String messaggio = 'm']) =>
    (stato: stato, corpo: jsonEncode({'error': codice, 'message': messaggio}));

void main() {
  late List<Object> copione; // _Risp oppure eccezione
  late List<Uri> chiamate;
  late EnableBanking client;
  var ora = DateTime.utc(2026, 12, 2, 10);

  setUp(() {
    copione = [];
    chiamate = [];
    client = EnableBanking(
      idApp: 'id-app',
      chiave: leggiChiavePem(chiavePkcs1),
      orologio: () => ora,
      trasporto: (metodo, uri, intestazioni, corpo) async {
        chiamate.add(uri);
        final r = copione.removeAt(0);
        if (r is _Risp) return r;
        throw r;
      },
    );
  });

  Matcher errore(String parte, {String? codice, bool? scaduto}) => throwsA(
    isA<ErroreBanca>()
        .having((e) => e.messaggio, 'messaggio', contains(parte))
        .having((e) => e.codice, 'codice', codice ?? anything)
        .having((e) => e.consensoScaduto, 'scaduto', scaduto ?? anything),
  );

  group('consenso e sessione', () {
    test(
      'sessione scaduta, revocata o inesistente: tutte chiedono di rinnovare',
      () async {
        for (final codice in [
          'EXPIRED_SESSION',
          'REVOKED_SESSION',
          'SESSION_DOES_NOT_EXIST',
        ]) {
          copione.add(_err(401, codice));
          await expectLater(
            client.movimenti('u', DateTime(2026, 9, 1)),
            errore('Rinnova', codice: codice, scaduto: true),
          );
        }
      },
    );

    test('chiave o id dell\'app sbagliati (401 senza codice noto)', () async {
      copione.add(_err(401, 'INVALID_TOKEN', 'bad signature'));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('non accetta la chiave', scaduto: false),
      );
    });

    test('banca che limita gli accessi', () async {
      copione.add(_err(429, 'ASPSP_RATE_LIMIT_EXCEEDED'));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('riprova più tardi'),
      );
    });

    test('errore con corpo vuoto o non JSON: messaggio con lo stato', () async {
      copione.add((stato: 502, corpo: ''));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('errore 502'),
      );
      copione.add((stato: 500, corpo: '<html>'));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('errore 500'),
      );
    });

    test('dopo 100 pagine con altre in arrivo lo scarico non riesce', () async {
      for (var i = 0; i < 100; i++) {
        copione.add((
          stato: 200,
          corpo: '{"transactions": [], "continuation_key": "k$i"}',
        ));
      }
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('100 pagine'),
      );
      expect(chiamate, hasLength(100));
    });

    test('100 pagine esatte, l\'ultima senza continuazione: riesce', () async {
      for (var i = 0; i < 100; i++) {
        copione.add((
          stato: 200,
          corpo: i < 99
              ? '{"transactions": [{}], "continuation_key": "k$i"}'
              : '{"transactions": [{}]}',
        ));
      }
      expect(await client.movimenti('u', DateTime(2026, 9, 1)), hasLength(100));
    });

    test('risposta 200 che non è un oggetto JSON', () async {
      copione.add((stato: 200, corpo: '[1]'));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('non leggibile'),
      );
      copione.add((stato: 200, corpo: 'non json'));
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('non leggibile'),
      );
    });

    test(
      'codice già usato o scaduto: spiega di rifare il collegamento',
      () async {
        copione.add(_err(422, 'EXPIRED_AUTHORIZATION_CODE'));
        await expectLater(client.creaSessione('c'), errore('una volta'));
      },
    );
  });

  group('rete', () {
    test('senza rete l\'errore del trasporto arriva a chi chiama', () async {
      copione.add(
        const ErroreBanca('Nessuna connessione: riprova quando c\'è rete.'),
      );
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('Nessuna connessione'),
      );
    });

    test('rete che cade alla seconda pagina: l\'errore ferma tutto, nessun dato parziale', () async {
      copione
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'transactions': [
              {'entry_reference': 'a'},
            ],
            'continuation_key': 'K',
          }),
        ))
        ..add(
          const ErroreBanca('Nessuna connessione: riprova quando c\'è rete.'),
        );
      await expectLater(
        client.movimenti('u', DateTime(2026, 9, 1)),
        errore('Nessuna connessione'),
      );
      expect(chiamate, hasLength(2));
      expect(chiamate.last.queryParameters['continuation_key'], 'K');
    });

    test(
      'ogni richiesta porta un JWT nuovo, firmato con l\'ora dell\'orologio',
      () async {
        final viste = <String>[];
        final c = EnableBanking(
          idApp: 'id-app',
          chiave: leggiChiavePem(chiavePkcs1),
          orologio: () => ora,
          trasporto: (m, u, h, b) async {
            viste.add(h['Authorization']!);
            return (stato: 200, corpo: '{}');
          },
        );
        await c.movimenti('u', DateTime(2026, 9, 1));
        ora = ora.add(const Duration(minutes: 10));
        await c.movimenti('u', DateTime(2026, 9, 1));
        expect(viste.toSet(), hasLength(2));
        final payload = jsonDecode(
          utf8.decode(
            base64Url.decode(base64Url.normalize(viste.last.split('.')[1])),
          ),
        ) as Map<String, Object?>;
        expect(payload['iat'], ora.millisecondsSinceEpoch ~/ 1000);
      },
    );
  });

  group('creazione della sessione', () {
    test('senza session_id: errore', () async {
      copione.add((stato: 200, corpo: '{}'));
      await expectLater(client.creaSessione('c'), errore('Manca la sessione'));
    });

    test('scadenza del consenso dalla banca; senza, novanta giorni', () async {
      copione.add((
        stato: 200,
        corpo: jsonEncode({
          'session_id': 's',
          'access': {'valid_until': '2027-03-01T00:00:00Z'},
          'accounts': [
            {'uid': 'u1', 'identification_hash': 'h1', 'name': 'Arancio'},
          ],
        }),
      ));
      final s = await client.creaSessione('c');
      expect(s.scadenza.toUtc(), DateTime.utc(2027, 3, 1));
      expect(s.conti.single.uid, 'u1');
      copione.add((
        stato: 200,
        corpo: jsonEncode({
          'session_id': 's',
          'accounts': [
            {'uid': 'u1'},
          ],
        }),
      ));
      final senza = await client.creaSessione('c');
      expect(senza.scadenza.toUtc(), ora.add(const Duration(days: 90)));
      expect(senza.conti.single.hash, 'u1');
    });

    test(
      'descrizione del conto: nome e ultime quattro cifre dell\'IBAN',
      () async {
        copione.add((
          stato: 200,
          corpo: jsonEncode({
            'session_id': 's',
            'accounts': [
              {
                'uid': 'a',
                'name': 'Arancio',
                'account_id': {'iban': 'IT00X0000000000000123456'},
              },
              {'uid': 'b'},
            ],
          }),
        ));
        final s = await client.creaSessione('c');
        expect(s.conti.map((c) => c.descrizione), ['Arancio …3456', 'Conto']);
      },
    );

    test('in inglese: la lingua del consenso e il conto senza nome', () async {
      addTearDown(() => Lingua.imposta('it'));
      Lingua.imposta('en');
      final corpi = <String?>[];
      final c = EnableBanking(
        idApp: 'id-app',
        chiave: leggiChiavePem(chiavePkcs1),
        orologio: () => ora,
        trasporto: (metodo, uri, intestazioni, corpo) async {
          corpi.add(corpo);
          return uri.path.endsWith('/auth')
              ? (stato: 200, corpo: jsonEncode({'url': 'https://banca.test/'}))
              : (
                  stato: 200,
                  corpo: jsonEncode({
                    'session_id': 's',
                    'accounts': [
                      {'uid': 'b'},
                    ],
                  }),
                );
        },
      );
      await c.avviaAutorizzazione(
        banca: 'Arancio',
        stato: 'x',
        scadenza: DateTime.utc(2027, 3),
      );
      expect((jsonDecode(corpi.single!) as Map)['language'], 'en');
      expect((await c.creaSessione('c')).conti.single.descrizione, 'Account');
    });

    test('la rilettura della sessione fallisce: l\'errore dice che conti non ci sono', () async {
      copione
        ..add((
          stato: 200,
          corpo: jsonEncode({'session_id': 's', 'accounts': []}),
        ))
        ..add(_err(500, 'ALTRO'));
      await expectLater(
        client.creaSessione('c'),
        errore('non ha restituito conti', codice: 'NESSUN_CONTO'),
      );
    });

    test(
      'chiudiSessione e il consenso già scaduto: l\'errore si vede',
      () async {
        copione.add((stato: 204, corpo: ''));
        await client.chiudiSessione('s 1');
        expect(chiamate.single.path, endsWith('/sessions/s%201'));
        copione.add(_err(401, 'SESSION_DOES_NOT_EXIST'));
        await expectLater(
          client.chiudiSessione('s'),
          errore('Rinnova', scaduto: true),
        );
      },
    );
  });
}
