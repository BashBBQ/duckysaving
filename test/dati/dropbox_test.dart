// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/banche/sessione_condivisa.dart';
import 'package:duckysaving/dati/cartelle_budget.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un Dropbox finto, in memoria, che risponde come le API vere.
class DropboxFinto {
  final file = <String, ({String testo, String rev})>{};
  final chiamate = <String>[];
  int _n = 0;
  int token = 0;
  bool scaduto = false;

  /// Accetta `Range` (206) come dice la documentazione; se falso lo ignora e
  /// manda il file intero (200).
  bool accettaRange = true;
  int byteScaricati = 0;

  String _rev() => 'rev${++_n}';

  Future<RispostaHttp> invia(
    String metodo,
    Uri url,
    Map<String, String> testata,
    List<int> corpo,
  ) async {
    chiamate.add(url.path);
    if (url.path == '/oauth2/token') {
      final p = Uri.splitQueryString(utf8.decode(corpo));
      if (p['grant_type'] == 'authorization_code') {
        if (p['code'] != 'codice-giusto') return const RispostaHttp(400, []);
        return RispostaHttp(
          200,
          utf8.encode(
            jsonEncode({'access_token': 'a0', 'refresh_token': 'r1'}),
          ),
        );
      }
      if (p['refresh_token'] != 'r1') return const RispostaHttp(400, []);
      token++;
      return RispostaHttp(
        200,
        utf8.encode(
          jsonEncode({'access_token': 'a$token', 'expires_in': 14400}),
        ),
      );
    }
    if (testata['authorization'] != 'Bearer a$token' || scaduto) {
      scaduto = false;
      return const RispostaHttp(401, []);
    }
    final arg = testata.containsKey('dropbox-api-arg')
        ? jsonDecode(testata['dropbox-api-arg']!) as Map<String, Object?>
        : jsonDecode(utf8.decode(corpo)) as Map<String, Object?>;
    final path = (arg['path'] as String?)?.toLowerCase();
    RispostaHttp nonTrovato() => RispostaHttp(
      409,
      utf8.encode('{"error_summary": "path/not_found/..", "error": {}}'),
    );
    switch (url.path) {
      case '/2/files/upload':
        expect(testata['dropbox-api-arg']!.runes.every((c) => c < 128), isTrue);
        final rev = _rev();
        file[path!] = (testo: utf8.decode(corpo), rev: rev);
        return RispostaHttp(200, utf8.encode(jsonEncode({'rev': rev})));
      case '/2/files/download':
        final f = file[path];
        if (f == null) return nonTrovato();
        final byte = utf8.encode(f.testo);
        final inizio = int.tryParse(
          RegExp(r'^bytes=(\d+)-$')
                  .firstMatch(testata['range'] ?? '')
                  ?.group(1) ??
              '',
        );
        final parziale = accettaRange && inizio != null && inizio < byte.length;
        final corpoRisposta = parziale ? byte.sublist(inizio) : byte;
        byteScaricati += corpoRisposta.length;
        return RispostaHttp(parziale ? 206 : 200, corpoRisposta, {
          'dropbox-api-result': jsonEncode({'rev': f.rev}),
          if (parziale)
            'content-range': 'bytes $inizio-${byte.length - 1}/${byte.length}',
        });
      case '/2/files/get_metadata':
        final f = file[path];
        if (f == null) return nonTrovato();
        return RispostaHttp(
          200,
          utf8.encode(
            jsonEncode({'rev': f.rev, 'size': utf8.encode(f.testo).length}),
          ),
        );
      case '/2/files/move_v2':
        final da = '${(arg['from_path'] as String).toLowerCase()}/';
        final a = '${(arg['to_path'] as String).toLowerCase()}/';
        if (file.keys.any((p) => p.startsWith(a))) {
          return RispostaHttp(
            409,
            utf8.encode('{"error_summary": "to/conflict/..", "error": {}}'),
          );
        }
        final spostati = file.keys.where((p) => p.startsWith(da)).toList();
        if (spostati.isEmpty) return nonTrovato();
        for (final p in spostati) {
          file['$a${p.substring(da.length)}'] = file.remove(p)!;
        }
        return RispostaHttp(200, utf8.encode('{}'));
      case '/2/files/delete_v2':
        if (file.remove(path) == null) return nonTrovato();
        return RispostaHttp(200, utf8.encode('{}'));
      case '/2/files/list_folder':
        final prefisso = '$path/';
        final voci = <String, Map<String, Object?>>{};
        file.forEach((p, f) {
          if (!p.startsWith(prefisso)) return;
          final resto = p.substring(prefisso.length);
          if (resto.contains('/')) {
            final nome = resto.split('/').first;
            voci[nome] = {'.tag': 'folder', 'name': nome};
          } else {
            voci[resto] = {'.tag': 'file', 'name': resto, 'rev': f.rev};
          }
        });
        if (voci.isEmpty) return nonTrovato();
        return RispostaHttp(
          200,
          utf8.encode(
            jsonEncode({'entries': voci.values.toList(), 'has_more': false}),
          ),
        );
    }
    return const RispostaHttp(400, []);
  }
}

