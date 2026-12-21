// SPDX-License-Identifier: GPL-3.0-or-later
/// Gli id delle transazioni e delle scadenze preparate dalle ricorrenti:
/// non devono scontrarsi quando la serie riparte, né creare doppioni tra
/// dispositivi.
library;

import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late CartellaLocale cartella;
  late DatabaseDuckySaving a;
  late DatabaseDuckySaving b;
  late RegistroSinc ra;
  late RegistroSinc rb;
  late String conto;
  late String altroConto;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('ricorrenze');
    cartella = CartellaLocale(tmp.path);
    a = DatabaseDuckySaving(NativeDatabase.memory());
    b = DatabaseDuckySaving(NativeDatabase.memory());
    ra = RegistroSinc(a);
    rb = RegistroSinc(b);
    conto = await a.creaConto('Corrente', TipoConto.corrente);
    altroConto = await a.creaConto('Deposito', TipoConto.deposito);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    await tmp.delete(recursive: true);
  });

  Future<void> collega() async {
    final info = await ra.attiva(tmp.path);
    await ra.invia(cartella, nomeBudget: 'Casa');
    await rb.attiva(tmp.path, budgetId: info.budgetId);
    await rb.ricevi(cartella);
  }

  Future<void> allinea() async {
    for (var i = 0; i < 2; i++) {
      await ra.invia(cartella);
      await rb.ricevi(cartella);
      await rb.invia(cartella);
      await ra.ricevi(cartella);
    }
  }

  Future<String> salva({
    String? id,
    required DateTime prossima,
    TipoMovimento tipo = TipoMovimento.uscita,
    bool automatica = true,
  }) => a.salvaRicorrenza(
    id: id,
    tipo: tipo,
    importo: 5000,
    contoId: conto,
    versoContoId: tipo == TipoMovimento.trasferimento ? altroConto : null,
    frequenza: Frequenza.mensile,
    prossima: prossima,
    automatica: automatica,
  );

  Future<List<String>> date(DatabaseDuckySaving db) async => [
    for (final t in await db.select(db.transazioni).get())
      '${t.data.month}/${t.data.day} ${t.importo}',
  ]..sort();

  for (final tipo in [TipoMovimento.uscita, TipoMovimento.trasferimento]) {
    test('spostando la prossima data si continua a generare ($tipo)', () async {
      final id = await salva(prossima: DateTime(2026, 11, 5), tipo: tipo);
      await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
      await salva(id: id, prossima: DateTime(2026, 12, 7), tipo: tipo);
      await a.generaRicorrenti(oggi: DateTime(2026, 12, 11));
      expect(
        await date(a),
        tipo == TipoMovimento.uscita
            ? ['11/5 -5000', '12/7 -5000']
            : ['11/5 -5000', '11/5 5000', '12/7 -5000', '12/7 5000'],
      );
    });
  }

  test('si continua a generare con la vecchia scadenza in attesa', () async {
    final id = await salva(prossima: DateTime(2026, 11, 5), automatica: false);
    await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
    await salva(id: id, prossima: DateTime(2026, 12, 7), automatica: false);
    await a.generaRicorrenti(oggi: DateTime(2026, 12, 11));
    expect(await a.quanteDaConfermare(), 2);
    await a.confermaTutteLeScadenze();
    expect(await date(a), ['11/5 -5000', '12/7 -5000']);
  });

  test('ripartire da una data già inserita non fa doppioni', () async {
    final id = await salva(prossima: DateTime(2026, 11, 5));
    await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
    await salva(id: id, prossima: DateTime(2026, 12, 5));
    await salva(id: id, prossima: DateTime(2026, 11, 5));
    await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
    expect(await date(a), ['11/5 -5000']);
  });

  for (final automatica in [true, false]) {
    test('dopo aver eliminato la vecchia transazione, la nuova arriva '
        'anche all\'altro dispositivo (automatica $automatica)', () async {
      final id = await salva(
        prossima: DateTime(2026, 11, 5),
        automatica: automatica,
      );
      await collega();
      await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
      await a.confermaTutteLeScadenze();
      await allinea();
      final vecchia = (await a.select(a.transazioni).get()).single;
      await a.eliminaTransazione(vecchia.id);
      await salva(
        id: id,
        prossima: DateTime(2026, 12, 7),
        automatica: automatica,
      );
      await a.generaRicorrenti(oggi: DateTime(2026, 12, 11));
      await a.confermaTutteLeScadenze();
      await allinea();
      expect(await date(a), ['12/7 -5000']);
      expect(await date(b), ['12/7 -5000']);
    });
  }

  test('una serie ripartita da confermare non si scontra con la '
      'vecchia confermata', () async {
    final id = await salva(prossima: DateTime(2026, 11, 5), automatica: false);
    await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
    await a.confermaTutteLeScadenze();
    await salva(id: id, prossima: DateTime(2026, 12, 7), automatica: false);
    await a.generaRicorrenti(oggi: DateTime(2026, 12, 11));
    await a.confermaTutteLeScadenze();
    expect(await date(a), ['11/5 -5000', '12/7 -5000']);
  });

  for (final tipo in [TipoMovimento.uscita, TipoMovimento.trasferimento]) {
    test('la stessa scadenza confermata su due dispositivi è una sola '
        '($tipo)', () async {
      await salva(
        prossima: DateTime(2026, 11, 5),
        tipo: tipo,
        automatica: false,
      );
      await a.generaRicorrenti(oggi: DateTime(2026, 11, 10));
      await collega();
      await a.confermaTutteLeScadenze();
      await b.confermaTutteLeScadenze();
      await allinea();
      final attese = tipo == TipoMovimento.uscita
          ? ['11/5 -5000']
          : ['11/5 -5000', '11/5 5000'];
      expect(await date(a), attese);
      expect(await date(b), attese);
    });
  }
}
