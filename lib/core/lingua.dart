// SPDX-License-Identifier: GPL-3.0-or-later
/// La lingua in uso, per i testi e i formati prodotti fuori dall'interfaccia
/// (nomi dei mesi, importi, nomi generati nei dati, errori dei servizi).
///
/// L'app la imposta dalla lingua scelta (`AmbitoLingua` in
/// `l10n/contesto.dart`); senza app, per esempio nei test, vale l'italiano.
library;

/// Lingue supportate, la prima è quella di riserva.
const lingueSupportate = ['it', 'en'];

class Lingua {
  const Lingua._();

  /// Codice della lingua corrente: `it` o `en`.
  static String codice = 'it';

  static bool get inglese => codice == 'en';

  /// Imposta la lingua da un codice qualsiasi, ripiegando sull'italiano.
  static void imposta(String codiceLingua) {
    codice = lingueSupportate.contains(codiceLingua)
        ? codiceLingua
        : lingueSupportate.first;
  }
}
