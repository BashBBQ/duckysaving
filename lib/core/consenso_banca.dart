// SPDX-License-Identifier: GPL-3.0-or-later
/// Scadenza del consenso di una banca collegata: la usano la schermata Banche
/// e l'avviso nel Budget. Si basa solo sulla data salvata, senza rete.
library;

import '../l10n/app_localizations.dart';

/// Giorni di consenso rimasti sotto cui si avvisa.
const giorniAvviso = 7;

enum StatoConsenso { valido, inScadenza, scaduto }

StatoConsenso statoConsenso(DateTime scadenza, DateTime adesso) {
  final restano = scadenza.difference(adesso);
  if (restano.isNegative) return StatoConsenso.scaduto;
  return restano.inDays < giorniAvviso
      ? StatoConsenso.inScadenza
      : StatoConsenso.valido;
}

/// «Consenso scaduto: ING · in scadenza: Webank»; `null` se non c'è niente da
/// rinnovare. Ogni banca compare una volta, anche con più conti.
String? testoAvvisoConsensi(
  AppLocalizations l,
  Iterable<({String banca, DateTime scadenza})> consensi,
  DateTime adesso,
) {
  Set<String> banche(StatoConsenso stato) => {
    for (final c in consensi)
      if (statoConsenso(c.scadenza, adesso) == stato) c.banca,
  };
  final scadute = banche(StatoConsenso.scaduto);
  final inScadenza = banche(StatoConsenso.inScadenza).difference(scadute);
  final parti = [
    if (scadute.isNotEmpty) l.bnAvvisoScaduto(scadute.join(', ')),
    if (inScadenza.isNotEmpty) l.bnAvvisoInScadenza(inScadenza.join(', ')),
  ];
  return parti.isEmpty ? null : l.bnAvvisoConsenso(parti.join(' · '));
}
