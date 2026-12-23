// SPDX-License-Identifier: GPL-3.0-or-later
// Un budget protetto non deve mai finire in chiaro nella cartella condivisa,
// nemmeno se il file della protezione è rovinato (DECISIONI.md, voce 38).
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../dati/archivio_budget_test.dart' show archivioIn;
import '../dati/protezione_test.dart' show compareInChiaro;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory cartella;
  late Directory condivisa;
  late ArchivioBudget archivio;
  late VoceBudget casa;
  late DatabaseDuckySaving db;
  late StatoApp stato;

  setUp(() async {
    cartella = await Directory.systemTemp.createTemp('sinc_protetta');
    condivisa = Directory('${cartella.path}/condivisa')..createSync();
    archivio = archivioIn(cartella);
    casa = await archivio.crea('Casa');
    db = archivio.apri(casa);
    await db.creaConto('Conto segretissimo', TipoConto.corrente);
    stato = StatoApp(db, archivio: archivio, budget: casa);
    await RegistroSinc(db).attiva(condivisa.path);
  });
  tearDown(() async {
    await stato.fermaSinc();
    await db.close();
    await cartella.delete(recursive: true);
  });

  Future<void> proteggi() async =>
      stato.protezioneCambiata(await archivio.proteggi(casa, db, 'cavolfiore'));

  void rovinaChiave() {
    final f = File('${cartella.path}/${casa.file}.chiave');
    expect(f.existsSync(), isTrue);
    f.writeAsStringSync('rovinato');
  }

  test('con il file della chiave rovinato non si scrive nulla', () async {
    await proteggi();
    rovinaChiave();
    await stato.avviaSinc();
    expect(stato.sinc, isNull);
    expect(condivisa.listSync(recursive: true), isEmpty);
  });

  test('lo stesso se la chiave non è in memoria', () async {
    await proteggi();
    rovinaChiave();
    stato.protezioneCambiata(null);
    await stato.avviaSinc();
    expect(stato.sinc, isNull);
    expect(condivisa.listSync(recursive: true), isEmpty);
  });

  test('lo stesso se il file della chiave è sparito', () async {
    await proteggi();
    File('${cartella.path}/${casa.file}.chiave').deleteSync();
    await stato.avviaSinc();
    expect(stato.sinc, isNull);
    expect(condivisa.listSync(recursive: true), isEmpty);
  });

  test('protetto e in ordine: si sincronizza cifrato', () async {
    await proteggi();
    await stato.avviaSinc();
    expect(stato.sinc?.stato.errore, isNull);
    expect(condivisa.listSync(recursive: true), isNotEmpty);
    expect(compareInChiaro(condivisa, 'segretissimo'), isFalse);
  });

  test('senza password si sincronizza, anche appena tolta', () async {
    await stato.avviaSinc();
    expect(compareInChiaro(condivisa, 'segretissimo'), isTrue);

    await stato.fermaSinc();
    await proteggi();
    await archivio.togliPassword(casa, db, 'cavolfiore');
    stato.protezioneCambiata(null);
    await db.creaConto('Conto nuovissimo', TipoConto.corrente);
    await stato.avviaSinc();
    expect(stato.sinc, isNotNull);
    expect(compareInChiaro(condivisa, 'nuovissimo'), isTrue);
  });
}
