// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('in attesa e future, senza automatiche né in pausa', () async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final conto = await db.creaConto('ING', TipoConto.corrente);
    Future<String> crea(
      String nome,
      int importo,
      DateTime prossima, {
      bool automatica = false,
      bool daBanca = false,
    }) => db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: importo,
      contoId: conto,
      beneficiario: nome,
      frequenza: Frequenza.mensile,
      prossima: prossima,
      automatica: automatica,
      importoDaBanca: daBanca,
    );
    await crea('Affitto', 50000, DateTime(2026, 12, 20));
    await crea('Bollo', 0, DateTime(2026, 12, 30), daBanca: true);
    await crea('Wind', 999, DateTime(2026, 12, 28), automatica: true);
    final pausa = await crea('Palestra', 3000, DateTime(2026, 12, 29));
    await db.impostaPausa(pausa, true, oggi: DateTime(2026, 12, 24));
    await db.generaRicorrenti(oggi: DateTime(2026, 12, 24));

    final volte = await db.volteDaConfermare(
      oggi: DateTime(2026, 12, 24),
      giorni: 30,
    );
    expect(
      {for (final v in volte) (v.nome, v.giorno)},
      {
        ('Affitto', DateTime(2026, 12, 20)),
        ('Affitto', DateTime(2027, 1, 20)),
        // La banca ha cinque giorni per portarlo.
        ('Bollo', DateTime(2027, 1, 4)),
      },
    );
  });
}