Future<Map<String, List<Map<String, Object?>>>> contenuto(
  DatabaseDuckySaving db,
) async => {
  for (final t in db.allTables)
    t.actualTableName: [
      for (final r
          in await db
              .customSelect(
                'SELECT * FROM ${t.actualTableName} '
                'ORDER BY ${[for (final c in t.$primaryKey) c.name].join(', ')}',
              )
              .get())
        r.data,
    ],
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('percorsoDropbox sistema le barre', () {
    expect(percorsoDropbox(' DuckySaving '), '/DuckySaving');
    expect(percorsoDropbox('/Casa//Budget/'), '/Casa/Budget');
    expect(percorsoDropbox('  '), '');
  });

  test('PKCE: verifica e impronta, indirizzo senza segreti', () {
    final v = ConnessioneDropbox.nuovaVerifica();
    expect(v.verifica.length, greaterThanOrEqualTo(43));
    expect(v.impronta.contains('='), isFalse);
    final u = ConnessioneDropbox.indirizzoAutorizzazione('chiave', v.impronta);
    expect(u.queryParameters['code_challenge_method'], 'S256');
    expect(u.queryParameters['token_access_type'], 'offline');
    expect(u.queryParameters['client_id'], 'chiave');
    expect(u.queryParameters.containsKey('client_secret'), isFalse);
    // Esempio della specifica RFC 7636.
    expect(ConnessioneDropbox.nuovaVerifica(_Fisso()).impronta.length, 43);
  });

  test('collegamento: codice giusto e sbagliato', () async {
    final d = DropboxFinto();
    final c = await ConnessioneDropbox.collega(
      chiaveApp: 'k',
      codice: ' codice-giusto ',
      verifica: 'v',
      invia: d.invia,
    );
    expect(c.tokenRinnovo, 'r1');
    expect(
      ConnessioneDropbox.collega(
        chiaveApp: 'k',
        codice: 'no',
        verifica: 'v',
        invia: d.invia,
      ),
      throwsA(isA<ErroreDropbox>()),
    );
  });

  test('cartella: lettura, scrittura, coda, elenco, token scaduto', () async {
    final d = DropboxFinto();
    final c = ConnessioneDropbox(
      chiaveApp: 'k',
      tokenRinnovo: 'r1',
      invia: d.invia,
    );
    final cartella = CartellaDropbox(() async => c, '/DuckySaving');
    expect(await cartella.leggi('b1', 'x.jsonl'), isNull);
    expect(await cartella.dimensione('b1', 'x.jsonl'), isNull);
    expect(await cartella.elenca('b1'), isEmpty);
    await cartella.aggiungi('b1', 'x.jsonl', 'àè\n');
    await cartella.aggiungi('b1', 'x.jsonl', 'due\n');
    expect(await cartella.leggi('b1', 'x.jsonl'), 'àè\ndue\n');
    expect(await cartella.dimensione('b1', 'x.jsonl'), 'àè\ndue\n'.length + 2);
    await cartella.scrivi('b1', 'budget.json', '{}');
    expect(
      await cartella.elenca('b1'),
      unorderedEquals(['x.jsonl', 'budget.json']),
    );
    expect(await cartella.budget(), ['b1']);
    // Il token scade a metà: si rinnova da solo.
    d.scaduto = true;
    expect(await cartella.leggi('b1', 'budget.json'), '{}');
  });

  test('un file cancellato da un altro dispositivo non si rilegge dalla '
      'copia vecchia', () async {
    final d = DropboxFinto();
    CartellaDropbox nuova() => CartellaDropbox(
      () async => ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r1',
        invia: d.invia,
      ),
      '/DuckySaving',
    );
    final a = nuova();
    final b = nuova();
    await a.scrivi('b1', 'condivisione.banca', '{"attiva":true}');
    await a.scrivi('b1', 'tel.banca', '{}');
    expect(await b.elenca('b1'), contains('condivisione.banca'));
    expect(await b.leggi('b1', 'condivisione.banca'), '{"attiva":true}');
    await a.elimina('b1', 'condivisione.banca');
    expect(await b.elenca('b1'), ['tel.banca']);
    expect(await b.leggi('b1', 'condivisione.banca'), isNull);
    // Anche se sparisce l'intera cartella.
    await a.elimina('b1', 'tel.banca');
    expect(await b.elenca('b1'), isEmpty);
    expect(await b.leggi('b1', 'tel.banca'), isNull);
  });

  test(
    'la condivisione spenta da un altro dispositivo risulta subito spenta',
    () async {
      final d = DropboxFinto();
      CartellaDropbox nuova() => CartellaDropbox(
        () async => ConnessioneDropbox(
          chiaveApp: 'k',
          tokenRinnovo: 'r1',
          invia: d.invia,
        ),
        '/DuckySaving',
      );
      final a = nuova();
      final b = nuova();
      SessioneCondivisa su(CartellaDropbox c, String dispositivo) =>
          SessioneCondivisa(
            cartella: c,
            budget: 'b1',
            dispositivo: dispositivo,
          );
      await a.scrivi('b1', SessioneCondivisa.marcatore, '{"attiva":true}');
      expect(await su(b, 'B').attiva(), isTrue);
      await b.elenca('b1'); // il giro della sincronizzazione
      expect(await su(b, 'B').attiva(), isTrue);
      await a.elimina('b1', SessioneCondivisa.marcatore);
      // Senza un nuovo giro di elenco, prima del controllo.
      expect(await su(b, 'B').attiva(), isFalse);
    },
  );

  test('cartella col nome del budget: si trova per id e si rinomina', () async {
    final d = DropboxFinto();
    final c = ConnessioneDropbox(
      chiaveApp: 'k',
      tokenRinnovo: 'r1',
      invia: d.invia,
    );
    const id = '11111111-1111-4111-8111-111111111111';
    final cartella = CartellaPerId(
      CartellaDropbox(() async => c, '/DuckySaving'),
    );
    await cartella.scrivi(id, 'budget.json', '{"id": "$id"}');
    await cartella.scrivi(id, 'tel.json', '{"cartelle": 1}');
    await cartella.aggiungi(id, 'tel.jsonl', 'uno\n');
    expect(await cartella.allineaNome(id, 'Prova Generale'), isTrue);
    expect(
      d.file.keys,
      everyElement(startsWith('/duckysaving/${id}_prova_generale/')),
    );
    expect(await cartella.budget(), [id]);
    await cartella.aggiungi(id, 'tel.jsonl', 'due\n');
    expect(await cartella.leggi(id, 'tel.jsonl'), 'uno\ndue\n');
  });

  test(
    'due telefoni e un computer: stesso formato della cartella locale',
    () async {
      final d = DropboxFinto();
      final c = ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r1',
        invia: d.invia,
      );
      final cartella = CartellaDropbox(() async => c, '/DuckySaving');
      final a = DatabaseDuckySaving(NativeDatabase.memory());
      final b = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(a.close);
      addTearDown(b.close);
      final ra = RegistroSinc(a);
      final rb = RegistroSinc(b);
      final id = await caricaDatiEsempio(a);
      final info = await ra.attiva('$prefissoDropbox/DuckySaving');
      expect(info.attiva, isTrue);
      await ra.invia(cartella, nomeBudget: 'Casa');
      final trovati = await RegistroSinc.budgetCondivisi(cartella);
      expect(trovati.single.nome, 'Casa');
      await rb.attiva(
        '$prefissoDropbox/DuckySaving',
        budgetId: trovati.single.id,
      );
      expect(await rb.ricevi(cartella), greaterThan(0));
      expect(await contenuto(b), await contenuto(a));
      // Una modifica del secondo dispositivo arriva al primo.
      await b.aggiungiTransazione(
        contoId: id.conti['Contanti']!,
        data: DateTime(2026, 11, 20),
        importo: -1500,
        categoriaId: id.categorie['Spesa alimentare']!,
        beneficiario: 'Mercato',
      );
      await rb.invia(cartella);
      expect(await ra.ricevi(cartella), greaterThan(0));
      expect(await contenuto(a), await contenuto(b));
      expect((await ra.altriDispositivi(cartella)).length, 1);
      // Un secondo giro senza novità non riscarica i registri.
      d.chiamate.clear();
      await ra.ricevi(cartella);
      await ra.ricevi(cartella);
      expect(d.chiamate.where((p) => p == '/2/files/download'), isEmpty);
    },
  );

  group('registro letto a pezzi', () {
    late DropboxFinto d;
    late CartellaDropbox scrive, legge;
    // Accenti e simboli: il taglio può cadere in mezzo a una lettera.
    final prima = [for (var i = 0; i < 400; i++) 'riga $i però €\n'].join();

    setUp(() async {
      d = DropboxFinto();
      final c = ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r1',
        invia: d.invia,
      );
      scrive = CartellaDropbox(() async => c, '/D');
      legge = CartellaDropbox(() async => c, '/D');
      await scrive.scrivi('b', 'x.jsonl', prima);
      await legge.elenca('b');
      expect(await legge.leggi('b', 'x.jsonl'), prima);
      d.byteScaricati = 0;
    });

    Future<String?> rileggi() async {
      await legge.elenca('b');
      return legge.leggi('b', 'x.jsonl');
    }

    test('si scarica solo la coda nuova', () async {
      await scrive.aggiungi('b', 'x.jsonl', 'nuova è\n');
      expect(await rileggi(), '${prima}nuova è\n');
      expect(d.byteScaricati, lessThan(1100));
      // E di nuovo, a partire dal testo ricomposto.
      await scrive.aggiungi('b', 'x.jsonl', 'altra\n');
      expect(await rileggi(), '${prima}nuova è\naltra\n');
      expect(d.byteScaricati, lessThan(2200));
    });

    test('se Dropbox ignora Range vale il file intero', () async {
      d.accettaRange = false;
      await scrive.aggiungi('b', 'x.jsonl', 'nuova\n');
      expect(await rileggi(), '${prima}nuova\n');
    });

    test('un file riscritto si riscarica intero', () async {
      final altro = prima.replaceAll('riga', 'voce');
      await scrive.scrivi('b', 'x.jsonl', '$altro$altro');
      expect(await rileggi(), '$altro$altro');
    });

    test('un file accorciato si riscarica intero', () async {
      await scrive.scrivi('b', 'x.jsonl', 'corto\n');
      expect(await rileggi(), 'corto\n');
    });

    test('Range non soddisfacibile (416): file intero', () async {
      final c = ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r1',
        invia: (m, u, t, b) async => t.containsKey('range')
            ? const RispostaHttp(416, [])
            : d.invia(m, u, t, b),
      );
      legge = CartellaDropbox(() async => c, '/D');
      await rileggi();
      await scrive.aggiungi('b', 'x.jsonl', 'nuova\n');
      expect(await rileggi(), '${prima}nuova\n');
    });
  });
}

class _Fisso implements Random {
  @override
  int nextInt(int max) => 7 % max;

  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 0.5;
}
