// SPDX-License-Identifier: GPL-3.0-or-later
// Backup: una copia alla volta per budget e registro degli errori.
import 'dart:io';

import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/registro_errori.dart';
import 'package:flutter_test/flutter_test.dart';

import 'archivio_budget_test.dart' show archivioIn;

void main() {
  late Directory cartella;

  setUp(() async {
    cartella = await Directory.systemTemp.createTemp('duckysaving');
  });
  tearDown(() => cartella.delete(recursive: true));

  File registro() => File('${cartella.path}/errori.log');

  test('due backup chiesti insieme fanno una copia sola', () async {
    final archivio = archivioIn(cartella);
    final voce = await archivio.daAprire();
    final db = archivio.apri(voce);
    addTearDown(db.close);
    await db.creaGruppo('Casa');
    final oggi = DateTime(2026, 11, 20);
    final esiti = await Future.wait([
      archivio.backup(voce, db, oggi: oggi),
      archivio.backup(voce, db, oggi: oggi),
    ]);
    expect(esiti[0]!.existsSync(), isTrue);
    // Lo stesso lavoro, non due copie una sull'altra.
    expect(identical(esiti[0], esiti[1]), isTrue);
    expect(await archivio.backupDisponibili(voce), hasLength(1));
    expect(registro().existsSync(), isFalse);
  });

  test('un backup fallito finisce in errori.log', () async {
    final archivio = archivioIn(cartella);
    final voce = await archivio.daAprire();
    final db = archivio.apri(voce);
    addTearDown(db.close);
    // Un file dove serve la cartella dei backup.
    File('${cartella.path}/backup').writeAsStringSync('');
    await expectLater(
      archivio.backup(voce, db),
      throwsA(isA<FileSystemException>()),
    );
    expect(registro().readAsStringSync(), contains('Backup'));
    expect(registro().readAsStringSync(), contains('Exception'));
  });

  test('il registro ruota quando è grande', () {
    registro().writeAsStringSync('x' * (maxRegistroErrori + 1));
    annotaErrore(cartella, 'Prova', 'guasto');
    expect(registro().readAsStringSync(), contains('guasto'));
    expect(registro().lengthSync(), lessThan(1000));
    expect(File('${registro().path}.1').existsSync(), isTrue);
  });

  test('riconosce il disco pieno', () {
    FileSystemException os(int codice) =>
        FileSystemException('scrittura', 'f', OSError('x', codice));
    expect(spazioEsaurito(os(28), windows: false), isTrue);
    expect(spazioEsaurito(os(112), windows: true), isTrue);
    expect(spazioEsaurito(os(39), windows: true), isTrue);
    // Su Linux 39 è "cartella non vuota".
    expect(spazioEsaurito(os(39), windows: false), isFalse);
    expect(
      spazioEsaurito('SqliteException(13): database or disk is full'),
      isTrue,
    );
    expect(spazioEsaurito(os(13), windows: false), isFalse);
  });

  test('il messaggio dice chiaramente che manca lo spazio', () {
    expect(
      messaggioBackupFallito('database or disk is full'),
      contains('spazio su disco è esaurito'),
    );
    expect(messaggioBackupFallito('guasto'), contains('Errore: guasto'));
  });

  test('il registro non lancia mai errori', () {
    annotaErrore(Directory('${cartella.path}/manca/proprio'), 'Prova', 'x');
  });
}
