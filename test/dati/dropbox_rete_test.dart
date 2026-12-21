// SPDX-License-Identifier: GPL-3.0-or-later
// Dropbox senza rete: accesso e rinnovo del token, errori di rete e di
// consenso, scarico e caricamento, collegamento salvato sul disco.
import 'dart:convert';
import 'dart:io';

import 'package:duckysaving/dati/dropbox.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Chiamata = ({String metodo, Uri url, Map<String, String> testata});

/// Risposte decise dal test, una dopo l'altra; ricorda le richieste.
class _Copione {
  _Copione(this.risposte);
  final List<Object> risposte; // RispostaHttp o eccezione da lanciare
  final chiamate = <_Chiamata>[];

  Future<RispostaHttp> invia(
    String metodo,
    Uri url,
    Map<String, String> testata,
    List<int> corpo,
  ) async {
    chiamate.add((metodo: metodo, url: url, testata: testata));
    final r = risposte.removeAt(0);
    if (r is RispostaHttp) return r;
    throw r;
  }

  int get rinnovi =>
      chiamate.where((c) => c.url.path == '/oauth2/token').length;
}

RispostaHttp _json(int stato, Object corpo, [Map<String, String>? testata]) =>
    RispostaHttp(stato, utf8.encode(jsonEncode(corpo)), testata ?? const {});

RispostaHttp _token([String t = 'a1', int? scade = 14400]) =>
    _json(200, {'access_token': t, 'expires_in': ?scade});

final _nonTrovato = RispostaHttp(
  409,
  utf8.encode('{"error_summary": "path/not_found/.."}'),
);

ConnessioneDropbox _conn(_Copione c, {DateTime Function()? adesso}) =>
    ConnessioneDropbox(
      chiaveApp: 'k',
      tokenRinnovo: 'r1',
      invia: c.invia,
      adesso: adesso,
    );

