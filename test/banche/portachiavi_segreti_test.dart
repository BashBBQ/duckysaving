// SPDX-License-Identifier: GPL-3.0-or-later
// Segreti delle banche nel portachiavi: salvataggio, valori rovinati e
// portachiavi che non risponde, senza toccare quello vero del sistema.
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un portachiavi bloccato (per esempio il Secret Service non c'è).
class _Bloccato implements Portachiavi {
  @override
  Future<String?> leggi(String chiave) async => throw StateError('bloccato');
  @override
  Future<void> scrivi(String chiave, String valore) async =>
      throw StateError('bloccato');
  @override
  Future<void> elimina(String chiave) async => throw StateError('bloccato');
}

void main() {
  group('SegretiBanca', () {
    late PortachiaviMemoria memoria;
    late SegretiBanca segreti;
    setUp(() {
      memoria = PortachiaviMemoria();
      segreti = SegretiBanca(memoria);
    });

    test('vuoto: niente id, niente chiave, niente sessione', () async {
      expect(await segreti.idApp(), isNull);
      expect(await segreti.chiavePem(), isNull);
      expect(await segreti.sessione('h1'), isNull);
    });

    test('da rinnovare resta finché si rinnova la sessione', () async {
      expect(await segreti.daRinnovare('h1'), isFalse);
      await segreti.impostaDaRinnovare('h1', true);
      expect(await segreti.daRinnovare('h1'), isTrue);
      expect(await segreti.daRinnovare('h2'), isFalse);
      await segreti.salvaSessione('h1', (sessione: 's', uid: 'u'));
      expect(await segreti.daRinnovare('h1'), isFalse);
    });

    test('id e chiave: l\'id perde gli spazi, la chiave resta com\'è', () async {
      await segreti.salvaIdApp('  abc-123 \n');
      const pem =
          '-----BEGIN PRIVATE KEY-----\nAAA\nBBB\n-----END PRIVATE KEY-----\n';
      await segreti.salvaChiavePem(pem);
      expect(await segreti.idApp(), 'abc-123');
      expect(await segreti.chiavePem(), pem);
    });

    test('eliminaCredenziali toglie id e chiave ma non le sessioni', () async {
      await segreti.salvaIdApp('x');
      await segreti.salvaChiavePem('k');
      await segreti.salvaSessione('h1', (sessione: 's', uid: 'u'));
      await segreti.eliminaCredenziali();
      expect(await segreti.idApp(), isNull);
      expect(await segreti.chiavePem(), isNull);
      expect((await segreti.sessione('h1'))?.uid, 'u');
    });

    test('sessioni separate per collegamento, rinnovo e rimozione', () async {
      await segreti.salvaSessione('h1', (sessione: 's1', uid: 'u1'));
      await segreti.salvaSessione('h2', (sessione: 's2', uid: 'u2'));
      // Il rinnovo del consenso sostituisce la sessione di prima.
      await segreti.salvaSessione('h1', (sessione: 's1bis', uid: 'u1bis'));
      expect((await segreti.sessione('h1'))!.sessione, 's1bis');
      expect((await segreti.sessione('h2'))!.sessione, 's2');
      await segreti.eliminaSessione('h1');
      expect(await segreti.sessione('h1'), isNull);
      expect(await segreti.sessione('h2'), isNotNull);
    });

    test('sessione rovinata o incompleta vale "nessuna sessione"', () async {
      for (final rotto in [
        'non json',
        '[]',
        '{"sessione": "s"}',
        '{"uid": 3}',
      ]) {
        memoria.valori['enablebanking.sessione.h1'] = rotto;
        expect(await segreti.sessione('h1'), isNull, reason: rotto);
      }
    });
  });

  test(
    'portachiavi bloccato: l\'errore arriva a chi chiama, senza dati a metà',
    () async {
      final segreti = SegretiBanca(_Bloccato());
      await expectLater(segreti.idApp(), throwsStateError);
      await expectLater(segreti.salvaChiavePem('k'), throwsStateError);
      await expectLater(segreti.eliminaSessione('h1'), throwsStateError);
    },
  );

  group('PortachiaviSistema (plugin finto)', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test(
      'scrive in base64 e rilegge il testo originale, anche su più righe',
      () async {
        const p = PortachiaviSistema();
        await p.scrivi('k', 'riga1\nriga2 è');
        expect(await p.leggi('k'), 'riga1\nriga2 è');
        await p.elimina('k');
        expect(await p.leggi('k'), isNull);
      },
    );

    test('un valore salvato da una versione vecchia (senza base64) si legge ancora', () async {
      FlutterSecureStorage.setMockInitialValues({'vecchio': 'testo semplice'});
      expect(
        await const PortachiaviSistema().leggi('vecchio'),
        'testo semplice',
      );
    });

    test(
      'un valore in base64 rovinato vale "non c\'è", senza chiudere l\'app',
      () async {
        FlutterSecureStorage.setMockInitialValues({'k': 'b64:@@@non-base64'});
        expect(await const PortachiaviSistema().leggi('k'), isNull);
      },
    );
  });
}
