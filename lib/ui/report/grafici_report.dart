/// Grafici del Report: la barra delle entrate divisa per gruppi, il flusso
/// entrate → gruppi → categorie e le schede "voce per voce".
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/report.dart';
import '../../dati/database.dart';
import '../tema.dart';

part 'barra_entrate.dart';
part 'disegno_flusso.dart';
part 'flusso_entrate.dart';
part 'voce_per_voce.dart';

/// Un colore per gruppo, nell'ordine del Budget, uguale nelle tre viste. Il
/// primo è l'accento di DuckySaving.
const coloriGruppi = [
  Colori.accento,
  Color(0xFFD9622B),
  Color(0xFF16956A),
  Color(0xFFB98200),
  Color(0xFFC94F80),
  Color(0xFF6250D6),
  Color(0xFF1A8599),
  Color(0xFF8A6A3D),
];

/// Grigio per le uscite senza categoria e per il resto delle entrate.
const coloreNeutro = Color(0xFF9AA3AF);

Color coloreGruppo(Distribuzione d, GruppoDistribuzione g) {
  if (g.gruppoId == null) return coloreNeutro;
  return coloriGruppi[g.posizione % coloriGruppi.length];
}

String euro(int centesimi) => formattaImporto(centesimi, conValuta: true);

/// "51,9%"
String percentuale(int millesimi) => '${millesimi ~/ 10},${millesimi % 10}%';

/// "965,00 € · 45,6%": l'importo con la sua quota di [totale]. Senza un
/// totale positivo resta il solo importo.
String euroConQuota(int importo, int? totale) => totale == null || totale <= 0
    ? euro(importo)
    : '${euro(importo)} · ${percentuale(Distribuzione.millesimi(importo, totale))}';

/// Testo del resto: "Entrate non assegnate", "Risparmiato" o il contrario.
/// Se contano anche i soldi già disponibili, il resto è il "Da assegnare".
String nomeResto(MisuraReport misura, Distribuzione d) => switch (misura) {
  MisuraReport.assegnato when d.giaDisponibili != 0 =>
    d.resto >= 0 ? 'Da assegnare' : 'Assegnato oltre i soldi disponibili',
  MisuraReport.assegnato =>
    d.resto >= 0 ? 'Entrate non assegnate' : 'Assegnato oltre le entrate',
  MisuraReport.speso => d.resto >= 0 ? 'Risparmiato' : 'Speso oltre le entrate',
};

// ---------------------------------------------------------------------------
// Barra delle entrate
