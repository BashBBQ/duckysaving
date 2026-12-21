// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/cartelle_budget.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

import 'archivio_budget_test.dart' show archivioIn;

const _id = '11111111-1111-4111-8111-111111111111';

void main() {
  late Directory tmp;
  late ArchivioBudget archivio;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('duckysaving');
    archivio = archivioIn(tmp);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  /// Un budget del dispositivo collegato al budget condiviso [_id].
  Future<VoceBudget> collegato(String nome) async {
    final voce = await archivio.crea(nome);
    final db = archivio.apri(voce);
    await RegistroSinc(db).attiva('/vecchia', budgetId: _id);
    await db.close();
    return voce;
  }

  test('un budget condiviso già presente si riusa, senza copie', () async {
    final voce = await collegato('Casa');
    final prima = (await archivio.elenco()).length;

    final trovato = await archivio.riprendiCondiviso(_id, '/nuova');

    expect(trovato, voce);
    expect((await archivio.elenco()).length, prima);
    final info = await archivio.condivisione(voce);
    expect(info.cartella, '/nuova');
    expect(info.budgetId, _id);
  });

  test('riattiva la copia che aveva smesso di sincronizzare', () async {
    final voce = await collegato('Casa');
    final db = archivio.apri(voce);
    await RegistroSinc(db).disattiva();
    await db.close();

    expect(await archivio.riprendiCondiviso(_id, '/nuova'), voce);
    expect((await archivio.condivisione(voce)).attiva, isTrue);
  });

  test('tra due copie sceglie quella aperta', () async {
    await collegato('Casa');
    final seconda = await collegato('Casa (2)');
    final db = archivio.apri(seconda);

    final trovato = await archivio.riprendiCondiviso(
      _id,
      '/nuova',
      aperto: seconda,
      dbAperto: db,
    );

    expect(trovato, seconda);
    await db.close();
  });

  test('un budget che non c\'è ancora non si trova', () async {
    await collegato('Casa');
    expect(await archivio.riprendiCondiviso('altro', '/nuova'), isNull);
  });

  test(
    'la cartella prende il nome condiviso, non quello del doppione',
    () async {
      final condivisa = Directory('${tmp.path}/condivisa')..createSync();
      final cartella = CartellaPerId(CartellaLocale(condivisa.path));
      final primo = archivio.apri(await archivio.crea('Casa'));
      await RegistroSinc(primo).attiva(condivisa.path, budgetId: _id);
      await RegistroSinc(primo).invia(cartella, nomeBudget: 'Casa');
      final doppione = archivio.apri(await archivio.crea('Casa (2)'));
      await RegistroSinc(doppione).attiva(condivisa.path, budgetId: _id);

      await RegistroSinc(doppione).invia(cartella, nomeBudget: 'Casa (2)');

      expect(
        [
          for (final e in condivisa.listSync())
            e.uri.pathSegments.where((s) => s.isNotEmpty).last,
        ],
        ['${_id}_casa'],
      );
      await primo.close();
      await doppione.close();
    },
  );
}
