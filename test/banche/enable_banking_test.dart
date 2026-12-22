// SPDX-License-Identifier: GPL-3.0-or-later
// Client di Enable Banking: lettura della chiave, JWT, codice incollato e
// chiamate con un trasporto finto. Le chiavi qui sotto sono generate per i
// test e non valgono per nessuna app.
import 'dart:convert';
import 'dart:typed_data';

import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/export.dart';

const chiavePkcs8 = '''
-----BEGIN PRIVATE KEY-----
MIICdgIBADANBgkqhkiG9w0BAQEFAASCAmAwggJcAgEAAoGBANMEKPEFMrvQxEqG
FiSA9bRELxVNkaMY+jeqhXGCNUhZ5KVb0KyeURGXSbQj1TMY0kSJ30OwkaRMdZ2R
7XGg8si9aj8OzpIOktoHd6QDncKESJt9/Ny93jmrDv2/hlqtSOxEEVIUH0F4Ftpu
a3C/noQ75+jCOpildiDUyB2ZYnLFAgMBAAECgYEAm/A0DUEJJ/B0TppeXKWMbaYB
oV2MZZn8twxlxucxVwFPTb/XKuloAXbquZvNXxBVut6kRlKCnob+V+5SKSmGn+iN
TPnPpv8SJ3VePAycfieSr4PW9LQMY6O7o23WubL+081Z8ZGOv6VN4np8ZnSDT7rE
B/AT/re9/RRhI33YV4ECQQDogitBya+ZevTU4JwDN+6CGdWMymN9uEmqWNWpupaQ
LSzXIlujBztr2xbauth9oZ/hYShnDXXyilJ6FSLuPbMlAkEA6FYYPDAtSR/qnOVO
uNcO2xQkfN5XQdLFchIj9FB/KTctXYrWj16gPIGqXIGHmN95kBF2+39DYKdD34Qc
K6N/IQJAQGNT4VseEu3XAWDWM5n4pfTLi7q8hKNVWyRQvzkZ2wF3qngsUmB9VygM
EzStIVVx9jM2whsbL7iYkJBr5PgXNQJAbaLjANQDKrSi87LJuTPS0NLqfPo21trt
TWz+BnZN61ccUz4HDdSrbKILkGeXYy5hoPh82yUs2FlWEA25dWZLwQJAK/rD8Kte
F6YrhlEYOmYFP5FcLck3C/ImzI9voJr3pxgsraGXGtoauQi7PyhnN4I+2Gp2tUQt
gTa55EdNcegD1g==
-----END PRIVATE KEY-----
''';

const chiavePkcs1 = '''
-----BEGIN RSA PRIVATE KEY-----
MIICXAIBAAKBgQDTBCjxBTK70MRKhhYkgPW0RC8VTZGjGPo3qoVxgjVIWeSlW9Cs
nlERl0m0I9UzGNJEid9DsJGkTHWdke1xoPLIvWo/Ds6SDpLaB3ekA53ChEibffzc
vd45qw79v4ZarUjsRBFSFB9BeBbabmtwv56EO+fowjqYpXYg1MgdmWJyxQIDAQAB
AoGBAJvwNA1BCSfwdE6aXlyljG2mAaFdjGWZ/LcMZcbnMVcBT02/1yrpaAF26rmb
zV8QVbrepEZSgp6G/lfuUikphp/ojUz5z6b/Eid1XjwMnH4nkq+D1vS0DGOju6Nt
1rmy/tPNWfGRjr+lTeJ6fGZ0g0+6xAfwE/63vf0UYSN92FeBAkEA6IIrQcmvmXr0
1OCcAzfughnVjMpjfbhJqljVqbqWkC0s1yJbowc7a9sW2rrYfaGf4WEoZw118opS
ehUi7j2zJQJBAOhWGDwwLUkf6pzlTrjXDtsUJHzeV0HSxXISI/RQfyk3LV2K1o9e
oDyBqlyBh5jfeZARdvt/Q2CnQ9+EHCujfyECQEBjU+FbHhLt1wFg1jOZ+KX0y4u6
vISjVVskUL85GdsBd6p4LFJgfVcoDBM0rSFVcfYzNsIbGy+4mJCQa+T4FzUCQG2i
4wDUAyq0ovOyybkz0tDS6nz6Ntba7U1s/gZ2TetXHFM+Bw3Uq2yiC5Bnl2MuYaD4
fNslLNhZVhANuXVmS8ECQCv6w/CrXhemK4ZRGDpmBT+RXC3JNwvyJsyPb6Ca96cY
LK2hlxraGrkIuz8oZzeCPthqdrVELYE2ueRHTXHoA9Y=
-----END RSA PRIVATE KEY-----
''';

Map<String, Object?> _parte(String b64) =>
    jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(b64))))
        as Map<String, Object?>;

