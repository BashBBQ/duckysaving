// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:flutter_test/flutter_test.dart';

/// Portachiavi che non risponde finché [guasto] è vero.
class _Guasto extends PortachiaviMemoria {
  bool guasto = true;

  void _controlla() {
    if (guasto) throw StateError('portachiavi assente');
  }

  @override
  Future<String?> leggi(String chiave) async {
    _controlla();
    return super.leggi(chiave);
  }

  @override
  Future<void> scrivi(String chiave, String valore) async {
    _controlla();
    return super.scrivi(chiave, valore);
  }

  @override
  Future<void> elimina(String chiave) async {
    _controlla();
    return super.elimina(chiave);
  }
}

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dropbox_archivio');
    file = File('${dir.path}/dropbox.json');
  });
  tearDown(() => dir.delete(recursive: true));

  ConnessioneDropbox conn([String token = 'r1']) =>
      ConnessioneDropbox(chiaveApp: 'k', tokenRinnovo: token);

  Future<void> soloUtente() async {
    if (Platform.isWindows) return;
    expect((await file.stat()).mode & 0x1ff, 0x180); // 600
  }

  test('con il portachiavi il token non va su file', () async {
    final p = PortachiaviMemoria();
    final a = ArchivioDropbox(p, file);
    await a.salva(conn());
    expect(await file.exists(), isFalse);
    expect((await a.leggi()).connessione!.tokenRinnovo, 'r1');
    await a.dimentica();
    expect((await a.leggi()).connessione, isNull);
    expect(p.valori, isEmpty);
  });

  test('il file di prima passa nel portachiavi e si cancella', () async {
    await conn().salva(file);
    final p = PortachiaviMemoria();
    final a = ArchivioDropbox(p, file);
    expect((await a.leggi()).connessione!.tokenRinnovo, 'r1');
    expect(await file.exists(), isFalse);
    expect((await a.leggi()).connessione!.tokenRinnovo, 'r1');
  });

  test('senza portachiavi: file con permessi 600, poi si sposta', () async {
    await file.writeAsString('{"chiave":"k","rinnovo":"vecchio"}');
    if (!Platform.isWindows) await Process.run('chmod', ['644', file.path]);
    final p = _Guasto();
    final a = ArchivioDropbox(p, file);
    expect((await a.leggi()).connessione!.tokenRinnovo, 'vecchio');
    await soloUtente();
    await file.delete();
    await a.salva(conn('nuovo'));
    await soloUtente();
    expect((await a.leggi()).connessione!.tokenRinnovo, 'nuovo');

    p.guasto = false;
    expect((await a.leggi()).connessione!.tokenRinnovo, 'nuovo');
    expect(await file.exists(), isFalse);
  });

  test('portachiavi che non risponde e nessun file: si riproverà', () async {
    final r = await ArchivioDropbox(_Guasto(), file).leggi();
    expect(r.connessione, isNull);
    expect(r.certo, isFalse);
  });

  test('scollegare senza portachiavi vale anche quando torna', () async {
    final p = _Guasto()..guasto = false;
    final a = ArchivioDropbox(p, file);
    await a.salva(conn());
    p.guasto = true;
    await a.dimentica();
    expect((await a.leggi()).connessione, isNull);
    p.guasto = false;
    expect((await a.leggi()).connessione, isNull);
    expect(p.valori, isEmpty);
    expect(await file.exists(), isFalse);
  });
}
