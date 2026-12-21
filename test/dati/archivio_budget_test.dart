// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

ArchivioBudget archivioIn(Directory cartella) => ArchivioBudget(
  cartella,
  apriDatabase: (file, chiave) => DatabaseDuckySaving(
    NativeDatabase(
      File('${cartella.path}/$file.sqlite'),
      setup: (db) => impostaChiave(db, chiave),
    ),
  ),
);

void main() {
  late Directory cartella;

  setUp(() async {
    cartella = await Directory.systemTemp.createTemp('duckysaving');
  });
  tearDown(() => cartella.delete(recursive: true));

  test('senza indice c\'è "Il mio budget" sul file di prima', () async {
    final archivio = archivioIn(cartella);
    final voci = await archivio.elenco();
    expect(voci, hasLength(1));
    expect(voci.single.nome, nomePrimoBudget);
    expect(voci.single.file, filePrimoBudget);
    expect(await archivio.daAprire(), voci.single);
    expect(File('${cartella.path}/duckysaving_budget.json').existsSync(), true);
  });

  test('chi aggiorna l\'app ritrova i suoi dati', () async {
    // Il database creato dalla versione con un budget solo.
    final vecchio = DatabaseDuckySaving(
      NativeDatabase(File('${cartella.path}/duckysaving.sqlite')),
    );
    await caricaDatiEsempio(vecchio);
    final conti = (await vecchio.select(vecchio.conti).get()).length;
    await vecchio.close();

    final archivio = archivioIn(cartella);
    final db = archivio.apri(await archivio.daAprire());
    addTearDown(db.close);
    expect(await db.select(db.conti).get(), hasLength(conti));
  });

  test('i budget hanno dati separati e si ricorda l\'ultimo aperto', () async {
    final archivio = archivioIn(cartella);
    final primo = await archivio.daAprire();
    final casa = await archivio.crea('  Casa al mare ');
    expect(casa.nome, 'Casa al mare');
    expect(casa.file, isNot(filePrimoBudget));

    final dbPrimo = archivio.apri(primo);
    await caricaDatiEsempio(dbPrimo);
    await dbPrimo.close();
    final dbCasa = archivio.apri(casa);
    expect(await dbCasa.vuoto(), true);
    await dbCasa.creaConto('Cassa comune', TipoConto.contanti);
    await dbCasa.close();

    await archivio.segnaAperto(casa);
    // Un nuovo avvio rilegge l'indice dal disco.
    final riaperto = archivioIn(cartella);
    expect((await riaperto.elenco()).map((v) => v.nome), [
      'Casa al mare',
      nomePrimoBudget,
    ]);
    expect(await riaperto.daAprire(), casa);
    final db = riaperto.apri(casa);
    addTearDown(db.close);
    expect((await db.select(db.conti).get()).map((c) => c.nome), [
      'Cassa comune',
    ]);
  });

  test('nomi vuoti o doppi non sono ammessi', () async {
    final archivio = archivioIn(cartella);
    await archivio.crea('Casa');
    expect(() => archivio.crea('   '), throwsA(isA<NomeBudgetNonValido>()));
    expect(() => archivio.crea('casa'), throwsA(isA<NomeBudgetNonValido>()));
  });

  test('rinominare cambia il nome ma non id e file', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Casa');
    final nuova = await archivio.rinomina(casa, 'Casa in montagna');
    expect(nuova.id, casa.id);
    expect(nuova.file, casa.file);
    // Rinominare con lo stesso nome (cambiando le maiuscole) è ammesso.
    await archivio.rinomina(nuova, 'casa in montagna');
    expect(
      (await archivioIn(cartella).elenco()).map((v) => v.nome),
      contains('casa in montagna'),
    );
  });

  test('eliminare toglie il budget e il suo file', () async {
    final archivio = archivioIn(cartella);
    final primo = await archivio.daAprire();
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    await db.creaConto('Cassa', TipoConto.contanti);
    await db.close();
    final file = File('${cartella.path}/${casa.file}.sqlite');
    expect(file.existsSync(), true);

    await archivio.segnaAperto(casa);
    await archivio.elimina(casa);
    expect(file.existsSync(), false);
    expect(await archivio.elenco(), [primo]);
    expect(await archivio.daAprire(), primo);
    // L'ultimo rimasto non si elimina.
    expect(() => archivio.elimina(primo), throwsStateError);
  });

  test('un indice rovinato si ricostruisce dai file', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    await db.creaConto('Cassa', TipoConto.contanti);
    await db.close();
    await File('${cartella.path}/duckysaving_budget.json')
        .writeAsString('{non è json');

    final voci = await archivioIn(cartella).elenco();
    expect(voci.map((v) => v.file), containsAll([filePrimoBudget, casa.file]));
  });

  test('i budget si spostano nella nuova cartella una volta sola', () async {
    final vecchia = Directory('${cartella.path}/documenti')..createSync();
    final nuova = Directory('${cartella.path}/dati');
    final vecchio = archivioIn(vecchia);
    final casa = await vecchio.crea('Casa');
    final db = vecchio.apri(casa);
    await caricaDatiEsempio(db);
    await db.close();
    File('${vecchia.path}/altro.txt').writeAsStringSync('non mio');

    await ArchivioBudget.spostaBudget(da: vecchia, a: nuova);
    final spostati = nuova.listSync().map((f) => f.uri.pathSegments.last);
    expect(
      spostati,
      containsAll(['duckysaving_budget.json', '${casa.file}.sqlite']),
    );
    expect(spostati, isNot(contains('altro.txt')));
    expect(File('${vecchia.path}/altro.txt').existsSync(), isTrue);
    expect(File('${vecchia.path}/${casa.file}.sqlite').existsSync(), isFalse);

    final archivio = archivioIn(nuova);
    final voci = await archivio.elenco();
    expect(voci.map((v) => v.nome), contains('Casa'));
    final aperto = archivio.apri(voci.firstWhere((v) => v.nome == 'Casa'));
    expect(await aperto.vuoto(), isFalse);
    await aperto.close();

    // Con l'indice già nella nuova cartella non si sposta più niente.
    File('${vecchia.path}/duckysaving.sqlite').writeAsStringSync('vecchio');
    await ArchivioBudget.spostaBudget(da: vecchia, a: nuova);
    expect(File('${vecchia.path}/duckysaving.sqlite').existsSync(), isTrue);
  });

  test('un backup al giorno, gli ultimi 14, e si riapre a parte', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    addTearDown(db.close);
    await caricaDatiEsempio(db);

    final primo = DateTime(2026, 11, 1);
    expect(await archivio.backup(casa, db, oggi: primo), isNotNull);
    // Lo stesso giorno non se ne fa un altro.
    expect(await archivio.backup(casa, db, oggi: primo), isNull);
    for (var g = 2; g <= 20; g++) {
      await archivio.backup(casa, db, oggi: DateTime(2026, 11, g));
    }
    final giorni = await archivio.backupDisponibili(casa);
    expect(giorni, hasLength(ArchivioBudget.backupDaTenere));
    expect(giorni.first, DateTime(2026, 11, 20));
    expect(giorni.last, DateTime(2026, 11, 7));

    // Dopo il backup si cancella una transazione: il backup la ha ancora.
    final prima = await db.select(db.transazioni).get();
    await db.eliminaTransazione(prima.first.id);
    final copia = await archivio.ripristinaBackup(casa, DateTime(2026, 11, 20));
    expect(copia.nome, 'Casa (backup del 20/11/2026)');
    final dbCopia = archivio.apri(copia);
    addTearDown(dbCopia.close);
    expect(
      await dbCopia.select(dbCopia.transazioni).get(),
      hasLength(prima.length),
    );
    expect(
      (await archivio.elenco()).map((v) => v.nome),
      containsAll(['Casa', 'Casa (backup del 20/11/2026)']),
    );

    // Eliminando il budget spariscono anche i suoi backup.
    await db.close();
    await archivio.elimina(casa);
    expect(await archivio.backupDisponibili(casa), isEmpty);
  });

  test(
    'il backup di un budget sincronizzato si riapre non sincronizzato',
    () async {
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final condivisa = Directory('${cartella.path}/condivisa')..createSync();
      await RegistroSinc(db).attiva(condivisa.path);
      await archivio.backup(casa, db, oggi: DateTime(2026, 11, 25));

      final copia = await archivio.ripristinaBackup(
        casa,
        DateTime(2026, 11, 25),
      );
      final dbCopia = archivio.apri(copia);
      addTearDown(dbCopia.close);
      expect((await RegistroSinc(dbCopia).info()).attiva, isFalse);
      // Le modifiche nella copia non finiscono nel registro.
      await dbCopia.aggiungiTransazione(
        contoId: (await dbCopia.select(dbCopia.conti).get()).first.id,
        data: DateTime(2026, 11, 25),
        importo: -100,
      );
      final registro = await dbCopia
          .customSelect('SELECT count(*) AS n FROM sinc_registro')
          .getSingle();
      expect(registro.read<int>('n'), 0);
    },
  );

  test('una copia salvata alla versione 19 si ripristina senza lasciare '
      'la copia di prima dello schema 20', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    addTearDown(db.close);
    final conto = await db.creaConto('Conto', TipoConto.corrente);
    final id = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 1),
      importo: -100,
    );
    final momento = await archivio.salvaCopia(casa, db);
    // La copia com'era prima dello schema 20.
    final file = Directory('${cartella.path}/backup/${casa.file}/copie')
        .listSync()
        .single;
    final grezzo = sqlite.sqlite3.open(file.path);
    grezzo.execute(
      "UPDATE transazioni SET data = '2027-01-01T00:00:00.000 +01:00'",
    );
    grezzo.execute('PRAGMA user_version = 19');
    grezzo.close();
    await db.eliminaTransazione(id);

    await archivio.ripristinaCopia(casa, db, momento);
    final t = await db.select(db.transazioni).getSingle();
    expect(t.data, DateTime(2027, 1, 1));
    expect(
      Directory('${cartella.path}/backup/${casa.file}.ripristino').existsSync(),
      isFalse,
    );
    expect(
      File('${cartella.path}/${casa.file}.ripristino.sqlite').existsSync(),
      isFalse,
    );
  });

  test('una copia salvata a mano riporta il budget com\'era', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    addTearDown(db.close);
    await caricaDatiEsempio(db);
    final condivisa = Directory('${cartella.path}/condivisa')..createSync();
    await RegistroSinc(db).attiva(condivisa.path);

    final momento = await archivio.salvaCopia(
      casa,
      db,
      ora: DateTime(2026, 12, 1, 10, 30, 5),
    );
    expect(momento, DateTime(2026, 12, 1, 10, 30, 5));
    // Nello stesso secondo la seconda copia va al secondo dopo.
    final seconda = await archivio.salvaCopia(
      casa,
      db,
      ora: DateTime(2026, 12, 1, 10, 30, 5),
    );
    expect(seconda, DateTime(2026, 12, 1, 10, 30, 6));
    await archivio.eliminaCopia(casa, seconda);
    expect(await archivio.copie(casa), [momento]);

    // Dopo la copia: una transazione eliminata, una aggiunta, un conto
    // rinominato.
    final prima = await db.select(db.transazioni).get();
    final conto = (await db.select(db.conti).get()).first;
    await db.eliminaTransazione(prima.first.id);
    await db.aggiungiTransazione(
      contoId: conto.id,
      data: DateTime(2026, 12, 1),
      importo: -999,
    );
    await db.customStatement(
      "UPDATE conti SET nome = 'Altro nome' "
      "WHERE id = '${conto.id}'",
    );
    final registroPrima =
        (await db
                .customSelect('SELECT count(*) AS n FROM sinc_registro')
                .getSingle())
            .read<int>('n');

    final salvata = await archivio.ripristinaCopia(casa, db, momento);
    final dopo = await db.select(db.transazioni).get();
    expect(dopo.map((t) => t.id).toSet(), prima.map((t) => t.id).toSet());
    expect(
      (await db.select(db.conti).get())
          .firstWhere((c) => c.id == conto.id)
          .nome,
      conto.nome,
    );
    // Il ripristino passa agli altri dispositivi, solo con ciò che cambia.
    final registroDopo =
        (await db
                .customSelect('SELECT count(*) AS n FROM sinc_registro')
                .getSingle())
            .read<int>('n');
    expect(registroDopo - registroPrima, inInclusiveRange(3, 6));
    // La riga eliminata e rimessa è segnata, così torna anche sugli altri.
    final rimesse = await db
        .customSelect(
          "SELECT count(*) AS n FROM sinc_registro WHERE colonna = '*rinata'",
        )
        .getSingle();
    expect(rimesse.read<int>('n'), 1);
    // Lo stato di prima del ripristino è salvato come copia.
    expect(await archivio.copie(casa), [salvata, momento]);
    await archivio.ripristinaCopia(casa, db, salvata);
    expect(await db.select(db.transazioni).get(), hasLength(prima.length));
    expect(
      (await db.select(db.conti).get())
          .firstWhere((c) => c.id == conto.id)
          .nome,
      'Altro nome',
    );
    // La copia letta non lascia file in giro.
    expect(
      File('${cartella.path}/${casa.file}.ripristino.sqlite').existsSync(),
      isFalse,
    );
  });
}
