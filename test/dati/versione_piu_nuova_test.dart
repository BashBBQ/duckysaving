// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'archivio_budget_test.dart' show archivioIn;

/// Un database creato da una versione dell'app più nuova di questa non si
/// apre e non si modifica: né `user_version` né il contenuto.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  /// Chiave di prova di un budget protetto (64 cifre esadecimali).
  final chiave = 'ab' * 32;

  late Directory cartella;
  setUp(() => cartella = Directory.systemTemp.createTempSync('duckysaving'));
  tearDown(() => cartella.deleteSync(recursive: true));

  DatabaseDuckySaving apriFile(File f, {String? chiaveDb}) =>
      DatabaseDuckySaving(
        NativeDatabase(f, setup: (db) => impostaChiave(db, chiaveDb)),
      );

  /// `user_version` del file, letto senza passare da Drift.
  int versioneDi(File f, {String? chiaveDb}) {
    final db = sqlite.sqlite3.open(f.path);
    try {
      impostaChiave(db, chiaveDb);
      return db.select('PRAGMA user_version').single.values.single! as int;
    } finally {
      db.close();
    }
  }

  void impostaVersione(File f, int versione, {String? chiaveDb}) {
    final db = sqlite.sqlite3.open(f.path);
    try {
      impostaChiave(db, chiaveDb);
      db.execute('PRAGMA user_version = $versione');
    } finally {
      db.close();
    }
  }

  String impronta(File f) => sha256.convert(f.readAsBytesSync()).toString();

  /// Crea un database all'ultima versione con qualche dato.
  Future<File> creaFile(String nome, {String? chiaveDb}) async {
    final f = File('${cartella.path}/$nome.sqlite');
    final db = apriFile(f, chiaveDb: chiaveDb);
    await caricaDatiEsempio(db);
    await db.close();
    return f;
  }

  Future<int> versioneApp() async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    return db.schemaVersion;
  }

  /// Prova ad aprire [f] e a leggere: deve fallire con l'errore giusto.
  Future<void> provaAApriRifiutando(
    File f,
    int versioneFile,
    int versioneProgramma, {
    String? chiaveDb,
  }) async {
    final db = apriFile(f, chiaveDb: chiaveDb);
    try {
      await expectLater(
        db.select(db.conti).get(),
        throwsA(
          isA<BudgetDaVersionePiuNuova>()
              .having((e) => e.versioneDelFile, 'versioneDelFile', versioneFile)
              .having(
                (e) => e.versioneDelProgramma,
                'versioneDelProgramma',
                versioneProgramma,
              ),
        ),
      );
    } finally {
      await db.close();
    }
  }

  test('un database più nuovo non si apre e il file resta identico', () async {
    final schema = await versioneApp();
    final f = await creaFile('nuovo');
    impostaVersione(f, schema + 1);
    final prima = impronta(f);

    await provaAApriRifiutando(f, schema + 1, schema);

    expect(impronta(f), prima);
    expect(versioneDi(f), schema + 1);
    // Nessun file di appoggio rimasto accanto al database.
    expect(cartella.listSync().map((e) => e.uri.pathSegments.last), [
      'nuovo.sqlite',
    ]);
  });

  test('si rifiuta anche con più versioni di scarto', () async {
    final schema = await versioneApp();
    final f = await creaFile('molto_nuovo');
    impostaVersione(f, schema + 40);
    final prima = impronta(f);
    await provaAApriRifiutando(f, schema + 40, schema);
    expect(impronta(f), prima);
  });

  test(
    'con la chiave giusta dà lo stesso errore, non «password errata»',
    () async {
      final schema = await versioneApp();
      final f = await creaFile('protetto', chiaveDb: chiave);
      impostaVersione(f, schema + 1, chiaveDb: chiave);
      final prima = impronta(f);

      await provaAApriRifiutando(f, schema + 1, schema, chiaveDb: chiave);

      expect(impronta(f), prima);
      expect(versioneDi(f, chiaveDb: chiave), schema + 1);
    },
  );

  test(
    'con la chiave sbagliata l\'errore non è quello della versione',
    () async {
      final schema = await versioneApp();
      final f = await creaFile('protetto2', chiaveDb: chiave);
      impostaVersione(f, schema + 1, chiaveDb: chiave);
      final prima = impronta(f);

      final db = apriFile(f, chiaveDb: 'cd' * 32);
      try {
        await expectLater(
          db.select(db.conti).get(),
          throwsA(isNot(isA<BudgetDaVersionePiuNuova>())),
        );
      } finally {
        await db.close();
      }
      expect(impronta(f), prima);
    },
  );

  test('versione corrente e precedente si aprono ancora', () async {
    final schema = await versioneApp();
    final corrente = await creaFile('corrente');
    final db = apriFile(corrente);
    expect(await db.select(db.conti).get(), isNotEmpty);
    await db.close();
    expect(versioneDi(corrente), schema);

    // Un database della versione precedente migra e arriva alla corrente.
    final precedente = await creaFile('precedente');
    impostaVersione(precedente, schema - 1);
    final db2 = apriFile(precedente);
    expect(await db2.select(db2.conti).get(), isNotEmpty);
    await db2.close();
    expect(versioneDi(precedente), schema);
  });

  group('da «Apri un backup»', () {
    test('un backup più nuovo non crea un budget e resta identico', () async {
      final schema = await versioneApp();
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await caricaDatiEsempio(db);
      await archivio.backup(casa, db, oggi: DateTime(2026, 12, 1));
      await db.close();

      final backup = File(
        '${cartella.path}/backup/${casa.file}/2026-12-01.sqlite',
      );
      impostaVersione(backup, schema + 1);
      final prima = impronta(backup);
      final budgetPrima = (await archivio.elenco()).length;
      final filePrima = cartella.listSync(recursive: true).length;

      await expectLater(
        archivio.ripristinaBackup(casa, DateTime(2026, 12, 1)),
        throwsA(isA<BudgetDaVersionePiuNuova>()),
      );

      expect(impronta(backup), prima);
      expect(versioneDi(backup), schema + 1);
      expect((await archivio.elenco()).length, budgetPrima);
      expect(cartella.listSync(recursive: true).length, filePrima);
    });

    test('un errore qualunque all\'apertura non lascia un budget', () async {
      final base = archivioIn(cartella);
      final casa = await base.crea('Casa');
      final db = base.apri(casa);
      await caricaDatiEsempio(db);
      await base.backup(casa, db, oggi: DateTime(2026, 12, 1));
      await db.close();
      // Come con il database in un isolate: l'errore non è del tipo atteso.
      final archivio = ArchivioBudget(
        cartella,
        apriDatabase: (_, _) => throw StateError('errore avvolto'),
      );
      final budgetPrima = (await archivio.elenco()).length;
      final filePrima = cartella.listSync(recursive: true).length;

      await expectLater(
        archivio.ripristinaBackup(casa, DateTime(2026, 12, 1)),
        throwsA(isA<StateError>()),
      );

      expect((await archivio.elenco()).length, budgetPrima);
      expect(cartella.listSync(recursive: true).length, filePrima);
    });

    test('lo stesso con un backup cifrato', () async {
      final schema = await versioneApp();
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await caricaDatiEsempio(db);
      final k = await archivio.proteggi(casa, db, 'password-di-prova');
      await archivio.backup(casa, db, oggi: DateTime(2026, 12, 1));
      await db.close();

      final backup = File(
        '${cartella.path}/backup/${casa.file}/2026-12-01.sqlite',
      );
      final chiaveDb = await chiaveDatabase(k);
      impostaVersione(backup, schema + 1, chiaveDb: chiaveDb);
      final prima = impronta(backup);
      final budgetPrima = (await archivio.elenco()).length;
      final filePrima = cartella.listSync(recursive: true).length;

      await expectLater(
        archivio.ripristinaBackup(casa, DateTime(2026, 12, 1), chiave: k),
        throwsA(isA<BudgetDaVersionePiuNuova>()),
      );

      expect(impronta(backup), prima);
      expect((await archivio.elenco()).length, budgetPrima);
      expect(cartella.listSync(recursive: true).length, filePrima);
    });
  });

  test(
    'una copia salvata più nuova non si ripristina e non cambia nulla',
    () async {
      final schema = await versioneApp();
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final momento = await archivio.salvaCopia(
        casa,
        db,
        ora: DateTime(2026, 12, 1, 10),
      );
      final copia = File(
        '${cartella.path}/backup/${casa.file}/copie/2026-12-01_10-00-00.sqlite',
      );
      impostaVersione(copia, schema + 1);
      final prima = impronta(copia);
      final conti = (await db.select(db.conti).get()).length;

      await expectLater(
        archivio.ripristinaCopia(casa, db, momento),
        throwsA(isA<BudgetDaVersionePiuNuova>()),
      );

      expect(impronta(copia), prima);
      expect(await archivio.copie(casa), [momento]);
      expect((await db.select(db.conti).get()).length, conti);
      expect(
        cartella.listSync().map((e) => e.uri.pathSegments.last),
        isNot(contains('${casa.file}.ripristino.sqlite')),
      );
    },
  );

  group('da «I miei budget» e all\'avvio', () {
    test(
      'apriConChiave rifiuta il budget più nuovo e chiude il database',
      () async {
        final schema = await versioneApp();
        final archivio = archivioIn(cartella);
        final casa = await archivio.crea('Casa');
        final db = archivio.apri(casa);
        await caricaDatiEsempio(db);
        await db.close();
        final f = File('${cartella.path}/${casa.file}.sqlite');
        impostaVersione(f, schema + 1);
        final prima = impronta(f);

        await expectLater(
          archivio.apriConChiave(casa, null),
          throwsA(isA<BudgetDaVersionePiuNuova>()),
        );
        expect(impronta(f), prima);

        // Un altro budget si apre senza problemi.
        final altro = await archivio.crea('Altro');
        final dbAltro = await archivio.apriConChiave(altro, null);
        expect(await dbAltro.select(dbAltro.conti).get(), isEmpty);
        await dbAltro.close();
      },
    );

    test(
      'un budget alla versione corrente si apre con apriConChiave',
      () async {
        final archivio = archivioIn(cartella);
        final casa = await archivio.crea('Casa');
        final db = await archivio.apriConChiave(casa, null);
        await caricaDatiEsempio(db);
        await db.close();
        final db2 = await archivio.apriConChiave(casa, null);
        expect(await db2.select(db2.conti).get(), isNotEmpty);
        await db2.close();
      },
    );
  });
}
