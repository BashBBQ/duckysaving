// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

/// Le colonne-giorno nella sincronizzazione: le righe nel formato vecchio
/// (`2027-01-01T00:00:00.000 +01:00`), da un dispositivo non aggiornato, da
/// un registro o da un riassunto di prima dello schema 20, si salvano come
/// `AAAA-MM-GG`. Il file si lancia anche con `TZ` diversi.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const vecchio = '2027-01-01T00:00:00.000 +01:00';
  late Directory tmp;
  late CartellaLocale cartella;
  late DatabaseDuckySaving a;
  late DatabaseDuckySaving b;
  late RegistroSinc ra;
  late RegistroSinc rb;
  late String conto;

  Future<void> allinea() async {
    for (var i = 0; i < 2; i++) {
      await ra.ricevi(cartella);
      await ra.invia(cartella, nomeBudget: 'Casa');
      await rb.ricevi(cartella);
      await rb.invia(cartella);
    }
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sinc_giorni');
    cartella = CartellaLocale(tmp.path);
    a = DatabaseDuckySaving(NativeDatabase.memory());
    b = DatabaseDuckySaving(NativeDatabase.memory());
    ra = RegistroSinc(a);
    rb = RegistroSinc(b);
    conto = await a.creaConto('Conto', TipoConto.corrente);
    final info = await ra.attiva(tmp.path);
    await ra.invia(cartella, nomeBudget: 'Casa');
    await rb.attiva(tmp.path, budgetId: info.budgetId);
    await allinea();
  });

  tearDown(() async {
    await a.close();
    await b.close();
    await tmp.delete(recursive: true);
  });

  Future<String> testo(DatabaseDuckySaving db, String id) async =>
      (await db
              .customSelect(
                'SELECT data FROM transazioni WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .read<String>('data');

  /// Una transazione scritta da un dispositivo non aggiornato: la riga
  /// intera, con la data nel formato vecchio, entra nel registro di [a].
  Future<void> rigaVecchia(String id) => a.customStatement(
    'INSERT INTO transazioni (id, conto_id, data, importo) '
    'VALUES (?, ?, ?, -100)',
    [id, conto, vecchio],
  );

  test('riga intera nel formato vecchio: arriva come giorno', () async {
    await rigaVecchia('t1');
    await allinea();
    expect(await testo(b, 't1'), '2027-01-01');
    final t = await (b.select(
      b.transazioni,
    )..where((x) => x.id.equals('t1'))).getSingle();
    expect(t.data, DateTime(2027, 1, 1));
  });

  test('modifica di un solo campo nel formato vecchio', () async {
    final id = await a.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 30),
      importo: -100,
    );
    await allinea();
    expect(await testo(b, id), '2026-12-30');
    await a.customStatement('UPDATE transazioni SET data = ? WHERE id = ?', [
      vecchio,
      id,
    ]);
    await allinea();
    expect(await testo(b, id), '2027-01-01');
  });

  test('riassunto con righe nel formato vecchio', () async {
    await rigaVecchia('t1');
    await ra.invia(cartella);
    expect(await ra.scriviRiassunto(cartella, forza: true), isTrue);
    final c = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(c.close);
    final rc = RegistroSinc(c);
    await rc.attiva(tmp.path, budgetId: (await ra.info()).budgetId);
    await rc.ricevi(cartella);
    expect(await testo(c, 't1'), '2027-01-01');
  });

  test('modifica arrivata prima della riga: riapplicata come giorno', () async {
    final id = await a.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 30),
      importo: -100,
    );
    // La chiave come la scrivono i trigger.
    final chiave =
        (await a
                .customSelect(
                  "SELECT chiave FROM sinc_registro WHERE tabella = 'transazioni' "
                  'AND colonna IS NULL',
                )
                .getSingle())
            .read<String>('chiave');
    // Una modifica alla data, da un terzo dispositivo non aggiornato, che
    // [b] ha già letto prima che arrivi la riga.
    await b.customStatement(
      'INSERT INTO sinc_registro '
      '(dispositivo, numero, ora, tabella, chiave, colonna, valore) '
      "VALUES ('vecchio', 1, 9e15, 'transazioni', ?, 'data', ?)",
      [chiave, '"$vecchio"'],
    );
    await allinea();
    expect(await testo(b, id), '2027-01-01');
  });

  test(
    'i trigger scrivono AAAA-MM-GG; un dispositivo vecchio lo legge',
    () async {
      final id = await b.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2027, 1, 1),
        importo: -100,
      );
      final riga =
          (await b
                  .customSelect(
                    "SELECT valore FROM sinc_registro WHERE tabella = 'transazioni' "
                    'AND colonna IS NULL ORDER BY n DESC LIMIT 1',
                  )
                  .getSingle())
              .read<String>('valore');
      expect(riga, contains('"data":"2027-01-01"'));
      // Lettura come nella versione 19 (colonna DateTime di Drift): nessun
      // errore e lo stesso giorno, in UTC.
      expect(DateTime.parse('2027-01-01'), DateTime(2027, 1, 1));
      final letta =
          (await b
                  .customSelect(
                    'SELECT data FROM transazioni WHERE id = ?',
                    variables: [Variable(id)],
                  )
                  .getSingle())
              .read<DateTime>('data');
      expect([letta.year, letta.month, letta.day], [2027, 1, 1]);
    },
  );

  test(
    'due dispositivi nuovi: stesso testo e stesso giorno in ogni fuso',
    () async {
      final id = await a.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2027, 1, 1),
        importo: -100,
      );
      await allinea();
      // Il testo che viaggia non dipende dal fuso di chi scrive: chi legge in
      // un altro fuso ottiene lo stesso giorno.
      expect(await testo(a, id), '2027-01-01');
      expect(await testo(b, id), '2027-01-01');
      final t = await (b.select(
        b.transazioni,
      )..where((x) => x.id.equals(id))).getSingle();
      expect(t.data, DateTime(2027, 1, 1));
    },
  );

  group('giorno non valido', () {
    Future<String> spesa(String nome) => a.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 1),
      importo: -100,
      beneficiario: nome,
    );

    /// Il file `.jsonl` di [a], da riscrivere con le righe cambiate.
    Future<(File, List<Map<String, Object?>>)> fileDiA() async {
      await ra.invia(cartella);
      final info = await ra.info();
      final file = File(
        '${tmp.path}/${info.budgetId}/${info.dispositivo}.jsonl',
      );
      return (
        file,
        [
          for (final r in const LineSplitter().convert(
            await file.readAsString(),
          ))
            jsonDecode(r) as Map<String, Object?>,
        ],
      );
    }

    Future<void> scrivi(File file, List<Map<String, Object?>> righe) =>
        file.writeAsString('${righe.map(jsonEncode).join('\n')}\n');

    Map<String, Object?> rigaDi(
      List<Map<String, Object?>> righe,
      String nome,
    ) => righe.firstWhere((r) => jsonEncode(r['v']).contains('"$nome"'));

    Future<void> controlla(List<Map<String, Object?>> righe) async {
      final info = await ra.info();
      final letti = await b
          .customSelect(
            'SELECT ultimo FROM sinc_letti WHERE dispositivo = ?',
            variables: [Variable.withString(info.dispositivo!)],
          )
          .getSingle();
      expect(letti.read<int>('ultimo'), righe.last['n']);
      // La tabella si legge ancora per intero.
      expect(await b.select(b.transazioni).get(), isNotNull);
    }

    Future<List<String?>> nomiB() async => [
      for (final t in await b.select(b.transazioni).get()) t.beneficiario,
    ];

    test('riga intera con data «x»: saltata, le altre si applicano', () async {
      await spesa('uno');
      await spesa('due');
      await spesa('tre');
      final (file, righe) = await fileDiA();
      (rigaDi(righe, 'due')['v'] as Map)['data'] = 'x';
      await scrivi(file, righe);

      await rb.ricevi(cartella);

      expect(await nomiB(), unorderedEquals(['uno', 'tre']));
      await controlla(righe);
    });

    test('modifica di un campo con data «x»: saltata, le altre no', () async {
      final id = await spesa('uno');
      await spesa('due');
      final (file, righe) = await fileDiA();
      final base = rigaDi(righe, 'uno');
      righe.add({
        'n': (righe.last['n'] as int) + 1,
        'ora': 9000000000000000,
        't': 'transazioni',
        'k': base['k'],
        'c': 'data',
        'v': 'x',
      });
      righe.add({
        'n': (righe.last['n'] as int) + 1,
        'ora': 9000000000000001,
        't': 'transazioni',
        'k': base['k'],
        'c': 'importo',
        'v': -555,
      });
      await scrivi(file, righe);

      await rb.ricevi(cartella);

      final t = await (b.select(
        b.transazioni,
      )..where((x) => x.id.equals(id))).getSingle();
      expect(t.data, DateTime(2026, 12, 1));
      expect(t.importo, -555);
      expect(await nomiB(), unorderedEquals(['uno', 'due']));
      await controlla(righe);
    });

    test('modifica con data «x» riapplicata dopo la riga: saltata', () async {
      await spesa('uno');
      final (file, righe) = await fileDiA();
      final base = rigaDi(righe, 'uno');
      // Già nel registro di [b] prima che arrivi la riga.
      await b.customStatement(
        'INSERT INTO sinc_registro '
        '(dispositivo, numero, ora, tabella, chiave, colonna, valore) '
        "VALUES ('vecchio', 1, 9e15, 'transazioni', ?, 'data', '\"x\"')",
        [jsonEncode(base['k'])],
      );
      await scrivi(file, righe);

      await rb.ricevi(cartella);

      // La riga non entra: nessun giorno rovinato nella tabella.
      expect(await nomiB(), isEmpty);
      await controlla(righe);
    });

    test('riga intera con «v» di forma sbagliata: saltata', () async {
      await spesa('uno');
      await spesa('due');
      final (file, righe) = await fileDiA();
      rigaDi(righe, 'due')['v'] = [1];
      await scrivi(file, righe);

      await rb.ricevi(cartella);

      expect(await nomiB(), ['uno']);
      await controlla(righe);
    });
  });
}
