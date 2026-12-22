// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/aggiornamento/aggiornamento.dart';
import 'package:flutter_test/flutter_test.dart';

String _file(String versione, {String note = 'Correzioni'}) =>
    '{"versione":"$versione","pagina":"https://bashbbq.github.io/duckysaving/","note":"$note"}';

/// Preferenze in memoria e contatore dei download, per i test.
class _Prova {
  _Prova({this.risposta, PreferenzeAggiornamento? p})
    : p = p ?? const PreferenzeAggiornamento();

  String? risposta;
  PreferenzeAggiornamento p;
  int scaricati = 0;
  DateTime ora = DateTime(2026, 11, 30, 9);

  Future<Aggiornamento?> controlla({String installata = '0.1.2'}) =>
      controllaAggiornamento(
        scarica: () async {
          scaricati++;
          return risposta;
        },
        versione: () async => installata,
        leggi: () async => p,
        adesso: () => ora,
      );

  Future<void> rimanda() => rimandaAggiornamento(
    leggi: () async => p,
    salva: (n) async => p = n,
    adesso: () => ora,
  );
}

void main() {
  test('confronto versioni', () {
    expect(piuRecente('v1.0.1', '1.0.0+1'), isTrue);
    expect(piuRecente('1.10.0', '1.9.9'), isTrue);
    expect(piuRecente('0.1.3', '0.1.2'), isTrue);
    expect(piuRecente('0.2', '0.1.9'), isTrue);
    expect(piuRecente('1.0', '1.0.0'), isFalse);
    expect(piuRecente('v1.0.0', '1.0.0+5'), isFalse);
    expect(piuRecente('0.9.0', '1.0.0'), isFalse);
    expect(piuRecente('boh', '1.0.0'), isFalse);
  });

  test('versione più recente: avviso con pagina e note', () async {
    final a = await _Prova(risposta: _file('0.1.3')).controlla();
    expect(a?.versione, '0.1.3');
    expect(a?.pagina.host, 'bashbbq.github.io');
    expect(a?.note, 'Correzioni');
  });

  test('stessa versione o più vecchia: niente avviso', () async {
    expect(await _Prova(risposta: _file('0.1.2')).controlla(), isNull);
    expect(await _Prova(risposta: _file('0.1.1')).controlla(), isNull);
  });

  test('rete assente o file rotto: niente errori', () async {
    Future<Aggiornamento?> prova(Future<String?> Function() s) =>
        controllaAggiornamento(
          scarica: s,
          versione: () async => '1.0.0',
          leggi: () async => const PreferenzeAggiornamento(),
        );
    expect(await prova(() async => null), isNull); // offline / 404
    expect(await prova(() async => throw Exception('rete')), isNull);
    expect(await prova(() async => 'non json'), isNull);
    expect(await prova(() async => '{"versione":1}'), isNull);
    expect(
      await prova(() async => '{"versione":"9.0.0","pagina":"http://x.it/r"}'),
      isNull, // solo pagine https
    );
    // Preferenze illeggibili: nessun errore.
    expect(
      await controllaAggiornamento(
        scarica: () async => _file('9.0.0'),
        versione: () async => '1.0.0',
        leggi: () async => throw Exception('disco'),
      ),
      isNull,
    );
  });

  test('una release uscita nello stesso giorno si vede subito', () async {
    final p = _Prova(risposta: _file('0.1.2'));
    expect(await p.controlla(), isNull);
    p.ora = DateTime(2026, 11, 30, 21);
    p.risposta = _file('0.1.3');
    expect((await p.controlla())?.versione, '0.1.3');
    expect(p.scaricati, 2);
  });

  test('"Più tardi" vale fino a domani', () async {
    final p = _Prova(risposta: _file('0.1.3'));
    expect(await p.controlla(), isNotNull);
    await p.rimanda();
    p.ora = DateTime(2026, 11, 30, 18);
    expect(await p.controlla(), isNull);
    p.ora = DateTime(2026, 12, 1, 8);
    expect((await p.controlla())?.versione, '0.1.3');
  });

  test('interruttore spento: nessun controllo', () async {
    final p = _Prova(
      risposta: _file('0.1.3'),
      p: const PreferenzeAggiornamento(attivo: false),
    );
    expect(await p.controlla(), isNull);
    expect(p.scaricati, 0);
  });

  test('preferenze: andata e ritorno in JSON', () {
    final p = PreferenzeAggiornamento(
      attivo: false,
      rimandatoIl: DateTime(2026, 11, 30, 9),
    );
    final q = PreferenzeAggiornamento.daJson(p.toJson());
    expect(q.attivo, isFalse);
    expect(q.rimandatoIl, p.rimandatoIl);
    expect(PreferenzeAggiornamento.daJson('boh').attivo, isTrue);
  });

  group('scaricaVersionePubblica: tetto di dimensione', () {
    late HttpServer server;
    late void Function(HttpResponse) risponde;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) async {
        await r.drain<void>();
        risponde(r.response);
      });
    });
    tearDown(() => server.close(force: true));

    Future<String?> scarica() =>
        scaricaVersionePubblica(indirizzo: 'http://127.0.0.1:${server.port}/');

    test('il file normale si legge', () async {
      const json = '{"versione": "0.1.29", "note": "è uscita"}';
      risponde = (r) => r
        ..write(json)
        ..close();
      expect(await scarica(), json);
    });

    test('una risposta con Content-Length enorme dà null', () async {
      risponde = (r) => r
        ..contentLength = maxVersioneByte + 1
        ..write('{}')
        ..close().ignore();
      expect(await scarica(), isNull);
    });

    test('una risposta enorme senza Content-Length dà null', () async {
      risponde = (r) {
        r.headers.chunkedTransferEncoding = true;
        final pezzo = List.filled(16 * 1024, 120);
        for (var i = 0; i < 20; i++) {
          r.add(pezzo);
        }
        r.close().ignore();
      };
      expect(await scarica(), isNull);
    });

    test('un file proprio al limite si legge ancora', () async {
      final json = 'x' * maxVersioneByte;
      risponde = (r) => r
        ..write(json)
        ..close();
      expect(await scarica(), json);
    });

    test('un byte ogni poco: null entro il limite', () async {
      risponde = (r) async {
        r.headers.chunkedTransferEncoding = true;
        for (var i = 0; i < 100; i++) {
          try {
            r.add([120]);
            await r.flush();
          } catch (_) {
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        r.close().ignore();
      };
      final inizio = DateTime.now();
      final esito = await scaricaVersionePubblica(
        indirizzo: 'http://127.0.0.1:${server.port}/',
        limite: const Duration(milliseconds: 500),
      );
      expect(esito, isNull);
      expect(
        DateTime.now().difference(inizio),
        lessThan(const Duration(seconds: 3)),
      );
    });
  });
}
