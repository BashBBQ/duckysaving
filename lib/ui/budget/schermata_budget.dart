// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermata Budget: il mese, "Da assegnare" e la tabella delle categorie.
library;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import '../../core/lingua.dart';
import '../../core/budget.dart';
import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../dialoghi.dart';
import '../formati.dart';
import '../selettore_mese.dart';
import '../banche/aggiorna_banche.dart';
import 'avviso_consensi.dart';
import 'promemoria_fine_mese.dart';
import 'dati_in_arrivo.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'autoscorrimento.dart';
import '../transazioni/avviso_divisioni.dart';
import 'avviso_previsione.dart';
import 'avviso_ricorrenti.dart';
import 'conto_da_assegnare.dart';
import 'spese_categoria.dart';

part 'budget_desktop.dart';
part 'budget_telefono.dart';
part 'elementi_budget.dart';
part 'tabella_budget.dart';
part 'varianti_budget.dart';

/// Dati della schermata: il budget e le categorie divise per gruppo.
class DatiBudget {
  DatiBudget(
    this.riepilogo,
    List<(GruppoCategorie, Categoria)> categorie, {
    this.nascoste = const [],
    this.riepilogoNascoste,
  }) : gruppi = _raggruppa(categorie);

  final RiepilogoBudget riepilogo;

  /// Categorie nascoste con il loro gruppo e il loro budget dello stesso mese
  /// (vuote se non ce ne sono).
  final List<(GruppoCategorie, Categoria)> nascoste;
  final RiepilogoBudget? riepilogoNascoste;

  /// Voce di una categoria nascosta, o `null` se non c'è.
  VoceBudget? voceNascosta(String categoriaId) =>
      riepilogoNascoste?.voce(categoriaId);
  final List<({GruppoCategorie gruppo, List<Categoria> categorie})> gruppi;

  /// Come [tutte], con il gruppo di ciascuna categoria.
  List<(GruppoCategorie, Categoria)> get tutteConGruppo => [
    for (final g in gruppi)
      for (final c in g.categorie) (g.gruppo, c),
  ];

  List<Categoria> get tutte => [for (final g in gruppi) ...g.categorie];

  static List<({GruppoCategorie gruppo, List<Categoria> categorie})> _raggruppa(
    List<(GruppoCategorie, Categoria)> righe,
  ) {
    final risultato = <({GruppoCategorie gruppo, List<Categoria> categorie})>[];
    for (final (g, c) in righe) {
      if (risultato.isEmpty || risultato.last.gruppo.id != g.id) {
        risultato.add((gruppo: g, categorie: []));
      }
      risultato.last.categorie.add(c);
    }
    return risultato;
  }

  int somma(List<Categoria> categorie, int Function(VoceBudget) campo) =>
      categorie.fold(0, (s, c) => s + campo(riepilogo.voce(c.id)!));
}

Future<DatiBudget> caricaBudget(DatabaseDuckySaving db, Mese mese) async =>
    (await caricaMesi(db, mese, 1)).single;

/// Stile dello "Speso" di una voce: in rosso se supera l'assegnato.
TextStyle stileSpeso(VoceBudget voce, TextStyle base) =>
    voce.spesoOltreAssegnato ? base.copyWith(color: Colori.errore) : base;

/// Budget di [quanti] mesi consecutivi a partire da [primo], letti e
/// calcolati in una sola volta.
Future<List<DatiBudget>> caricaMesi(
  DatabaseDuckySaving db,
  Mese primo,
  int quanti,
) async {
  final visibili = await db.categorieOrdinate();
  final nascoste = await db.categorieNascoste();
  final mesi = await db.budgetDeiMesi(primo, quanti, [
    [for (final (_, c) in visibili) c.id],
    if (nascoste.isNotEmpty) [for (final (_, c) in nascoste) c.id],
  ]);
  return [
    for (final m in mesi)
      DatiBudget(
        m.first,
        visibili,
        nascoste: nascoste,
        riepilogoNascoste: nascoste.isEmpty ? null : m.last,
      ),
  ];
}

/// Larghezza delle colonne di un mese quando i mesi sono affiancati.
const larghezzaMeseAffiancato = 324.0;

/// Spazio della tabella che non dipende dal numero di mesi: maniglia,
/// margini, bordo e nome della categoria (almeno 180 pixel).
const _larghezzaFissaTabella = 236.0;

/// Margini orizzontali della schermata Budget su desktop.
const _marginiDesktop = 64.0;

/// Quanti mesi affiancati entrano in [larghezza], da 1 a
/// [StatoApp.massimoMesiAffiancati].
int mesiCheEntrano(double larghezza) =>
    ((larghezza - _marginiDesktop - _larghezzaFissaTabella) ~/
            larghezzaMeseAffiancato)
        .clamp(1, StatoApp.massimoMesiAffiancati);

class SchermataBudget extends StatelessWidget {
  const SchermataBudget({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final mese = stato.mese;
    if (stato.datiInArrivo) return const BudgetInArrivo();
    return ConStatoAggiornamento(child: _contenuto(stato, mese));
  }

  Widget _contenuto(StatoApp stato, Mese mese) {
    return LayoutBuilder(
      builder: (context, vincoli) {
        final telefono = vincoli.maxWidth < 640;
        final massimo = telefono ? 1 : mesiCheEntrano(vincoli.maxWidth);
        final quanti = stato.mesiAffiancati.clamp(1, massimo);
        return Osserva<List<DatiBudget>>(
          chiave: (mese, quanti),
          carica: (db) => caricaMesi(db, mese, quanti),
          // Finché arrivano i dati nuovi restano quelli di prima, che possono
          // avere più mesi di quanti ne entrano ora.
          builder: (context, mesi) => telefono
              ? _BudgetTelefono(dati: mesi.first)
              : _BudgetDesktop(
                  mesi: mesi.length > quanti ? mesi.sublist(0, quanti) : mesi,
                  massimoMesi: massimo,
                ),
        );
      },
    );
  }
}

String euro(int centesimi) => formattaImporto(centesimi, conValuta: true);

/// Testo dell'obiettivo: "1.350 di 2.400 € entro giugno · 150 € al mese"
/// (gli spazi della quota sono indivisibili, così va a capo tutta intera).
/// La quota mensile compare solo con una scadenza e finché l'obiettivo non è
/// raggiunto.
String testoObiettivo(AppLocalizations l, VoceBudget voce, Mese mese) {
  final stato = voce.obiettivo!;
  final o = stato.obiettivo;
  final scadenza = o.scadenza;
  final quota = stato.quotaMensile;
  return '${l.obiettivoDiTotale(formattaImportoBreve(voce.disponibile, conValuta: Lingua.inglese), formattaImportoBreve(o.importo, conValuta: Lingua.inglese))}'
      '${scadenza == null ? '' : l.obiettivoEntroData(scadenzaBreve(scadenza, mese))}'
      '${stato.raggiunto
          ? l.obiettivoRaggiuntoInline
          : quota == null || quota == 0
          ? ''
          : l.obiettivoAlMese(formattaImportoBreve(quota))}';
}

// ---------------------------------------------------------------------------
// Desktop
