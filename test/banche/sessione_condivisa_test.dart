// SPDX-License-Identifier: GPL-3.0-or-later
// Sessione della banca condivisa tra i dispositivi (DECISIONI.md, voce 74).
import 'dart:convert';
import 'dart:io';

import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/banche/sessione_condivisa.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late CartellaLocale locale;
  final adesso = DateTime(2026, 12, 17, 10);
  final fra30 = adesso.add(const Duration(days: 30));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('sessione_condivisa');
    locale = CartellaLocale(tmp.path);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  SessioneCondivisa su(CartellaSinc c, String dispositivo) => SessioneCondivisa(
    cartella: c,
    budget: 'b1',
    dispositivo: dispositivo,
    adesso: () => adesso,
  );

  Future<CartellaCifrata> cifrata(String password) async {
    final (p, chiave) = await ProtezioneBudget.nuova(
      password,
      memoria: 8192,
      iterazioni: 1,
    );
    return CartellaCifrata(
      locale,
      cifrario: await Cifrario.da(chiave),
      chiave: chiave,
      protezione: p,
    );
  }

  Future<void> pubblica(
    SessioneCondivisa c,
    String sessione, {
    required DateTime creata,
    DateTime? scadenza,
  }) => c.pubblica(
    'h1',
    (sessione: sessione, uid: 'u-$sessione'),
    banca: 'ING',
    scadenza: scadenza ?? fra30,
    creata: creata,
  );

  Future<int> fileBanca() async =>
      (await locale.elenca('b1')).where((f) => f.endsWith('.banca')).length;

  test('opzione spenta: nessun file, nessuna adozione', () async {
    final a = su(locale, 'A');
    expect(await a.attiva(), false);
    await pubblica(a, 's1', creata: adesso);
    expect(await locale.elenca('b1'), isEmpty);
    expect(await a.adotta(SegretiBanca(PortachiaviMemoria()), 'h1'), false);
  });

  test('budget senza password: in chiaro solo con l\'opzione accesa', () async {
    final a = su(locale, 'A');
    final pa = SegretiBanca(PortachiaviMemoria());
    await pa.salvaSessione('h1', (sessione: 's1', uid: 'u1'), creata: adesso);
    await a.accendi(pa, [(id: 'h1', banca: 'ING', scadenza: fra30)]);
    expect(await a.attiva(), true);
    expect(await locale.leggi('b1', 'A.banca'), contains('"sessione":"s1"'));
  });

  test(
    'budget con password: file cifrato, illeggibile con altra chiave',
    () async {
      final ca = await cifrata('password-lunga');
      final a = su(ca, 'A');
      final pa = SegretiBanca(PortachiaviMemoria());
      await pa.salvaSessione('h1', (
        sessione: 'segretissima',
        uid: 'u1',
      ), creata: adesso);
      await a.accendi(pa, [(id: 'h1', banca: 'ING', scadenza: fra30)]);
      for (final f in await locale.elenca('b1')) {
        expect(await locale.leggi('b1', f), isNot(contains('segretissima')));
      }
      // Un altro dispositivo con la stessa chiave legge e adotta.
      final pb = SegretiBanca(PortachiaviMemoria());
      expect(await su(ca, 'B').adotta(pb, 'h1'), true);
      expect((await pb.sessione('h1'))?.sessione, 'segretissima');
      // Con un'altra chiave il file non si legge.
      final altra = await cifrata('altra-password');
      expect(
        await su(altra, 'C').adotta(SegretiBanca(PortachiaviMemoria()), 'h1'),
        false,
      );
    },
  );

  test('vince la sessione più recente; la scaduta si ignora', () async {
    final a = su(locale, 'A'), b = su(locale, 'B'), c = su(locale, 'C');
    await a.accendi(SegretiBanca(PortachiaviMemoria()), const []);
    await pubblica(
      a,
      'vecchia',
      creata: adesso.subtract(const Duration(days: 2)),
    );
    await pubblica(
      b,
      'nuova',
      creata: adesso.subtract(const Duration(days: 1)),
    );
    await pubblica(
      su(locale, 'D'),
      'scaduta',
      creata: adesso,
      scadenza: adesso.subtract(const Duration(minutes: 1)),
    );
    final pc = SegretiBanca(PortachiaviMemoria());
    expect(await c.adotta(pc, 'h1'), true);
    expect((await pc.sessione('h1'))?.sessione, 'nuova');
    // Già aggiornata: nessun cambiamento.
    expect(await c.adotta(pc, 'h1'), false);
    // Una sessione locale più recente non si sostituisce.
    final pa = SegretiBanca(PortachiaviMemoria());
    await pa.salvaSessione('h1', (sessione: 'mia', uid: 'um'), creata: adesso);
    expect(await a.adotta(pa, 'h1'), false);
    expect((await pa.sessione('h1'))?.sessione, 'mia');
  });

  test(
    'due dispositivi rinnovano insieme: vale l\'ultimo per creata',
    () async {
      final a = su(locale, 'A'), b = su(locale, 'B');
      await a.accendi(SegretiBanca(PortachiaviMemoria()), const []);
      await pubblica(a, 'da-a', creata: adesso);
      await pubblica(b, 'da-b', creata: adesso.add(const Duration(seconds: 5)));
      final pa = SegretiBanca(PortachiaviMemoria());
      await pa.salvaSessione('h1', (
        sessione: 'da-a',
        uid: 'u-da-a',
      ), creata: adesso);
      expect(await a.adotta(pa, 'h1'), true);
      expect((await pa.sessione('h1'))?.sessione, 'da-b');
    },
  );

  test(
    'scollegare toglie il conto dal file; spegnere cancella tutto',
    () async {
      final a = su(locale, 'A'), b = su(locale, 'B');
      await a.accendi(SegretiBanca(PortachiaviMemoria()), const []);
      await pubblica(a, 's1', creata: adesso);
      await pubblica(b, 's2', creata: adesso);
      expect(await fileBanca(), 3); // marcatore e due file
      await a.rimuovi('h1');
      expect(await locale.leggi('b1', 'A.banca'), isNull);
      await a.spegni();
      expect(await fileBanca(), 0);
      expect(await b.attiva(), false);
      expect(await b.adotta(SegretiBanca(PortachiaviMemoria()), 'h1'), false);
    },
  );

  test('file rovinato o scritto a metà: come se mancasse', () async {
    final a = su(locale, 'A');
    await a.accendi(SegretiBanca(PortachiaviMemoria()), const []);
    await locale.scrivi('b1', 'B.banca', '{"conti":');
    expect(await a.adotta(SegretiBanca(PortachiaviMemoria()), 'h1'), false);
  });

  test('il file contiene un solo JSON con i campi attesi', () async {
    final a = su(locale, 'A');
    await a.accendi(SegretiBanca(PortachiaviMemoria()), const []);
    await pubblica(a, 's1', creata: adesso);
    final j = jsonDecode((await locale.leggi('b1', 'A.banca'))!) as Map;
    expect((j['conti'] as Map)['h1'], containsPair('banca', 'ING'));
  });
}
