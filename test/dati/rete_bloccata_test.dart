// SPDX-License-Identifier: GPL-3.0-or-later
// Un server vero che si ferma o chiude a metà risposta: né le banche né
// Dropbox restano in attesa.
import 'dart:io';

import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late bool chiude;
  late Uri indirizzo;

  setUp(() async {
    chiude = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    indirizzo = Uri.parse('http://127.0.0.1:${server.port}/');
    server.listen((richiesta) async {
      await richiesta.drain<void>();
      final socket = await richiesta.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\nmetà');
      await socket.flush();
      if (chiude) socket.destroy();
    });
  });

  tearDown(() => server.close(force: true));

  const poco = Duration(milliseconds: 200);

  for (final caso in ['si ferma', 'chiude']) {
    test('Dropbox, il server $caso a metà risposta', () async {
      chiude = caso == 'chiude';
      await expectLater(
        inviaHttpReale('POST', indirizzo, const {}, const [], attesa: poco),
        throwsA(isA<ErroreDropbox>()),
      );
    });

    test('banca, il server $caso a metà risposta', () async {
      chiude = caso == 'chiude';
      await expectLater(
        trasportoHttp('GET', indirizzo, const {}, null, attesa: poco),
        throwsA(isA<ErroreBanca>()),
      );
    });
  }
}
