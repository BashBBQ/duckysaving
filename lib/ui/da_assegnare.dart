// SPDX-License-Identifier: GPL-3.0-or-later
/// Scelta del mese di un'entrata da assegnare: quello della sua data o il
/// successivo (lo stipendio che arriva a fine mese si spende il mese dopo).
library;

import 'package:material_ui/material_ui.dart';

import '../core/mese.dart';
import '../l10n/app_localizations.dart';
import 'tema.dart';

/// Valore della voce "Da assegnare: mese prossimo" nel menu della categoria.
/// Non è l'id di una categoria: nel database l'entrata resta senza categoria,
/// con il mese successivo segnato a parte.
const daAssegnareMeseProssimo = '\u0000da-assegnare-mese-prossimo';

/// Le due voci "Da assegnare" in cima al menu della categoria di un'entrata.
List<DropdownMenuItem<String?>> vociDaAssegnare(AppLocalizations l) => [
  DropdownMenuItem<String?>(value: null, child: Text(l.daAssegnareQuestoMese)),
  DropdownMenuItem<String?>(
    value: daAssegnareMeseProssimo,
    child: Text(l.daAssegnareMeseProssimo),
  ),
];

/// Valore del menu per una categoria e la scelta del mese.
String? valoreCategoria(String? categoriaId, bool meseSuccessivo) =>
    categoriaId ?? (meseSuccessivo ? daAssegnareMeseProssimo : null);

/// Categoria e mese successivo dal valore scelto nel menu.
({String? categoriaId, bool meseSuccessivo}) daValoreCategoria(
  String? valore,
) => valore == daAssegnareMeseProssimo
    ? (categoriaId: null, meseSuccessivo: true)
    : (categoriaId: valore, meseSuccessivo: false);

/// Nome mostrato nel registro e negli elenchi per un'entrata senza categoria.
String nomeDaAssegnare(AppLocalizations l, bool meseSuccessivo) =>
    meseSuccessivo ? l.daAssegnareMeseProssimo : l.daAssegnare;

/// Riga sotto il menu: in quale mese del Budget conta l'entrata.
Widget avvisoMeseBudget(
  AppLocalizations l,
  DateTime data,
  bool meseSuccessivo,
) {
  final mese = meseSuccessivo ? Mese.di(data).successivo : Mese.di(data);
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      l.contaNelBudgetDi(mese.nome),
      key: const Key('mese-budget-entrata'),
      style: stile(dimensione: 13, peso: 500, colore: Colori.testoTenue),
    ),
  );
}
