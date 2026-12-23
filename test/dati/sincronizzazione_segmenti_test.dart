// SPDX-License-Identifier: GPL-3.0-or-later
// Registro diviso in segmenti (DECISIONI.md, voce 78, proposta A).
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/protezione.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sincronizzazione_test.dart' show contenuto;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late _Spia cartella;
  late DatabaseDuckySaving a;
  late DatabaseDuckySaving b;
  late RegistroSinc ra;
  late RegistroSinc rb;
  late String io;
  late String budget;
  late Directory sotto;

  RegistroSinc registro(DatabaseDuckySaving db) =>
      RegistroSinc(db)..sogliaSegmento = 1;

  Future<DatabaseDuckySaving> nuovoDispositivo() async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    await registro(db).attiva(tmp.path, budgetId: budget);
    return db;
  }

  /// Con la soglia a un byte ogni invio apre un segmento.
  Future<void> modifica(String nome) async {
    await a.creaGruppo(nome);
    await ra.invia(cartella);
  }

  /// I file del registro di A, dal più vecchio.
  List<String> segmenti() {
    int inizio(String n) => int.tryParse(n.split('.')[1]) ?? 0;
    return [
      for (final f in sotto.listSync())
        if (f.uri.pathSegments.last case final n
            when n.startsWith(io) && n.endsWith('.jsonl'))
          n,
    ]..sort((x, y) => inizio(x).compareTo(inizio(y)));
  }

  File file(String nome) => File('${sotto.path}/$nome');

  Future<Object?> letto(DatabaseDuckySaving db, String chiave) async =>
      (await db
              .customSelect(
                'SELECT ultimo FROM sinc_letti WHERE dispositivo = ?',
                variables: [Variable.withString(chiave)],
              )
              .getSingleOrNull())
          ?.data['ultimo'];

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('segmenti');
    cartella = _Spia(CartellaLocale(tmp.path));
    a = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(a.close);
    ra = registro(a);
    await caricaDatiEsempio(a);
    final info = await ra.attiva(tmp.path);
    io = info.dispositivo!;
    budget = info.budgetId!;
    sotto = Directory('${tmp.path}/$budget');
    await ra.invia(cartella);
    b = await nuovoDispositivo();
    rb = registro(b);
  });

  tearDown(() => tmp.delete(recursive: true));

  test('sotto la soglia si resta nello stesso file', () async {
    ra.sogliaSegmento = 1 << 30;
    await modifica('Uno');
    expect(segmenti(), ['$io.jsonl']);
  });

  test('sopra la soglia si apre un segmento e il vecchio non cambia', () async {
    final prima = file('$io.jsonl').readAsStringSync();
    await modifica('Uno');
    await modifica('Due');
    expect(segmenti(), hasLength(3));
    expect(file('$io.jsonl').readAsStringSync(), prima);
    // Il nome dice da dove si riparte: l'ultima modifica del file prima.
    final ultima = jsonDecode(const LineSplitter().convert(prima).last) as Map;
    expect(segmenti()[1], '$io.${ultima['n']}.jsonl');
    expect(await ra.invia(cartella), 0);

    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
    expect(await rb.ricevi(cartella), 0);
  });

  test('i segmenti chiusi già letti non si rileggono al riavvio', () async {
    await modifica('Uno');
    await modifica('Due');
    await rb.ricevi(cartella);
    await modifica('Tre');
    cartella.lette.clear();
    await registro(b).ricevi(cartella);
    expect(cartella.lette.where((n) => n.endsWith('.jsonl')), [
      segmenti().last,
    ]);
    expect(await contenuto(b), await contenuto(a));
  });

  test('cambio di segmento interrotto: si riprova senza perdite', () async {
    // Il segmento nuovo è scritto, ma l'app si ferma prima di segnarlo.
    await a.creaGruppo('Uno');
    cartella.guasto = '$io.json';
    await expectLater(ra.invia(cartella), throwsA(isA<FileSystemException>()));
    cartella.guasto = null;
    expect(segmenti(), hasLength(2));
    await rb.ricevi(cartella);

    await a.creaGruppo('Due');
    await registro(a).invia(cartella);
    expect(segmenti(), hasLength(2));
    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
  });

  test('un segmento che arriva dopo gli altri si legge comunque', () async {
    await modifica('Uno');
    await modifica('Due');
    final manca = segmenti()[1];
    cartella.nascosti.add(manca);
    await rb.ricevi(cartella);
    expect(
      (await b.select(b.gruppiCategorie).get()).map((g) => g.nome),
      isNot(contains('Uno')),
    );
    // Con un buco il riassunto farebbe credere letto ciò che manca, anche
    // dopo un riavvio.
    rb = registro(b);
    expect(await rb.scriviRiassunto(cartella, forza: true), isFalse);

    cartella.nascosti.clear();
    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
    expect(await rb.scriviRiassunto(cartella, forza: true), isTrue);
  });

  test('un segmento chiuso arrivato a metà si finisce di leggere', () async {
    ra.sogliaSegmento = 1 << 30;
    await modifica('Uno');
    await modifica('Due');
    ra.sogliaSegmento = 1;
    await modifica('Tre');
    final intero = file('$io.jsonl').readAsStringSync();
    file('$io.jsonl')
        .writeAsStringSync(intero.substring(0, intero.length - 300));
    await rb.ricevi(cartella);
    expect(await rb.scriviRiassunto(cartella, forza: true), isFalse);
    file('$io.jsonl').writeAsStringSync(intero);
    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
  });

  test('segmenti cancellati dalla cartella si riscrivono', () async {
    await modifica('Uno');
    await modifica('Due');
    final prima = {for (final n in segmenti()) n: file(n).readAsStringSync()};
    file(segmenti()[1]).deleteSync();
    await modifica('Tre');
    for (final MapEntry(:key, :value) in prima.entries) {
      expect(file(key).readAsStringSync(), value, reason: key);
    }

    // Cartella svuotata: torna tutto, anche senza modifiche nuove.
    final tutti = segmenti();
    for (final n in tutti) {
      file(n).deleteSync();
    }
    await ra.invia(cartella);
    expect(segmenti(), tutti);
    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
  });

  test('un dispositivo nuovo parte dal riassunto e poi dai segmenti', () async {
    await modifica('Uno');
    await modifica('Due');
    await ra.scriviRiassunto(cartella, forza: true);
    await modifica('Tre');
    cartella.lette.clear();
    await rb.ricevi(cartella);
    expect(cartella.lette.where((n) => n.endsWith('.jsonl')), [
      segmenti().last,
    ]);
    expect(await contenuto(b), await contenuto(a));
  });

  test('i segmenti funzionano anche in un budget protetto', () async {
    final (p, chiave) = await ProtezioneBudget.nuova(
      'password-lunga',
      memoria: 8192,
      iterazioni: 1,
    );
    Future<CartellaCifrata> cifrata() async => CartellaCifrata(
      cartella,
      cifrario: await Cifrario.da(chiave),
      chiave: chiave,
      protezione: p,
    );
    for (final n in segmenti()) {
      file(n).deleteSync();
    }
    final ca = await cifrata();
    await ra.invia(ca);
    await a.creaGruppo('Segreto');
    await ra.invia(ca);
    await a.creaGruppo('Altro segreto');
    await ra.invia(ca);
    expect(segmenti(), hasLength(3));
    for (final n in segmenti()) {
      expect(file(n).readAsStringSync(), isNot(contains('egreto')));
    }
    await rb.ricevi(await cifrata());
    expect(await contenuto(b), await contenuto(a));
  });

  test('una versione vecchia legge i segmenti come altri dispositivi, poi si '
      'aggiorna', () async {
    await modifica('Uno');
    await modifica('Due');
    // Le versioni fino alla 0.1.30 prendono il dispositivo dal nome del file:
    // «-» al posto del punto fa fare lo stesso anche a questa.
    await rb.ricevi(_ComeVecchia(cartella));
    expect(await contenuto(b), await contenuto(a));

    // Dopo l'aggiornamento i nomi salvati sono quelli dei file.
    await b.customStatement(
      "UPDATE sinc_letti SET dispositivo = replace(dispositivo, '$io-', "
      "'$io.')",
    );
    await b.customStatement(
      "UPDATE sinc_registro SET dispositivo = replace(dispositivo, '$io-', "
      "'$io.')",
    );
    expect(await letto(b, segmenti().last.replaceAll('.jsonl', '')), isNotNull);
    rb = registro(b);
    expect(await rb.ricevi(cartella), 0);
    await modifica('Tre');
    expect(await rb.ricevi(cartella), greaterThan(0));
    expect(await contenuto(b), await contenuto(a));

    // Anche il suo riassunto resta buono.
    expect(await rb.scriviRiassunto(cartella, forza: true), isTrue);
    await modifica('Quattro');
    final c = await nuovoDispositivo();
    await registro(c).ricevi(cartella);
    expect(await contenuto(c), await contenuto(a));
  });
}

