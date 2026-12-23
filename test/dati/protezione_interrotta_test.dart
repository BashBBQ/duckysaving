// SPDX-License-Identifier: GPL-3.0-or-later
// `togliPassword` interrotto: si copiano i file come li lascerebbe un'app
// chiusa a forza e si controlla che il budget si riapra con la password.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Di primo livello: l'isolate non accetta una funzione che si porta dietro
/// il contesto del test.
DatabaseDuckySaving _apriInBackground(String percorso, String? chiave) =>
    DatabaseDuckySaving(
      NativeDatabase.createInBackground(
        File(percorso),
        setup: (db) => impostaChiave(db, chiave),
      ),
    );

ArchivioBudget _archivio(Directory cartella) => ArchivioBudget(
  cartella,
  apriDatabase: (file, chiave) =>
      _apriInBackground('${cartella.path}/$file.sqlite', chiave),
);

const _righe = 20000;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory cartella, interrotta;
  setUp(() async {
    cartella = await Directory.systemTemp.createTemp('togli');
    interrotta = await Directory.systemTemp.createTemp('togli-interrotta');
  });
  tearDown(() async {
    await cartella.delete(recursive: true);
    await interrotta.delete(recursive: true);
  });

  for (final (caso, primaPagina, ripresaAMeta) in [
    ('prima pagina in chiaro', true, false),
    ('prima pagina cifrata', false, false),
    ('ripresa interrotta a sua volta', true, true),
  ]) {
    test(
      'togliPassword interrotto ($caso): '
      'il budget si riapre con la password',
      () async {
        final archivio = _archivio(cartella);
        final casa = await archivio.crea('Casa');
        final db = archivio.apri(casa);
        final conto = await db.creaConto('Conto', TipoConto.corrente);
        await db.customStatement(
          'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n '
          'WHERE i < $_righe) '
          'INSERT INTO transazioni (id, conto_id, data, importo, nota) '
          "SELECT 't' || i, '$conto', '2026-11-01', -i, hex(randomblob(200)) "
          'FROM n',
        );
        await archivio.proteggi(casa, db, 'password-giusta');

        final file = File('${cartella.path}/${casa.file}.sqlite');
        final cifrato = file.readAsBytesSync();

        // Durante la decifratura si tengono, con un secondo nome, tutti i
        // file tranne il database: il journal resta anche quando SQLite lo
        // elimina alla fine.
        final journal = File('${file.path}-journal');
        final fine = archivio.togliPassword(casa, db, 'password-giusta');
        var finito = false;
        fine.whenComplete(() => finito = true).ignore();
        var preso = false;
        while (!finito && !preso) {
          if (journal.existsSync() && journal.lengthSync() > 0) {
            final nomi = [
              for (final f in cartella.listSync().whereType<File>())
                if (f.path != file.path) f.path,
            ];
            Process.runSync('ln', [...nomi, interrotta.path]);
            preso = File('${interrotta.path}/${casa.file}.sqlite-journal')
                .existsSync();
          }
          await Future<void>.delayed(Duration.zero);
        }
        await fine;
        await db.close();
        expect(preso, true, reason: 'istante non colto: servono più righe');

        // Il database come resta a metà: una parte in chiaro, il resto no.
        final chiaro = file.readAsBytesSync();
        // (rekey ricompatta il file: quello in chiaro è un po' più corto.)
        final (da, a) = primaPagina ? (0, 4096 * 100) : (4096, chiaro.length);
        File('${interrotta.path}/${casa.file}.sqlite').writeAsBytesSync(
          [...cifrato]..setRange(da, a, chiaro.sublist(da, a)),
        );

        if (ripresaAMeta) {
          // Copia già scelta e journal tolto, ma non ancora al suo posto.
          final base = '${interrotta.path}/${casa.file}.sqlite';
          File('$base-cifrato').renameSync('$base-ripristino');
          File('$base-journal').deleteSync();
        }

        final dopo = _archivio(interrotta);
        expect(dopo.protetto(casa), true);
        final k = await dopo.sblocca(casa, 'password-giusta');
        final riaperto = await dopo.apriConChiave(casa, k);
        final r = await riaperto
            .customSelect('SELECT COUNT(*) c, SUM(importo) s FROM transazioni')
            .getSingle();
        expect(r.read<int>('c'), _righe);
        expect(r.read<int>('s'), -_righe * (_righe + 1) ~/ 2);
        final sano = await riaperto
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(sano.data.values.single, 'ok');
        await riaperto.close();
        // Alla riapertura non resta nessun file di servizio.
        await (await dopo.apriConChiave(casa, k)).close();
        expect([
          for (final f in interrotta.listSync())
            if (f.path.contains('.sqlite-')) f.uri.pathSegments.last,
        ], isEmpty);
      },
      // Serve `ln`, per i collegamenti fisici.
      skip: Platform.isWindows,
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}
