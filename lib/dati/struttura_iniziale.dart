// SPDX-License-Identifier: GPL-3.0-or-later
/// Gruppi e categorie proposti a chi inizia da zero, senza importi.
library;

import 'database.dart';
import 'nomi_esempio.dart';

const strutturaIniziale = {
  'Spese fisse': ['Affitto', 'Bollette', 'Internet e telefono', 'Abbonamenti'],
  'Vita quotidiana': [
    'Spesa alimentare',
    'Trasporti',
    'Ristoranti e bar',
    'Casa e igiene',
  ],
  'Obiettivi': ['Fondo emergenze', 'Vacanze', 'Regali'],
};

Future<void> creaStrutturaIniziale(DatabaseDuckySaving db) {
  return db.transaction(() async {
    var ordineGruppo = 0;
    var ordineCategoria = 0;
    for (final MapEntry(key: gruppo, value: categorie)
        in strutturaIniziale.entries) {
      final gruppoId = await db.creaGruppo(
        nomeEsempio(gruppo),
        ordine: ordineGruppo++,
      );
      for (final nome in categorie) {
        await db.creaCategoria(
          gruppoId,
          nomeEsempio(nome),
          ordine: ordineCategoria++,
          spesaFissa: gruppo == 'Spese fisse',
        );
      }
    }
  });
}
