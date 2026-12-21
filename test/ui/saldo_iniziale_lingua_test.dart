// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('il saldo iniziale salvato si mostra nella lingua scelta', () async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final conto = await db.creaConto('Cassa', TipoConto.contanti);
    await db.impostaSaldoIniziale(conto, 100, DateTime(2026, 1, 1));
    final riga = (await db.registroConto(conto)).single;

    for (final (lingua, atteso) in [
      ('it', 'Saldo iniziale'),
      ('en', 'Starting balance'),
    ]) {
      final l = lookupAppLocalizations(Locale(lingua));
      expect(testiRiga(l, riga).beneficiario, atteso);
    }
    expect(riga.transazione.beneficiario, 'Saldo iniziale');
  });
}
