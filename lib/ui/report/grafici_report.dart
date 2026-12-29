// SPDX-License-Identifier: GPL-3.0-or-later
/// Grafici del Report: la barra delle entrate divisa per gruppi, il flusso
/// entrate → gruppi → categorie e le schede "voce per voce".
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/lingua.dart';
import '../../core/report.dart';
import '../../dati/database.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../budget/spese_categoria.dart' show mostraSpeseReport;
import '../stato_app.dart';
import '../tema.dart';
import 'etichette.dart';

part 'barra_entrate.dart';
part 'disegno_flusso.dart';
part 'flusso_entrate.dart';
part 'voce_per_voce.dart';

/// Un colore per gruppo, nell'ordine del Budget, uguale nelle tre viste. Il
/// primo è l'accento dell'aspetto.
List<Color> get coloriGruppi => Colori.attuale.gruppi;

/// Grigio per le uscite senza categoria e per il resto delle entrate.
Color get coloreNeutro => Colori.neutro;

Color coloreGruppo(Distribuzione d, GruppoDistribuzione g) {
  if (g.gruppoId == null) return coloreNeutro;
  return coloriGruppi[g.posizione % coloriGruppi.length];
}

String euro(int centesimi) => formattaImporto(centesimi, conValuta: true);

/// "51,9%"
String percentuale(int millesimi) =>
    '${millesimi ~/ 10}${Lingua.inglese ? '.' : ','}${millesimi % 10}%';

/// "965,00 € · 45,6%": l'importo con la sua quota di [totale]. Senza un
/// totale positivo resta il solo importo.
String euroConQuota(int importo, int? totale) => totale == null || totale <= 0
    ? euro(importo)
    : '${euro(importo)} · ${percentuale(Distribuzione.millesimi(importo, totale))}';

/// Testo del resto: "Entrate non assegnate", "Risparmiato" o il contrario.
/// Se contano anche i soldi già disponibili, il resto è il "Da assegnare".
String nomeResto(AppLocalizations l, MisuraReport misura, Distribuzione d) =>
    switch (misura) {
      MisuraReport.assegnato when d.giaDisponibili != 0 =>
        d.resto >= 0 ? l.daAssegnare : l.rpRestoOltreDisponibili,
      MisuraReport.assegnato =>
        d.resto >= 0 ? l.rpRestoEntrateNonAssegnate : l.rpRestoOltreEntrate,
      MisuraReport.speso =>
        d.resto >= 0 ? l.rpRisparmiato : l.rpSpesoOltreEntrate,
    };

// ---------------------------------------------------------------------------
// Barra delle entrate
