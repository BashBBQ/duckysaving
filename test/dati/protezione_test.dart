// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

import 'archivio_budget_test.dart' show archivioIn;

/// Vero se in qualche file sotto [d] compare [testo] in chiaro.
bool compareInChiaro(FileSystemEntity d, String testo) {
  final file = d is Directory
      ? d.listSync(recursive: true).whereType<File>()
      : [d as File];
  return file.any((f) => latin1.decode(f.readAsBytesSync()).contains(testo));
}

Future<List<String>> nomiConti(DatabaseDuckySaving db) async => [
  for (final r
      in await db.customSelect('SELECT nome FROM conti ORDER BY nome').get())
    r.read<String>('nome'),
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('ProtezioneBudget', () {
    test(
      'la password giusta restituisce la chiave, quella sbagliata no',
      () async {
        final (p, chiave) = await ProtezioneBudget.nuova(
          'cavolfiore',
          memoria: 8192,
          iterazioni: 1,
        );
        expect(chiave, hasLength(32));
        expect(await p.sblocca('cavolfiore'), chiave);
        expect(() => p.sblocca('Cavolfiore'), throwsA(isA<PasswordErrata>()));

        // Il JSON non contiene la password e si rilegge uguale.
        final testo = jsonEncode(p.json());
        expect(testo.contains('cavolfiore'), false);
        final riletta = ProtezioneBudget.daJson(jsonDecode(testo))!;
        expect(riletta, p);
        expect(await riletta.sblocca('cavolfiore'), chiave);
      },
    );

    test('un budget protetto con i parametri di prima (2 passaggi) si '
        'sblocca ancora', () async {
      // Protezione vera scritta con 64 MiB e 2 passaggi, i parametri
      // predefiniti fino al passaggio a 3.
      const vecchia =
          '{"versione":1,"kdf":"argon2id","memoria":65536,"iterazioni":2,'
          '"parallelismo":1,"sale":"QGMXdyQgN3oZFB+fvrrqfQ==",'
          '"chiave":"lPVEXqBh8SSr1XOxbd4s0FxCVbr6fp5zWkLA/oLm+FBdzV0kk79g1MW3'
          'MJKn28Z2rmrr8Vga7Qt+HzTA","modificata":1796138507166,'
          '"firma":"YyoHx0i58p7wo3BzqusWwkSeFKVFeZIcVr3rektDzl8="}';
      final chiave = base64.decode(
        'FiyHLUkx87IgpzGOGS707PNYE8hQFjyaPttBAP7nrUY=',
      );
      final p = ProtezioneBudget.daJson(jsonDecode(vecchia))!;
      expect(p.iterazioni, 2);
      expect(await p.sblocca('anatra vecchia'), chiave);
      expect(await p.firmataCon(chiave), true);
      expect(() => p.sblocca('anatra nuova'), throwsA(isA<PasswordErrata>()));

      // Le password nuove usano 3 passaggi.
      expect(ProtezioneBudget.iterazioniPredefinite, 3);
      final nuova = await ProtezioneBudget.proteggi(chiave, 'anatra nuova');
      expect(nuova.iterazioni, 3);
      expect(nuova.memoria, 65536);
      expect(await nuova.sblocca('anatra nuova'), chiave);
    });

    test('cambiare password porta Argon2id ai parametri predefiniti', () async {
      final (p, chiave) = await ProtezioneBudget.nuova(
        'prima-password',
        memoria: 8192,
        iterazioni: 2,
      );
      final q = await p.conPassword(chiave, 'seconda-password');
      expect(q.memoria, ProtezioneBudget.memoriaPredefinita);
      expect(q.iterazioni, ProtezioneBudget.iterazioniPredefinite);
      expect(await q.sblocca('seconda-password'), chiave);
    });

    test('cambiare password tiene la stessa chiave dei dati', () async {
      final (p, chiave) = await ProtezioneBudget.nuova(
        'prima-password',
        memoria: 8192,
        iterazioni: 1,
      );
      final q = await p.conPassword(chiave, 'seconda-password');
      expect(await q.sblocca('seconda-password'), chiave);
      expect(() => q.sblocca('prima-password'), throwsA(isA<PasswordErrata>()));
      expect(q.modificata, greaterThan(p.modificata));
      expect(await q.firmataCon(chiave), true);
      // Una protezione con un'altra chiave non è firmata con questa.
      final (altra, _) = await ProtezioneBudget.nuova(
        'seconda-password',
        memoria: 8192,
        iterazioni: 1,
      );
      expect(await altra.firmataCon(chiave), false);
    });

    test('parametri fuori misura non si accettano', () async {
      final (p, _) = await ProtezioneBudget.nuova(
        'password',
        memoria: 8192,
        iterazioni: 1,
      );
      final j = p.json()..['memoria'] = 1 << 30;
      expect(ProtezioneBudget.daJson(j), isNull);
    });

    test('il limite di memoria è 256 MiB', () async {
      final (p, _) = await ProtezioneBudget.nuova(
        'password',
        memoria: 8192,
        iterazioni: 1,
      );
      expect(
        ProtezioneBudget.daJson(p.json()..['memoria'] = 262144),
        isNotNull,
      );
      expect(ProtezioneBudget.daJson(p.json()..['memoria'] = 262145), isNull);
    });

    test('il cifrario rifiuta righe toccate o di un altro file', () async {
      final c = await Cifrario.da(List.filled(32, 7));
      final riga = await c.cifra('{"importo": 12345}', 'b/a.jsonl');
      expect(riga.contains('12345'), false);
      expect(await c.decifra(riga, 'b/a.jsonl'), '{"importo": 12345}');
      expect(await c.decifra(riga, 'b/altro.jsonl'), isNull);
      expect(
        await c.decifra(riga.substring(0, riga.length - 4), 'b/a.jsonl'),
        isNull,
      );
      final altra = await Cifrario.da(List.filled(32, 8));
      expect(await altra.decifra(riga, 'b/a.jsonl'), isNull);
    });
  });

  group('Budget protetto', () {
    late Directory cartella;

    setUp(() async {
      cartella = await Directory.systemTemp.createTemp('protezione');
    });
    tearDown(() async {
      try {
        await cartella.delete(recursive: true);
      } on FileSystemException {
        // File ancora aperti (Windows): non è l'oggetto del test.
      }
    });

    test('proteggi, riapri, cambia password, togli password', () async {
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      var db = archivio.apri(casa);
      await db.creaConto('Conto segretissimo', TipoConto.corrente);
      await archivio.backup(casa, db, oggi: DateTime(2026, 11, 1));
      final file = File('${cartella.path}/${casa.file}.sqlite');
      expect(compareInChiaro(file, 'segretissimo'), true);

      final chiave = await archivio.proteggi(casa, db, 'passw0rd!');
      await db.creaConto('Altro conto', TipoConto.contanti);
      await db.close();
      expect(archivio.protetto(casa), true);
      expect(compareInChiaro(cartella, 'segretissimo'), false);
      // Il backup in chiaro di prima non c'è più.
      expect(await archivio.backupDisponibili(casa), isEmpty);
      // Nel file della protezione non c'è la password.
      expect(compareInChiaro(cartella, 'passw0rd!'), false);

      // Si riapre solo con la password.
      expect(
        () => archivio.sblocca(casa, 'sbagliata'),
        throwsA(isA<PasswordErrata>()),
      );
      final k = await archivio.sblocca(casa, 'passw0rd!');
      expect(k, chiave);
      db = await archivioIn(cartella).apriConChiave(casa, k);
      expect(await nomiConti(db), ['Altro conto', 'Conto segretissimo']);

      // Il backup di un budget protetto è cifrato e si riapre con la chiave.
      await archivio.backup(casa, db, oggi: DateTime(2026, 11, 2));
      expect(compareInChiaro(cartella, 'segretissimo'), false);
      // Senza chiave il ripristino fallisce e non lascia voci in più.
      final prima = (await archivio.elenco()).length;
      expect(
        () => archivio.ripristinaBackup(casa, DateTime(2026, 11, 2)),
        throwsStateError,
      );
      expect((await archivio.elenco()).length, prima);
      final copia = await archivio.ripristinaBackup(
        casa,
        DateTime(2026, 11, 2),
        chiave: k,
      );
      expect(archivio.protetto(copia), true);
      final dbCopia = await archivio.apriConChiave(
        copia,
        await archivio.sblocca(copia, 'passw0rd!'),
      );
      expect(await nomiConti(dbCopia), hasLength(2));
      await dbCopia.close();

      // Cambio della password: il database non cambia.
      await archivio.cambiaPassword(casa, 'passw0rd!', 'nuova-password');
      expect(
        () => archivio.sblocca(casa, 'passw0rd!'),
        throwsA(isA<PasswordErrata>()),
      );
      expect(await archivio.sblocca(casa, 'nuova-password'), chiave);

      // Togliere la password vuole quella attuale.
      expect(
        () => archivio.togliPassword(casa, db, 'passw0rd!'),
        throwsA(isA<PasswordErrata>()),
      );
      await archivio.togliPassword(casa, db, 'nuova-password');
      await db.close();
      expect(archivio.protetto(casa), false);
      expect(compareInChiaro(file, 'segretissimo'), true);
      db = archivio.apri(casa);
      expect(await nomiConti(db), hasLength(2));
      await db.close();

      // Eliminando il budget sparisce anche la protezione della copia.
      await archivio.elimina(copia);
      expect(File('${cartella.path}/${copia.file}.chiave').existsSync(), false);
    }, timeout: const Timeout.factor(3));

    test('una protezione rimasta a metà si sistema da sé', () async {
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await db.creaConto('Cassa', TipoConto.contanti);
      await db.close();
      // Protezione scritta ma database ancora in chiaro (app fermata a metà).
      final (p, _) = await ProtezioneBudget.nuova(
        'password',
        memoria: 8192,
        iterazioni: 1,
      );
      archivio.salvaProtezione(casa, p, suffisso: '.nuova');
      archivio.salvaProtezione(casa, p);
      expect(archivio.protetto(casa), false);
      expect(
        Directory(cartella.path)
            .listSync()
            .where((f) => f.path.contains('.chiave')),
        isEmpty,
      );
    });
    test(
      'con un journal non vuoto i file della chiave non si toccano',
      () async {
        final archivio = archivioIn(cartella);
        final casa = await archivio.crea('Casa');
        final db = archivio.apri(casa);
        await db.creaConto('Cassa', TipoConto.contanti);
        await db.close();
        final (p, _) = await ProtezioneBudget.nuova(
          'password',
          memoria: 8192,
          iterazioni: 1,
        );
        final journal = File('${cartella.path}/${casa.file}.sqlite-journal');

        // Database in chiaro, `.nuova` e journal: rekey interrotto durante
        // proteggi. SQLite deve prima annullarlo, la chiave nuova resta.
        archivio.salvaProtezione(casa, p, suffisso: '.nuova');
        journal.writeAsBytesSync([1, 2, 3]);
        expect(archivio.protetto(casa), false);
        expect(
          File('${cartella.path}/${casa.file}.chiave.nuova').existsSync(),
          true,
        );
        // Journal vuoto o sparito: si torna a decidere dal database.
        journal.deleteSync();
        expect(archivio.protetto(casa), false);
        expect(
          File('${cartella.path}/${casa.file}.chiave.nuova').existsSync(),
          false,
        );

        // Database in chiaro con `.chiave` e journal: rekey interrotto durante
        // togliPassword, la chiave resta.
        archivio.salvaProtezione(casa, p);
        journal.writeAsBytesSync([1, 2, 3]);
        expect(archivio.protetto(casa), true);
        journal.deleteSync();
        expect(archivio.protetto(casa), false);
      },
    );
    test('copia cifrata senza chiave: nessun file temporaneo resta', () async {
      final archivio = archivioIn(cartella);
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await db.creaConto('Cassa', TipoConto.contanti);
      final k = await archivio.proteggi(casa, db, 'passw0rd!');
      final momento = await archivio.salvaCopia(casa, db);
      await db.close();
      final riaperto = await archivio.apriConChiave(casa, k);
      addTearDown(riaperto.close);

      await expectLater(
        archivio.ripristinaCopia(casa, riaperto, momento),
        throwsStateError,
      );
      expect(
        cartella.listSync().where((f) => f.path.contains('.ripristino')),
        isEmpty,
      );
    });
  });

  group('Sincronizzazione cifrata', () {
    late Directory tmp;
    late CartellaLocale locale;
    late DatabaseDuckySaving a;
    late DatabaseDuckySaving b;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('sinc_cifrata');
      locale = CartellaLocale(tmp.path);
      a = DatabaseDuckySaving(NativeDatabase.memory());
      b = DatabaseDuckySaving(NativeDatabase.memory());
    });
    tearDown(() async {
      await a.close();
      await b.close();
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        // File ancora aperti (Windows): non è l'oggetto del test.
      }
    });

    test(
      'i file nella cartella sono cifrati e un altro dispositivo li legge',
      () async {
        await caricaDatiEsempio(a);
        await a.creaConto('Conto segretissimo', TipoConto.corrente);
        final (p, chiave) = await ProtezioneBudget.nuova(
          'password-lunga',
          memoria: 8192,
          iterazioni: 1,
        );
        final ca = CartellaCifrata(
          locale,
          cifrario: await Cifrario.da(chiave),
          chiave: chiave,
          protezione: p,
        );
        final ra = RegistroSinc(a);
        final info = await ra.attiva(tmp.path);
        await ra.invia(ca, nomeBudget: 'Casa riservata');
        await ra.scriviRiassunto(ca, forza: true);
        final file = tmp.listSync(recursive: true).whereType<File>().toList();
        expect(
          file.map((f) => f.uri.pathSegments.last),
          containsAll(['budget.json', '${info.dispositivo}.riassunto']),
        );
        expect(compareInChiaro(tmp, 'segretissimo'), false);
        expect(compareInChiaro(tmp, 'Casa riservata'), false);

        // Senza password si vede solo che c'è un budget protetto.
        final condivisi = await RegistroSinc.budgetCondivisi(locale);
        expect(condivisi.single.protetto, true);
        expect(condivisi.single.id, info.budgetId);

        // L'altro dispositivo sblocca con la password e ricostruisce il budget.
        final k = await condivisi.single.protezione!.sblocca('password-lunga');
        final cb = CartellaCifrata(
          locale,
          cifrario: await Cifrario.da(k),
          chiave: k,
          protezione: condivisi.single.protezione!,
        );
        expect(
          await cb.leggi(info.budgetId!, 'budget.json'),
          contains('Casa riservata'),
        );
        final rb = RegistroSinc(b);
        await rb.attiva(tmp.path, budgetId: info.budgetId);
        expect(await rb.ricevi(cb), greaterThan(0));
        expect(await nomiConti(b), await nomiConti(a));

        // Una modifica di B arriva ad A, sempre cifrata.
        await b.creaConto('Conto di B riservato', TipoConto.contanti);
        await rb.invia(cb);
        expect(compareInChiaro(tmp, 'riservato'), false);
        await ra.ricevi(ca);
        expect(await nomiConti(a), contains('Conto di B riservato'));

        // La password cambiata su A arriva a B; una protezione non firmata no.
        final nuova = await p.conPassword(chiave, 'altra-password');
        ca.protezione = nuova;
        await ca.allineaProtezione(info.budgetId!);
        ProtezioneBudget? ricevuta;
        final cb2 = CartellaCifrata(
          locale,
          cifrario: await Cifrario.da(k),
          chiave: k,
          protezione: condivisi.single.protezione!,
          protezioneCambiata: (p) async => ricevuta = p,
        );
        await cb2.allineaProtezione(info.budgetId!);
        expect(ricevuta, nuova);
        expect(await ricevuta!.sblocca('altra-password'), chiave);

        // Ritirato il budget (password tolta altrove), B si ferma.
        await RegistroSinc.ritira(ca, info.budgetId!);
        expect(await locale.elenca(info.budgetId!), ['budget.json']);
        expect(() => rb.ricevi(cb), throwsA(isA<BudgetSostituito>()));
        expect(() => rb.invia(cb), throwsA(isA<BudgetSostituito>()));
        expect(await RegistroSinc.budgetCondivisi(locale), isEmpty);
      },
    );

    test('una riga rovinata non nasconde le successive; quella a metà si '
        'rilegge', () async {
      final (p, chiave) = await ProtezioneBudget.nuova(
        'password-lunga',
        memoria: 8192,
        iterazioni: 1,
      );
      final cartella = CartellaCifrata(
        locale,
        cifrario: await Cifrario.da(chiave),
        chiave: chiave,
        protezione: p,
      );
      await cartella.scrivi('b', 'd.jsonl', 'uno\ndue\ntre\n');
      final righe = (await locale.leggi('b', 'd.jsonl'))!.trim().split('\n');

      await locale.scrivi(
        'b',
        'd.jsonl',
        '${righe[0]}\nrovinata\n${righe[2]}\n',
      );
      expect(await cartella.leggi('b', 'd.jsonl'), 'uno\ntre\n');

      // L'ultima arriva a metà dalla sincronizzazione, poi intera.
      final meta = righe[2].substring(0, righe[2].length ~/ 2);
      await locale.scrivi('b', 'd.jsonl', '${righe[0]}\n${righe[1]}\n$meta');
      expect(await cartella.leggi('b', 'd.jsonl'), 'uno\ndue\n');
      await locale.scrivi('b', 'd.jsonl', righe.map((r) => '$r\n').join());
      expect(await cartella.leggi('b', 'd.jsonl'), 'uno\ndue\ntre\n');
    });

    test('ricomincia dà al budget un id nuovo con tutte le righe', () async {
      await caricaDatiEsempio(a);
      final ra = RegistroSinc(a);
      final prima = await ra.attiva(tmp.path);
      await ra.invia(locale, nomeBudget: 'Casa');
      final vecchio = await ra.ricomincia();
      expect(vecchio, prima.budgetId);
      final dopo = await ra.info();
      expect(dopo.attiva, true);
      expect(dopo.budgetId, isNot(prima.budgetId));
      expect(dopo.dispositivo, isNot(prima.dispositivo));
      await ra.invia(locale, nomeBudget: 'Casa');
      final rb = RegistroSinc(b);
      await rb.attiva(tmp.path, budgetId: dopo.budgetId);
      await rb.ricevi(locale);
      expect(await nomiConti(b), await nomiConti(a));
    });
  });
}