void main() {
  group('chiave', () {
    test('PKCS#8 e PKCS#1 danno la stessa chiave', () {
      final a = leggiChiavePem(chiavePkcs8);
      final b = leggiChiavePem(chiavePkcs1);
      expect(a.modulus, b.modulus);
      expect(a.privateExponent, b.privateExponent);
    });

    test('testo che non è una chiave', () {
      expect(() => leggiChiavePem('ciao'), throwsA(isA<ErroreBanca>()));
      expect(
        () => leggiChiavePem(
          '-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----',
        ),
        throwsA(isA<ErroreBanca>()),
      );
    });
  });

  test('JWT RS256 con kid, iss, aud e scadenza, firma verificabile', () {
    final chiave = leggiChiavePem(chiavePkcs8);
    final ora = DateTime.utc(2026, 11, 30, 12);
    final jwt = creaJwt(idApp: 'id-app', chiave: chiave, ora: ora);
    final parti = jwt.split('.');
    expect(parti, hasLength(3));
    expect(_parte(parti[0]), {'typ': 'JWT', 'alg': 'RS256', 'kid': 'id-app'});
    final corpo = _parte(parti[1]);
    final iat = ora.millisecondsSinceEpoch ~/ 1000;
    expect(corpo['iss'], 'enablebanking.com');
    expect(corpo['aud'], 'api.enablebanking.com');
    expect(corpo['iat'], iat);
    expect(corpo['exp'], iat + 3600);

    final pubblica = RSAPublicKey(chiave.modulus!, BigInt.from(65537));
    final verifica = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(false, PublicKeyParameter<RSAPublicKey>(pubblica));
    final firma = base64Url.decode(base64Url.normalize(parti[2]));
    expect(
      verifica.verifySignature(
        Uint8List.fromList(utf8.encode('${parti[0]}.${parti[1]}')),
        RSASignature(firma),
      ),
      isTrue,
    );
  });

  group('codice incollato', () {
    test('codice da solo', () {
      expect(codiceDaIncollato('  abc-123 ', statoAtteso: 's'), 'abc-123');
    });
    test('indirizzo intero con lo state giusto', () {
      expect(
        codiceDaIncollato(
          'https://bashbbq.github.io/duckysaving/callback?state=s1&code=xyz',
          statoAtteso: 's1',
        ),
        'xyz',
      );
    });
    test('indirizzo senza state: codice di un\'altra richiesta', () {
      expect(
        () =>
            codiceDaIncollato('https://x/callback?code=xyz', statoAtteso: 's1'),
        throwsA(
          isA<ErroreBanca>().having(
            (e) => e.messaggio,
            'messaggio',
            lCorrente.errBancaCodiceAltraRichiesta,
          ),
        ),
      );
    });
    test('state diverso o errore della banca', () {
      expect(
        () => codiceDaIncollato(
          'https://x/callback?state=altro&code=xyz',
          statoAtteso: 's1',
        ),
        throwsA(isA<ErroreBanca>()),
      );
      expect(
        () => codiceDaIncollato(
          'https://x/callback?error=access_denied&state=s1',
          statoAtteso: 's1',
        ),
        throwsA(isA<ErroreBanca>()),
      );
    });
  });

  group('chiamate', () {
    late List<(String, Uri, String?)> chiamate;
    late List<({int stato, String corpo})> risposte;
    late EnableBanking client;

    setUp(() {
      chiamate = [];
      risposte = [];
      client = EnableBanking(
        idApp: 'id-app',
        chiave: leggiChiavePem(chiavePkcs1),
        trasporto: (metodo, uri, intestazioni, corpo) async {
          expect(intestazioni['Authorization'], startsWith('Bearer '));
          chiamate.add((metodo, uri, corpo));
          return risposte.removeAt(0);
        },
      );
    });

    test('trovaBanca legge nome esatto e durata del consenso', () async {
      risposte.add((
        stato: 200,
        corpo: jsonEncode({
          'aspsps': [
            {'name': 'Banca X', 'country': 'IT'},
            {
              'name': 'ING',
              'country': 'IT',
              'maximum_consent_validity': 15552000,
            },
          ],
        }),
      ));
      final b = await client.trovaBanca('ing');
      expect(b.nome, 'ING');
      expect(b.durata, const Duration(days: 180));
      expect(chiamate.single.$2.queryParameters['country'], 'IT');
    });

    test('auth e sessione', () async {
      risposte
        ..add((stato: 200, corpo: jsonEncode({'url': 'https://banca/x'})))
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'session_id': 'sess',
            'access': {'valid_until': '2027-05-29T12:00:00+00:00'},
            'accounts': [
              {
                'uid': 'u1',
                'identification_hash': 'h1',
                'name': 'Conto Corrente Arancio',
                'account_id': {'iban': 'IT60X0542811101000000123456'},
              },
            ],
          }),
        ));
      final url = await client.avviaAutorizzazione(
        banca: 'ING',
        stato: 'st',
        scadenza: DateTime.utc(2027, 5, 29),
      );
      expect(url.toString(), 'https://banca/x');
      final corpo = jsonDecode(chiamate.first.$3!) as Map;
      expect(corpo['aspsp'], {'name': 'ING', 'country': 'IT'});
      expect(corpo['redirect_url'], indirizzoRitorno);
      risposte.insert(0, (
        stato: 200,
        corpo: jsonEncode({'url': 'https://banca/y'}),
      ));
      await client.avviaAutorizzazione(
        banca: 'ING',
        stato: 'st',
        scadenza: DateTime.utc(2027, 5, 29),
        redirect: 'https://esempio.it/ritorno',
      );
      expect(
        (jsonDecode(chiamate.last.$3!) as Map)['redirect_url'],
        'https://esempio.it/ritorno',
      );
      expect(corpo['state'], 'st');
      expect((corpo['access'] as Map)['valid_until'], startsWith('2027-05-29'));

      final s = await client.creaSessione('codice');
      expect(s.id, 'sess');
      expect(s.conti.single.uid, 'u1');
      expect(s.conti.single.hash, 'h1');
      expect(s.conti.single.descrizione, 'Conto Corrente Arancio …3456');
      expect(s.scadenza.toUtc(), DateTime.utc(2027, 5, 29, 12));
    });

    test('conti senza uid: si rilegge la sessione', () async {
      risposte
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'session_id': 'sess',
            'accounts': [
              {'identification_hash': 'h1', 'name': 'Conto N26'},
            ],
          }),
        ))
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'status': 'AUTHORIZED',
            'accounts': ['u1', 'u2'],
            'accounts_data': [
              {'uid': 'u1', 'identification_hash': 'h1'},
              {'uid': 'u2', 'identification_hash': 'h2'},
            ],
          }),
        ))
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'product': 'Spaces',
            'account_id': {'iban': 'IT00X0000000000000000009876'},
          }),
        ));
      final s = await client.creaSessione('codice');
      expect(
        [for (final c in s.conti) (c.uid, c.hash, c.descrizione)],
        [('u1', 'h1', 'Conto N26'), ('u2', 'h2', 'Spaces …9876')],
      );
      expect(chiamate[1].$2.path, '/sessions/sess');
      expect(chiamate[2].$2.path, '/accounts/u2/details');
    });

    test('nessun conto: errore con stato e numeri', () async {
      risposte
        ..add((
          stato: 200,
          corpo: jsonEncode({'session_id': 'sess', 'accounts': []}),
        ))
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'status': 'PENDING_AUTHORIZATION',
            'accounts': [],
            'accounts_data': [],
          }),
        ));
      await expectLater(
        client.creaSessione('codice'),
        throwsA(
          isA<ErroreBanca>()
              .having((e) => e.codice, 'codice', 'NESSUN_CONTO')
              .having(
                (e) => e.messaggio,
                'messaggio',
                contains('PENDING_AUTHORIZATION'),
              ),
        ),
      );
    });

    test('codice già usato: si spiega di ricollegare', () async {
      risposte.add((
        stato: 422,
        corpo: jsonEncode({
          'message': 'Session is already authorized',
          'error': 'ALREADY_AUTHORIZED',
        }),
      ));
      await expectLater(
        client.creaSessione('codice'),
        throwsA(
          isA<ErroreBanca>().having(
            (e) => e.messaggio,
            'messaggio',
            contains('già stato usato'),
          ),
        ),
      );
    });

    test('movimenti su più pagine', () async {
      risposte
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'transactions': [
              {'a': 1},
            ],
            'continuation_key': 'k2',
          }),
        ))
        ..add((
          stato: 200,
          corpo: jsonEncode({
            'transactions': [
              {'a': 2},
            ],
            'continuation_key': null,
          }),
        ));
      final righe = await client.movimenti('u1', DateTime(2026, 9, 1));
      expect(righe, hasLength(2));
      expect(chiamate[0].$2.path, '/accounts/u1/transactions');
      expect(chiamate[0].$2.queryParameters['date_from'], '2026-09-01');
      expect(chiamate[1].$2.queryParameters['continuation_key'], 'k2');
    });

    test('sessione scaduta', () async {
      risposte.add((
        stato: 401,
        corpo: jsonEncode({
          'message': 'Session expired',
          'error': 'EXPIRED_SESSION',
          'code': 401,
        }),
      ));
      await expectLater(
        client.movimenti('u1', DateTime(2026, 9, 1)),
        throwsA(
          isA<ErroreBanca>().having((e) => e.consensoScaduto, 'scaduto', true),
        ),
      );
    });
  });
}