/// Passa tutto a un'altra cartella: ricorda i file letti e può nasconderne o
/// rifiutare la scrittura di uno.
class _Spia implements CartellaSinc {
  _Spia(this.interna);

  final CartellaSinc interna;
  final lette = <String>[];
  final nascosti = <String>{};
  String? guasto;

  @override
  String get descrizione => interna.descrizione;

  @override
  Future<List<String>> budget() => interna.budget();

  @override
  Future<List<String>> elenca(String budget) async => [
    for (final n in await interna.elenca(budget))
      if (!nascosti.contains(n)) n,
  ];

  @override
  Future<String?> leggi(String budget, String nome) {
    lette.add(nome);
    return interna.leggi(budget, nome);
  }

  @override
  Future<void> scrivi(String budget, String nome, String contenuto) async {
    if (nome == guasto) throw const FileSystemException('interrotto');
    await interna.scrivi(budget, nome, contenuto);
  }

  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) =>
      interna.aggiungi(budget, nome, contenuto);

  @override
  Future<int?> dimensione(String budget, String nome) =>
      interna.dimensione(budget, nome);

  @override
  Future<void> elimina(String budget, String nome) =>
      interna.elimina(budget, nome);
}

/// Mostra `<dispositivo>.<k>.jsonl` come `<dispositivo>-<k>.jsonl`.
class _ComeVecchia extends _Spia {
  _ComeVecchia(super.interna);

  @override
  Future<List<String>> elenca(String budget) async => [
    for (final n in await super.elenca(budget))
      n.replaceFirstMapped(RegExp(r'\.(\d+)\.jsonl$'), (m) => '-${m[1]}.jsonl'),
  ];

  @override
  Future<String?> leggi(String budget, String nome) => super.leggi(
    budget,
    nome.replaceFirstMapped(
      RegExp(r'-(\d+)\.jsonl$'),
      (m) => nome.length > 42 ? '.${m[1]}.jsonl' : m[0]!,
    ),
  );
}
