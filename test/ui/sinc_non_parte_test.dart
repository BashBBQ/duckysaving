// SPDX-License-Identifier: GPL-3.0-or-later
// Se la sincronizzazione non parte, lo stato conserva il motivo.
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sincnp');
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('un errore all\'avvio resta come motivo', () async {
    final stato = StatoApp(db);
    addTearDown(stato.dispose);
    await RegistroSinc(db).attiva(tmp.path);
    await db.close();
    await stato.avviaSinc();
    expect(stato.sinc, isNull);
    expect(stato.erroreSinc, isNotNull);
  });

  test('protezione illeggibile: lo dice', () async {
    final archivio = ArchivioBudget(tmp, apriDatabase: (file, chiave) => db);
    final voce = await archivio.daAprire();
    final stato = StatoApp(
      db,
      archivio: archivio,
      budget: voce,
      chiave: Uint8List(32),
    );
    addTearDown(stato.dispose);
    await RegistroSinc(db).attiva(tmp.path);
    await stato.avviaSinc();
    expect(stato.sinc, isNull);
    expect(stato.protezioneSincIllegibile, isTrue);
  });

  test('budget chiuso mentre parte: nessun errore dopo la chiusura', () async {
    final stato = StatoApp(db);
    await RegistroSinc(db).attiva(tmp.path);
    await db.close();
    final partenza = stato.avviaSinc();
    stato.dispose();
    await partenza;
  });
}
