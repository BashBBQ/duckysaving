// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/cartelle_budget.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

const _id = '11111111-1111-4111-8111-111111111111';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('nome sicuro', () {
    test('minuscole e spazi come trattini bassi', () {
      expect(nomeSicuro('Prova Generale'), 'prova_generale');
      expect(
        nomeCartellaBudget(_id, 'Prova Generale'),
        '${_id}_prova_generale',
      );
    });

    test('accenti tolti, caratteri vietati su Windows sostituiti', () {
      expect(nomeSicuro('Però già Così'), 'pero_gia_cosi');
      expect(nomeSicuro('Casa & Lavoro: 2026/27'), 'casa_lavoro_2026_27');
      expect(nomeSicuro(r'a<b>c:d"e/f\g|h?i*j'), 'a_b_c_d_e_f_g_h_i_j');
      expect(nomeSicuro('  ..Ferie.. '), 'ferie');
    });

    test('senza caratteri utili resta solo l\'id', () {
      expect(nomeSicuro('🦆🦆'), '');
      expect(nomeSicuro('***'), '');
      expect(nomeCartellaBudget(_id, '...'), _id);
    });

    test('lunghezza limitata, senza trattino basso finale', () {
      final s = nomeSicuro('${'a' * 39} bbbbbbbbbb');
      expect(s.length, lessThanOrEqualTo(lunghezzaNomeCartella));
      expect(s.endsWith('_'), isFalse);
      expect(nomeSicuro('x' * 100).length, lunghezzaNomeCartella);
    });

    test('l\'id si riconosce dal prefisso, mai dal nome', () {
      expect(idDaCartella('${_id}_prova_generale'), _id);
      expect(idDaCartella(_id), _id);
      // Un nome che contiene un altro UUID non inganna.
      expect(idDaCartella('${_id}_$_id'), _id);
      expect(idDaCartella('b1'), 'b1');
      expect(idDaCartella('b1_casa'), 'b1_casa');
    });
  });

  group('cartella condivisa', () {
    late Directory tmp;
    late CartellaPerId cartella;
    late DatabaseDuckySaving a;
    late DatabaseDuckySaving b;
    late RegistroSinc ra;
    late RegistroSinc rb;
    late IdEsempio es;

    List<String> sottocartelle() => [
      for (final e in tmp.listSync())
        if (e is Directory) e.uri.pathSegments.where((s) => s.isNotEmpty).last,
    ];

    Future<Map<String, List<Map<String, Object?>>>> contenuto(
      DatabaseDuckySaving db,
    ) async => {
      for (final t in db.allTables)
        if (!t.actualTableName.startsWith('sinc_'))
          t.actualTableName: [
            for (final r
                in await db
                    .customSelect(
                      'SELECT * FROM ${t.actualTableName} ORDER BY '
                      '${[for (final c in t.$primaryKey) c.name].join(', ')}',
                    )
                    .get())
              r.data,
          ],
    };

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('cartelle');
      cartella = CartellaPerId(CartellaLocale(tmp.path));
      a = DatabaseDuckySaving(NativeDatabase.memory());
      b = DatabaseDuckySaving(NativeDatabase.memory());
      ra = RegistroSinc(a);
      rb = RegistroSinc(b);
      es = await caricaDatiEsempio(a);
    });

    tearDown(() async {
      await a.close();
      await b.close();
      await tmp.delete(recursive: true);
    });

    test('la cartella prende il nome e segue la rinomina', () async {
      final info = await ra.attiva(tmp.path);
      final id = info.budgetId!;
      await ra.invia(cartella, nomeBudget: 'Prova Generale');
      expect(sottocartelle(), ['${id}_prova_generale']);
      // Chi apre il budget lo trova per id.
      final condivisi = await RegistroSinc.budgetCondivisi(cartella);
      expect(condivisi.single.id, id);
      expect(condivisi.single.nome, 'Prova Generale');
      await rb.attiva(tmp.path, budgetId: id);
      expect(await rb.ricevi(cartella), greaterThan(0));
      await rb.invia(cartella);
      // Rinomina del budget: la cartella segue, i file restano tutti.
      final file = await cartella.elenca(id);
      await ra.invia(cartella, nomeBudget: 'Casa al mare');
      expect(sottocartelle(), ['${id}_casa_al_mare']);
      expect(await cartella.elenca(id), unorderedEquals(file));
      // B, con la sua cartella in memoria ormai vecchia, continua.
      await b.assegna(es.categorie['Spesa alimentare']!, meseEsempio, 4242);
      await rb.invia(cartella);
      await ra.ricevi(cartella);
      expect(await contenuto(a), await contenuto(b));
      expect(sottocartelle(), ['${id}_casa_al_mare']);
    });

    test('migrazione: cartella col solo id e dispositivo vecchio', () async {
      final info = await ra.attiva(tmp.path);
      final id = info.budgetId!;
      // Un dispositivo con l'app vecchia ha già scritto nella cartella.
      Directory('${tmp.path}/$id').createSync();
      File('${tmp.path}/$id/vecchio.json').writeAsStringSync(
        jsonEncode({'nome': 'telefono', 'aggiornato': '2026-11-01T00:00:00Z'}),
      );
      await ra.invia(cartella, nomeBudget: 'Prova Generale');
      // Finché non si aggiorna, la cartella non cambia: lo troverebbe più.
      expect(sottocartelle(), [id]);
      File('${tmp.path}/$id/vecchio.json')
          .writeAsStringSync(jsonEncode({'nome': 'telefono', 'cartelle': 1}));
      await ra.invia(cartella, nomeBudget: 'Prova Generale');
      expect(sottocartelle(), ['${id}_prova_generale']);
      expect(
        File('${tmp.path}/${id}_prova_generale/vecchio.json').existsSync(),
        isTrue,
      );
    });

    test('due cartelle per lo stesso id: vince quella col budget', () async {
      Directory('${tmp.path}/$_id').createSync();
      File('${tmp.path}/$_id/x.jsonl').writeAsStringSync('mezza riga');
      Directory('${tmp.path}/${_id}_casa').createSync();
      File('${tmp.path}/${_id}_casa/budget.json')
          .writeAsStringSync(jsonEncode({'id': _id, 'nome': 'Casa'}));
      expect(await cartella.budget(), [_id]);
      expect(await cartella.elenca(_id), ['budget.json']);
      // Il nome voluto esiste già come altra cartella: niente collisione.
      Directory('${tmp.path}/${_id}_ferie').createSync();
      expect(await cartella.allineaNome(_id, 'Ferie'), isFalse);
    });

    test('cartelle non di budget e id di prova restano come sono', () async {
      await cartella.scrivi('b1', 'budget.json', '{}');
      expect(await cartella.budget(), ['b1']);
      expect(await cartella.allineaNome('b1', 'Casa'), isFalse);
      expect(sottocartelle(), ['b1']);
    });
  });
}