void main() {
  group('token di accesso', () {
    test('si chiede una volta e si riusa finché non scade', () async {
      var ora = DateTime(2026, 12, 2, 10);
      final c = _Copione([
        _token(),
        _json(200, {}),
        _json(200, {}),
        _token('a2'),
        _json(200, {}),
      ]);
      final d = _conn(c, adesso: () => ora);
      await d.metadati('/x');
      await d.metadati('/x');
      expect(c.rinnovi, 1);
      expect(c.chiamate[1].testata['authorization'], 'Bearer a1');
      // Dopo la scadenza (meno il minuto di margine) se ne chiede uno nuovo.
      ora = ora.add(const Duration(seconds: 14400 - 59));
      await d.metadati('/x');
      expect(c.rinnovi, 2);
      expect(c.chiamate.last.testata['authorization'], 'Bearer a2');
    });

    test(
      'il rinnovo manda il token di rinnovo e la chiave, mai altro',
      () async {
        final c = _Copione([_token(), _json(200, {})]);
        await _conn(c).metadati('/x');
        final r = c.chiamate.first;
        expect(r.metodo, 'POST');
        expect(r.url.toString(), 'https://api.dropboxapi.com/oauth2/token');
        expect(r.testata.keys, ['content-type']);
      },
    );

    test(
      'consenso revocato o scaduto (400/401): si chiede di ricollegare',
      () async {
        for (final stato in [400, 401]) {
          final c = _Copione([RispostaHttp(stato, const [])]);
          await expectLater(
            _conn(c).metadati('/x'),
            throwsA(
              isA<ErroreDropbox>().having(
                (e) => e.messaggio,
                'messaggio',
                contains('collega di nuovo Dropbox'),
              ),
            ),
          );
          // Nessun'altra richiesta dopo il rifiuto.
          expect(c.chiamate, hasLength(1));
        }
      },
    );

    test('risposta senza token o non JSON: errore chiaro', () async {
      await expectLater(
        _conn(
          _Copione([
            _json(200, {'altro': 1}),
          ]),
        ).metadati('/x'),
        throwsA(isA<ErroreDropbox>()),
      );
      await expectLater(
        _conn(_Copione([RispostaHttp(200, utf8.encode('<html>'))]))
            .metadati('/x'),
        throwsA(isA<ErroreDropbox>()),
      );
    });

    test(
      'senza expires_in vale quattro ore, con un minuto di margine',
      () async {
        var ora = DateTime(2026, 12, 2, 10);
        final c = _Copione([
          _token('a1', null),
          _json(200, {}),
          _json(200, {}),
        ]);
        final d = _conn(c, adesso: () => ora);
        await d.metadati('/x');
        ora = ora.add(const Duration(hours: 3, minutes: 58));
        await d.metadati('/x');
        expect(c.rinnovi, 1);
      },
    );

    test(
      'un 401 su una chiamata rinnova il token e riprova una volta',
      () async {
        final c = _Copione([
          _token('a1'),
          const RispostaHttp(401, []),
          _token('a2'),
          _json(200, {'rev': 'r'}),
        ]);
        expect((await _conn(c).metadati('/x'))!['rev'], 'r');
        expect(c.chiamate.last.testata['authorization'], 'Bearer a2');
      },
    );

    test('se anche dopo il rinnovo è 401: errore, senza ciclo', () async {
      final c = _Copione([
        _token('a1'),
        const RispostaHttp(401, []),
        _token('a2'),
        const RispostaHttp(401, []),
      ]);
      await expectLater(_conn(c).metadati('/x'), throwsA(isA<ErroreDropbox>()));
      expect(c.chiamate, hasLength(4));
    });
  });

  group('errori della rete e di Dropbox', () {
    test('rete assente: l\'errore arriva così com\'è', () async {
      final c = _Copione([
        _token(),
        ErroreDropbox('Dropbox non è raggiungibile: controlla la rete.'),
      ]);
      await expectLater(
        _conn(c).metadati('/x'),
        throwsA(
          isA<ErroreDropbox>().having(
            (e) => e.toString(),
            'testo',
            contains('rete'),
          ),
        ),
      );
    });

    test('troppe richieste (429): attende e riprova', () async {
      final c = _Copione([
        _token(),
        RispostaHttp(429, const [], const {'retry-after': '0'}),
        _token('a2'), // il secondo tentativo chiede comunque un token nuovo
        _json(200, {'rev': 'ok'}),
      ]);
      expect((await _conn(c).metadati('/x'))!['rev'], 'ok');
    });

    test('troppe richieste di continuo: dopo i tentativi si arrende', () async {
      final c = _Copione([
        _token(),
        RispostaHttp(429, const [], const {'retry-after': '0'}),
        _token('a2'),
        for (var i = 0; i < 4; i++)
          RispostaHttp(429, const [], const {'retry-after': '0'}),
      ]);
      await expectLater(
        _conn(c).metadati('/x'),
        throwsA(
          isA<ErroreDropbox>().having((e) => e.messaggio, 'm', contains('429')),
        ),
      );
      expect(c.risposte, isEmpty);
    });

    test('errore del server (500): si riprova, poi si segnala', () async {
      final c = _Copione([
        _token(),
        const RispostaHttp(500, []),
        _token('a2'),
        _json(200, {'rev': 'ok'}),
      ]);
      expect((await _conn(c).metadati('/x'))!['rev'], 'ok');
      final d = _Copione([
        _token(),
        const RispostaHttp(503, []),
        _token('a2'),
        const RispostaHttp(503, []),
        const RispostaHttp(503, []),
      ]);
      await expectLater(
        _conn(d).metadati('/x'),
        throwsA(
          isA<ErroreDropbox>().having((e) => e.messaggio, 'm', contains('503')),
        ),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('spazio finito e permessi mancanti hanno un testo proprio', () async {
      final spazio = _Copione([
        _token(),
        RispostaHttp(
          409,
          utf8.encode('{"error_summary":"path/insufficient_space/"}'),
        ),
      ]);
      await expectLater(
        _conn(spazio).carica('/f', 'x'),
        throwsA(
          isA<ErroreDropbox>().having(
            (e) => e.messaggio,
            'm',
            contains('spazio'),
          ),
        ),
      );
      final permessi = _Copione([
        _token(),
        RispostaHttp(400, utf8.encode('{"error": {".tag": "missing_scope"}}')),
      ]);
      await expectLater(
        _conn(permessi).elenca('/f'),
        throwsA(
          isA<ErroreDropbox>().having(
            (e) => e.messaggio,
            'm',
            contains('permessi'),
          ),
        ),
      );
    });

    test('file mancante: null o lista vuota, non un errore', () async {
      final c = _Copione([
        _token(),
        _nonTrovato,
        _nonTrovato,
        _nonTrovato,
        _nonTrovato,
      ]);
      final d = _conn(c);
      expect(await d.metadati('/f'), isNull);
      expect(await d.scarica('/f'), isNull);
      expect(await d.elenca('/f'), isEmpty);
      await d.eliminaFile('/f');
    });

    test('risposta non leggibile durante l\'elenco: errore', () async {
      final c = _Copione([
        _token(),
        RispostaHttp(200, utf8.encode('non json')),
      ]);
      await expectLater(_conn(c).elenca('/f'), throwsA(isA<ErroreDropbox>()));
    });
  });

  group('scarico e caricamento', () {
    test('elenco su più pagine, con il cursore', () async {
      final c = _Copione([
        _token(),
        _json(200, {
          'entries': [
            {'name': 'a'},
          ],
          'has_more': true,
          'cursor': 'C1',
        }),
        _json(200, {
          'entries': [
            {'name': 'b'},
          ],
          'has_more': false,
        }),
      ]);
      final voci = await _conn(c).elenca('/f');
      expect([for (final v in voci) v['name']], ['a', 'b']);
      expect(c.chiamate.last.url.path, '/2/files/list_folder/continue');
    });

    test(
      'scarica restituisce testo e revisione; senza intestazione rev è null',
      () async {
        final c = _Copione([
          _token(),
          RispostaHttp(200, utf8.encode('àè'), {
            'dropbox-api-result': '{"rev":"R9"}',
          }),
          RispostaHttp(200, utf8.encode('x'), const {
            'dropbox-api-result': 'rotto',
          }),
        ]);
        final d = _conn(c);
        final f = await d.scarica('/f');
        expect((f!.testo, f.rev), ('àè', 'R9'));
        expect((await d.scarica('/f'))!.rev, isNull);
      },
    );

    test('carica: percorso e modo sono nell\'intestazione, in ASCII', () async {
      final c = _Copione([
        _token(),
        _json(200, {'rev': 'R1'}),
      ]);
      final rev = await _conn(c).carica('/Cartella è/f.json', 'dati');
      expect(rev, 'R1');
      final arg = c.chiamate.last.testata['dropbox-api-arg']!;
      expect(arg.runes.every((r) => r < 128), isTrue);
      expect(jsonDecode(arg), containsPair('path', '/Cartella è/f.json'));
      expect(jsonDecode(arg), containsPair('mode', 'overwrite'));
    });

    test(
      'sposta: se la destinazione esiste, errore e nessun file perso',
      () async {
        final c = _Copione([
          _token(),
          RispostaHttp(409, utf8.encode('{"error_summary":"to/conflict/"}')),
        ]);
        await expectLater(
          _conn(c).sposta('/a', '/b'),
          throwsA(isA<ErroreDropbox>()),
        );
      },
    );
  });

  group('cartella condivisa', () {
    test('un errore a metà scarico passa a chi sincronizza', () async {
      final c = _Copione([
        _token(),
        const RispostaHttp(400, []), // elenca: errore generico
      ]);
      final cartella = CartellaDropbox(() async => _conn(c), '/DuckySaving');
      await expectLater(cartella.elenca('b1'), throwsA(isA<ErroreDropbox>()));
    });

    test('senza Dropbox collegato: messaggio per collegarlo', () async {
      DropboxSalvato.provaImposta(null);
      await expectLater(
        cartellaDa('dropbox:/D', DropboxSalvato.richiedi).budget(),
        throwsA(
          isA<ErroreDropbox>().having(
            (e) => e.messaggio,
            'm',
            contains('non è collegato'),
          ),
        ),
      );
    });

    test('leggere due volte un file non cambiato non lo riscarica', () async {
      final c = _Copione([
        _token(),
        _json(200, {
          'entries': [
            {'.tag': 'file', 'name': 'x.jsonl', 'rev': 'R1'},
          ],
          'has_more': false,
        }),
        RispostaHttp(200, utf8.encode('uno\n'), {
          'dropbox-api-result': '{"rev":"R1"}',
        }),
        _json(200, {
          'entries': [
            {'.tag': 'file', 'name': 'x.jsonl', 'rev': 'R1'},
          ],
          'has_more': false,
        }),
      ]);
      final conn = _conn(c);
      final cartella = CartellaDropbox(() async => conn, '/D');
      await cartella.elenca('b');
      expect(await cartella.leggi('b', 'x.jsonl'), 'uno\n');
      await cartella.elenca('b');
      expect(await cartella.leggi('b', 'x.jsonl'), 'uno\n');
      expect(
        c.chiamate.where((x) => x.url.path == '/2/files/download'),
        hasLength(1),
      );
    });
  });

  group('collegamento', () {
    test('codice rifiutato: errore con le istruzioni', () async {
      final c = _Copione([RispostaHttp(400, const [])]);
      await expectLater(
        ConnessioneDropbox.collega(
          chiaveApp: 'k',
          codice: 'x',
          verifica: 'v',
          invia: c.invia,
        ),
        throwsA(
          isA<ErroreDropbox>().having(
            (e) => e.messaggio,
            'm',
            contains('codice'),
          ),
        ),
      );
    });

    test(
      'Dropbox risponde 200 ma senza token di rinnovo: errore sui permessi',
      () async {
        final c = _Copione([
          _json(200, {'access_token': 'a'}),
        ]);
        await expectLater(
          ConnessioneDropbox.collega(
            chiaveApp: 'k',
            codice: 'x',
            verifica: 'v',
            invia: c.invia,
          ),
          throwsA(
            isA<ErroreDropbox>().having(
              (e) => e.messaggio,
              'm',
              contains('Permissions'),
            ),
          ),
        );
      },
    );

    test('il codice si manda senza spazi e con la verifica PKCE', () async {
      final corpi = <Map<String, String>>[];
      await ConnessioneDropbox.collega(
        chiaveApp: 'k',
        codice: '  abc \n',
        verifica: 'ver',
        invia: (m, u, t, corpo) async {
          corpi.add(Uri.splitQueryString(utf8.decode(corpo)));
          return _json(200, {'refresh_token': 'r'});
        },
      );
      expect(corpi.single, containsPair('code', 'abc'));
      expect(corpi.single, containsPair('code_verifier', 'ver'));
      expect(corpi.single, containsPair('grant_type', 'authorization_code'));
    });

    test('salvataggio su disco: si rilegge, si dimentica, un file rotto vale "non collegato"', () async {
      final dir = await Directory.systemTemp.createTemp('dropbox_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/sotto/dropbox.json');
      expect(await ConnessioneDropbox.daFile(file), isNull);
      await ConnessioneDropbox(chiaveApp: 'k', tokenRinnovo: 'r1').salva(file);
      final letta = await ConnessioneDropbox.daFile(file);
      expect((letta!.chiaveApp, letta.tokenRinnovo), ('k', 'r1'));
      await file.writeAsString('{rotto');
      expect(await ConnessioneDropbox.daFile(file), isNull);
      await file.writeAsString('{"chiave": 1}');
      expect(await ConnessioneDropbox.daFile(file), isNull);
      await ConnessioneDropbox.dimentica(file);
      expect(await file.exists(), isFalse);
      await ConnessioneDropbox.dimentica(file); // già assente: nessun errore
    });
  });
}
