// SPDX-License-Identifier: GPL-3.0-or-later
// Testi scritti fuori dalle schermate: seguono la lingua dell'app.
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:duckysaving/dati/registro_errori.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/ui/banche/aggiorna_banche.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart' show segretiBanca;
import 'package:flutter_test/flutter_test.dart';

import 'archivio_budget_test.dart' show archivioIn;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory cartella;

  setUp(() async {
    cartella = await Directory.systemTemp.createTemp('testi_lingua');
    Lingua.codice = 'en';
  });
  tearDown(() async {
    Lingua.codice = 'it';
    await cartella.delete(recursive: true);
  });

  test('backup non riuscito', () {
    expect(
      messaggioBackupFallito('database or disk is full'),
      contains('disk is full'),
    );
    expect(
      messaggioBackupFallito('guasto'),
      allOf(startsWith("Today's backup failed"), endsWith('Error: guasto')),
    );
  });

  test('budget condiviso protetto, nell\'elenco', () async {
    final (p, chiave) = await ProtezioneBudget.nuova(
      'password-lunga',
      memoria: 8192,
      iterazioni: 1,
    );
    final locale = CartellaLocale(cartella.path);
    await CartellaCifrata(
      locale,
      cifrario: await Cifrario.da(chiave),
      chiave: chiave,
      protezione: p,
    ).scrivi('b', 'budget.json', '{"id":"b","nome":"Casa"}');
    expect(
      (await RegistroSinc.budgetCondivisi(locale)).single.nome,
      'Password-protected budget',
    );
  });

  test('budget aperto da un backup', () async {
    final archivio = archivioIn(cartella);
    final casa = await archivio.crea('Home');
    final db = archivio.apri(casa);
    addTearDown(db.close);
    await db.creaConto('Cash', TipoConto.contanti);
    final giorno = DateTime(2026, 11, 20);
    await archivio.backup(casa, db, oggi: giorno);
    expect(
      (await archivio.ripristinaBackup(casa, giorno)).nome,
      'Home (backup of 11/20/2026)',
    );
    expect(
      (await archivio.ripristinaBackup(casa, giorno)).nome,
      'Home (backup of 11/20/2026, 2)',
    );
  });

  test('chiusura di un conto e movimenti senza nome', () async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final a = await db.creaConto('A', TipoConto.corrente);
    final b = await db.creaConto('B', TipoConto.corrente);
    final oggi = DateTime(2026, 12, 7);
    await db
        .into(db.transazioni)
        .insert(
          TransazioniCompanion.insert(
            id: 't1',
            contoId: a,
            data: oggi,
            importo: 500,
          ),
        );
    await db.chiudiConto(a, trasferisciA: b, data: oggi);
    expect(
      {
        for (final t in await db.select(db.transazioni).get())
          if (t.trasferimentoId != null) t.nota,
      },
      {'Account closure'},
    );
    expect(
      {for (final m in await db.movimentiInAttesaBanca(a, oggi: oggi)) m.nome},
      {'transfer', 'no name'},
    );
  });

  test('movimento in sospeso senza nome: tradotto quando si mostra', () {
    final sospesi = inSospesoDaJson([
      {
        'status': 'PDNG',
        'transaction_amount': {'amount': '1.00', 'currency': 'EUR'},
        'credit_debit_indicator': 'DBIT',
      },
    ]);
    String riga(String lingua) =>
        testoInSospeso(lookupAppLocalizations(Locale(lingua)), sospesi).single;
    expect(riga('it'), contains('senza nome'));
    expect(riga('en'), contains('no name'));
  });

  test('banca senza credenziali', () async {
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    await expectLater(
      clientBanca(),
      throwsA(
        isA<ErroreBanca>().having(
          (e) => e.messaggio,
          'messaggio',
          contains('First enter the Application ID'),
        ),
      ),
    );
  });
}
