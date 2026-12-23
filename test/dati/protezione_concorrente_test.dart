// SPDX-License-Identifier: GPL-3.0-or-later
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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    'la chiave non si perde se si chiede protetto() durante proteggi()',
    () async {
      final cartella = await Directory.systemTemp.createTemp('proteggi');
      addTearDown(() => cartella.delete(recursive: true));
      final archivio = ArchivioBudget(
        cartella,
        apriDatabase: (file, chiave) =>
            _apriInBackground('${cartella.path}/$file.sqlite', chiave),
      );
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      final conto = await db.creaConto('Conto', TipoConto.corrente);
      await db.customStatement(
        'WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n '
        'WHERE i < 15000) '
        'INSERT INTO transazioni (id, conto_id, data, importo) '
        "SELECT 't' || i, '$conto', '2026-11-' || printf('%02d', i % 28 + 1), "
        '-i FROM n',
      );
      final nuova = File('${cartella.path}/${casa.file}.chiave.nuova');
      final fine = archivio.proteggi(casa, db, 'password-giusta');
      var chiamato = false;
      while (!chiamato) {
        if (nuova.existsSync()) {
          // Qualcuno (la schermata) chiede se il budget è protetto, mentre il
          // database è ancora in chiaro.
          archivio.protetto(casa);
          chiamato = true;
        } else {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
      }
      final chiave = await fine;
      await db.close();

      expect(archivio.protetto(casa), true);
      final k = await archivio.sblocca(casa, 'password-giusta');
      expect(k, chiave);
      final riaperto = await archivio.apriConChiave(casa, k);
      addTearDown(riaperto.close);
      final n = await riaperto
          .customSelect('SELECT COUNT(*) c FROM transazioni')
          .getSingle();
      expect(n.read<int>('c'), 15000);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
