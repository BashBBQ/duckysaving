// SPDX-License-Identifier: GPL-3.0-or-later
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
}
