// SPDX-License-Identifier: GPL-3.0-or-later
// Il sincronizzatore con una cartella che si guasta e poi torna: l'errore si
// mostra, i dati non si perdono e il giro dopo recupera.
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cartella locale che può andare "giù" come la rete.
class _Instabile implements CartellaSinc {
  _Instabile(this._dentro);
  final CartellaSinc _dentro;
  Object? guasto;

  /// Quante cancellazioni riescono prima del guasto; `null` = tutte.
  int? eliminaPrimaDelGuasto;
  int chiamate = 0;

  Future<T> _passa<T>(Future<T> Function() f) async {
    chiamate++;
    final g = guasto;
    if (g != null) throw g;
    return f();
  }

  @override
  String get descrizione => _dentro.descrizione;
  @override
  Future<String?> leggi(String b, String n) =>
      _passa(() => _dentro.leggi(b, n));
  @override
  Future<void> scrivi(String b, String n, String c) =>
      _passa(() => _dentro.scrivi(b, n, c));
  @override
  Future<void> aggiungi(String b, String n, String c) =>
      _passa(() => _dentro.aggiungi(b, n, c));
  @override
  Future<int?> dimensione(String b, String n) =>
      _passa(() => _dentro.dimensione(b, n));
  @override
  Future<void> elimina(String b, String n) => _passa(() {
    final restano = eliminaPrimaDelGuasto;
    if (restano == 0) throw const SocketException('rete caduta');
    if (restano != null) eliminaPrimaDelGuasto = restano - 1;
    return _dentro.elimina(b, n);
  });
  @override
  Future<List<String>> elenca(String b) => _passa(() => _dentro.elenca(b));
  @override
  Future<List<String>> budget() => _passa(() => _dentro.budget());
}

