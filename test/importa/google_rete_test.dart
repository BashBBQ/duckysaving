// SPDX-License-Identifier: GPL-3.0-or-later
// Scarico dei fogli Google senza rete: esiti di ogni risposta.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:duckysaving/importa/google.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:flutter_test/flutter_test.dart';

const _link = 'https://docs.google.com/spreadsheets/d/abc123/edit';
final _xlsx = Uint8List.fromList([0x50, 0x4B, 3, 4, 9, 9]);

Matcher _errore(String parte) => throwsA(
  isA<FoglioNonValido>().having(
    (e) => e.messaggio,
    'messaggio',
    contains(parte),
  ),
);

void main() {
  test('foglio condiviso: restituisce i byte e chiede l\'indirizzo di esportazione', () async {
    Uri? chiesto;
    final byte = await scaricaFoglioGoogle(
      _link,
      scarica: (uri) async {
        chiesto = uri;
        return (stato: 200, corpo: _xlsx);
      },
    );
    expect(byte, _xlsx);
    expect(
      chiesto.toString(),
      'https://docs.google.com/spreadsheets/d/abc123/export?format=xlsx',
    );
  });

  test('link che non è di Google: non si va in rete', () async {
    var chiamate = 0;
    await expectLater(
      scaricaFoglioGoogle(
        'https://example.com/x',
        scarica: (_) async {
          chiamate++;
          return (stato: 200, corpo: _xlsx);
        },
      ),
      _errore('non sembra di un foglio Google'),
    );
    expect(chiamate, 0);
  });

  test('foglio non condiviso (pagina di accesso, 200 ma non xlsx)', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => (
          stato: 200,
          corpo: Uint8List.fromList('<html>Accedi</html>'.codeUnits),
        ),
      ),
      _errore('Chiunque abbia il link'),
    );
  });

  test('foglio inesistente (404) e altri stati', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => (stato: 404, corpo: Uint8List(0)),
      ),
      _errore('non esiste'),
    );
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => (stato: 500, corpo: _xlsx),
      ),
      _errore('Google non ha dato il foglio'),
    );
  });

  test('senza rete: messaggio per scaricare a mano', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => throw const SocketException('giù'),
      ),
      _errore('controlla la connessione'),
    );
  });

  test('troppo lento: stesso messaggio di quando manca la rete', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => throw TimeoutException('lento'),
      ),
      _errore('controlla la connessione'),
    );
  });

  test('errore HTTP durante lo scarico', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async => throw const HttpException('chiusa'),
      ),
      _errore('chiusa'),
    );
  });

  test('foglio troppo grande: l\'errore del limite passa invariato', () async {
    await expectLater(
      scaricaFoglioGoogle(
        _link,
        scarica: (_) async =>
            throw FoglioNonValido((l) => l.impErrGoogleTroppoGrande),
      ),
      _errore('troppo grande'),
    );
  });
}
