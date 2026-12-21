// SPDX-License-Identifier: GPL-3.0-or-later
/// Scelta della lingua dell'app: quella del sistema, italiano o inglese.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../../l10n/lingua_scelta.dart';

/// Nome della scelta [codice] (`null` = lingua del sistema).
String nomeLingua(AppLocalizations l, String? codice) => switch (codice) {
  'it' => l.linguaItaliano,
  'en' => l.linguaInglese,
  _ => l.linguaSistema,
};

/// "Lingua: Italiano", per la voce di menu che apre la scelta.
String voceLingua(BuildContext context) =>
    context.l.linguaVoce(nomeLingua(context.l, ScelteLingua.scelta.value));

/// Apre la scelta della lingua; l'app cambia subito.
Future<void> mostraScegliLingua(BuildContext context) {
  final l = context.l;
  final attuale = ScelteLingua.scelta.value;
  return showDialog<void>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.linguaTitolo),
      children: [
        for (final codice in <String?>[null, 'it', 'en'])
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              ScelteLingua.imposta(codice);
            },
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: codice == attuale
                      ? const Icon(Icons.check, size: 18)
                      : null,
                ),
                Text(nomeLingua(l, codice)),
              ],
            ),
          ),
      ],
    ),
  );
}
