// SPDX-License-Identifier: GPL-3.0-or-later
/// I promemoria da mostrare come notifiche (DECISIONI.md, voce 83):
/// ricorrenti da confermare e consensi delle banche in scadenza.
///
/// Logica pura: decide cosa e quando, non mostra niente.
library;

import '../l10n/app_localizations.dart';
import 'consenso_banca.dart';

/// Ora del giorno, locale, a cui arrivano i promemoria.
const oraPromemoria = 9;

/// Per quanti giorni avanti si preparano: chi non apre l'app più a lungo non
/// riceve altro.
const giorniPromemoria = 60;

class Promemoria {
  const Promemoria({
    required this.chiave,
    required this.quando,
    required this.titolo,
    required this.testo,
  });

  /// Uguale a ogni ricalcolo, per non mostrare due volte lo stesso.
  final String chiave;
  final DateTime quando;
  final String titolo;
  final String testo;
}

/// I promemoria dopo [adesso], in ordine: uno per ogni giorno con [volte] da
/// confermare, uno [giorniAvviso] giorni prima e uno il giorno in cui scade un
/// consenso. Con [riservato] (budget con password) i testi non dicono nomi:
/// una notifica si legge anche senza aprire il budget.
List<Promemoria> calcolaPromemoria(
  AppLocalizations l, {
  required DateTime adesso,
  required Iterable<({DateTime giorno, String nome})> volte,
  required Iterable<({String banca, DateTime scadenza})> consensi,
  required String Function(DateTime) data,
  bool riservato = false,
}) {
  DateTime alle(DateTime g, [int prima = 0]) =>
      DateTime(g.year, g.month, g.day - prima, oraPromemoria);
  String chiave(String tipo, DateTime q) =>
      '$tipo-${q.year}-${q.month}-${q.day}';
  final limite = DateTime(
    adesso.year,
    adesso.month,
    adesso.day + giorniPromemoria + 1,
  );

  final perGiorno = <DateTime, List<String>>{};
  for (final v in volte) {
    (perGiorno[alle(v.giorno)] ??= []).add(v.nome);
  }
  // Più conti della stessa banca scadono insieme: il nome una volta sola.
  final perScadenza = <DateTime, Set<String>>{};
  for (final c in consensi) {
    final s = c.scadenza.toLocal();
    (perScadenza[DateTime(s.year, s.month, s.day)] ??= {}).add(c.banca);
  }
  return [
        for (final MapEntry(key: quando, value: nomi) in perGiorno.entries)
          Promemoria(
            chiave: chiave('ricorrenti', quando),
            quando: quando,
            titolo: l.avvisoRicorrentiTitolo(nomi.length),
            testo: riservato
                ? l.notRicorrentiRiservate
                : nomi.where((n) => n.isNotEmpty).join(', '),
          ),
        for (final MapEntry(key: giorno, value: banche) in perScadenza.entries)
          for (final prima in [giorniAvviso, 0])
            Promemoria(
              chiave: chiave('consenso$prima', giorno),
              quando: alle(giorno, prima),
              titolo: l.notConsensoTitolo,
              testo: riservato
                  ? l.notConsensoRiservato(data(giorno))
                  : l.notConsenso(banche.join(', '), data(giorno)),
            ),
      ]
      .where((p) => p.quando.isAfter(adesso) && p.quando.isBefore(limite))
      .toList()
    ..sort((a, b) => a.quando.compareTo(b.quando));
}
