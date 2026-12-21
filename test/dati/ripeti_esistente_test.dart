// SPDX-License-Identifier: GPL-3.0-or-later
/// «Ripeti» su una transazione già nel registro: diventa la prima volta di
/// una nuova ricorrente.
library;

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('la spesa già fatta diventa la prima di una serie mensile', () async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final conto = await db.creaConto('Corrente', TipoConto.corrente);
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 5),
      importo: -1299,
      beneficiario: 'Palestra',
      nota: 'Abbonamento',
    );
    final t = (await db.select(db.transazioni).get()).single;

    final id = await db.ripetiTransazioneEsistente(
      t.id,
      frequenza: Frequenza.mensile,
    );
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 20));

    final r = (await db.elencoRicorrenze()).single.ricorrenza;
    expect(r.id, id);
    expect(r.importo, 1299);
    expect(r.tipo, TipoMovimento.uscita);
    expect(r.beneficiario, 'Palestra');
    expect(r.nota, 'Abbonamento');

    final tutte = await db.select(db.transazioni).get();
    // L'originale non si duplica: una per novembre e una per dicembre.
    expect(tutte.length, 2);
    expect(tutte.every((x) => x.ricorrenzaId == id), isTrue);
    expect(tutte.map((x) => x.data).toSet(), {
      DateTime(2026, 11, 5),
      DateTime(2026, 12, 5),
    });
  });
}