Future<List<Object?>> _importi(DatabaseDuckySaving db) async => [
  for (final r
      in await db
          .customSelect('SELECT importo FROM transazioni ORDER BY id')
          .get())
    r.read<int>('importo'),
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late _Instabile cartella;
  late DatabaseDuckySaving a;
  late DatabaseDuckySaving b;
  late IdEsempio id;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sinc_rete');
    cartella = _Instabile(CartellaLocale(tmp.path));
    a = DatabaseDuckySaving(NativeDatabase.memory());
    b = DatabaseDuckySaving(NativeDatabase.memory());
    id = await caricaDatiEsempio(a);
    final info = await RegistroSinc(a).attiva(tmp.path);
    await RegistroSinc(a).invia(cartella, nomeBudget: 'Casa');
    await RegistroSinc(b).attiva(tmp.path, budgetId: info.budgetId);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    await tmp.delete(recursive: true);
  });

  Sincronizzatore sinc(DatabaseDuckySaving db) => Sincronizzatore(
    db,
    cartella: cartella,
    nomeBudget: 'Casa',
    intervallo: const Duration(hours: 1),
    attesaDopoModifica: const Duration(hours: 1),
  );

  Future<void> spesa(DatabaseDuckySaving db, int centesimi) =>
      db.aggiungiTransazione(
        contoId: id.conti['Contanti']!,
        data: DateTime(2026, 11, 20),
        importo: centesimi,
        categoriaId: id.categorie['Spesa alimentare']!,
        beneficiario: 'Mercato',
      );

  test(
    'rete assente: lo stato mostra l\'errore, poi il giro dopo recupera',
    () async {
      final s = sinc(a);
      await s.avvia();
      addTearDown(s.chiudi);
      expect(s.stato.errore, isNull);
      expect(s.stato.ultima, isNotNull);

      await spesa(a, -1234);
      cartella.guasto = ErroreDropbox(
        'Dropbox non è raggiungibile: controlla la rete.',
      );
      final esito = await s.sincronizza();
      expect((esito.ricevute, esito.inviate), (0, 0));
      expect(s.stato.errore, contains('controlla la rete'));
      expect(s.stato.inCorso, isFalse);

      cartella.guasto = null;
      final dopo = await s.sincronizza();
      expect(dopo.inviate, greaterThan(0));
      expect(s.stato.errore, isNull);

      // L'altro dispositivo riceve la modifica fatta mentre la rete era giù.
      await RegistroSinc(b).ricevi(cartella);
      expect(await _importi(b), contains(-1234));
    },
  );

  test('consenso a Dropbox scaduto: l\'errore chiede di ricollegare e non perde modifiche', () async {
    final s = sinc(a);
    await s.avvia();
    addTearDown(s.chiudi);
    await spesa(a, -500);
    cartella.guasto = ErroreDropbox(
      'L\'accesso a Dropbox non è più valido: collega di nuovo Dropbox.',
    );
    await s.sincronizza();
    expect(s.stato.errore, contains('collega di nuovo Dropbox'));
    await s.sincronizza();
    expect(s.stato.errore, contains('collega di nuovo Dropbox'));
    cartella.guasto = null;
    await s.sincronizza();
    await RegistroSinc(b).ricevi(cartella);
    expect(await _importi(b), contains(-500));
  });

  test('giri richiesti insieme: ne parte uno solo', () async {
    final s = sinc(a);
    await s.avvia();
    addTearDown(s.chiudi);
    cartella.chiamate = 0;
    final primo = s.sincronizza();
    final secondo = s.sincronizza();
    expect(identical(primo, secondo), isTrue);
    await primo;
    final perUno = cartella.chiamate;
    cartella.chiamate = 0;
    await s.sincronizza();
    expect(cartella.chiamate, perUno);
  });

  test('chiudere con la rete giù non lancia errori', () async {
    final s = sinc(a);
    await s.avvia();
    await spesa(a, -100);
    cartella.guasto = ErroreDropbox('giù');
    await s.chiudi();
    expect(s.stato.inCorso, isFalse);
    // Dopo la chiusura non si sincronizza più.
    cartella.chiamate = 0;
    final esito = await s.sincronizza();
    expect((esito.ricevute, esito.inviate), (0, 0));
    expect(cartella.chiamate, 0);
  });

  test('conflitto: lo stesso budget sostituito da un altro dispositivo ferma la sincronizzazione', () async {
    final info = await RegistroSinc(a).info();
    await RegistroSinc.ritira(cartella, info.budgetId!);
    final s = sinc(b);
    await s.avvia();
    addTearDown(s.chiudi);
    expect(s.stato.errore, contains('Smetti di sincronizzare'));
  });

  test('ritirato a metà: gli altri dispositivi si fermano lo stesso', () async {
    await RegistroSinc(b).ricevi(cartella);
    await RegistroSinc(b).invia(cartella, nomeBudget: 'Casa');
    final budget = (await RegistroSinc(a).info()).budgetId!;
    cartella.eliminaPrimaDelGuasto = 1;
    await expectLater(
      RegistroSinc.ritira(cartella, budget),
      throwsA(isA<SocketException>()),
    );
    // Il guasto è arrivato a cancellazioni cominciate e non finite.
    expect(await cartella.elenca(budget), hasLength(greaterThan(1)));
    expect(
      await cartella.leggi(budget, 'budget.json'),
      contains('"sostituito":true'),
    );
    await expectLater(
      RegistroSinc(b).ricevi(cartella),
      throwsA(isA<BudgetSostituito>()),
    );
  });

  test('conflitto: due dispositivi modificano la stessa transazione mentre uno è offline', () async {
    final sa = sinc(a);
    final sb = sinc(b);
    await sa.avvia();
    await sb.avvia();
    addTearDown(sa.chiudi);
    addTearDown(sb.chiudi);
    await spesa(a, -111);
    await spesa(b, -222);
    await sa.sincronizza();
    await sb.sincronizza();
    await sa.sincronizza();
    expect(await _importi(a), await _importi(b));
    expect(await _importi(a), containsAll([-111, -222]));
  });

  test(
    'eliminato dalla cartella: gli altri si fermano e non lo ricaricano',
    () async {
      final info = await RegistroSinc(a).info();
      final id_ = info.budgetId!;
      // Una seconda sottocartella dello stesso budget, col nome.
      await cartella.scrivi('${id_}_casa', 'budget.json', '{"id":"$id_"}');
      await RegistroSinc(b).ricevi(cartella);
      await RegistroSinc.eliminaCondiviso(cartella, id_);
      for (final c in await cartella.budget()) {
        expect(await cartella.elenca(c), ['budget.json']);
      }
      await spesa(b, -900);
      final s = sinc(b);
      await s.avvia();
      addTearDown(s.chiudi);
      expect(s.stato.errore, contains('eliminato dalla cartella condivisa'));
      expect(await cartella.elenca(id_), ['budget.json']);
      expect(await RegistroSinc.budgetCondivisi(cartella), isEmpty);
    },
  );

  test('eliminazione interrotta dalla rete: ripetendola si completa', () async {
    final id_ = (await RegistroSinc(a).info()).budgetId!;
    final rete = _CadeEliminando(cartella);
    await expectLater(
      RegistroSinc.eliminaCondiviso(rete, id_),
      throwsA(isA<ErroreDropbox>()),
    );
    // Il segno c'è già: gli altri dispositivi non scrivono più.
    await expectLater(
      RegistroSinc(b).invia(cartella),
      throwsA(isA<BudgetSostituito>()),
    );
    await RegistroSinc.eliminaCondiviso(cartella, id_);
    expect(await cartella.elenca(id_), ['budget.json']);
  });

  test('eliminare un budget che nella cartella non c\'è dà errore', () async {
    await expectLater(
      RegistroSinc.eliminaCondiviso(cartella, 'assente'),
      throwsA(isA<BudgetNonTrovato>()),
    );
    expect(await cartella.budget(), isNot(contains('assente')));
  });
}

/// Cartella in cui la rete cade al momento di cancellare i file.
class _CadeEliminando extends _Instabile {
  _CadeEliminando(super.dentro);

  @override
  Future<void> elimina(String b, String n) async => throw ErroreDropbox('giù');
}
