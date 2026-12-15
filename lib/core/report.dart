/// Report di un periodo: entrate, uscite, differenza e uscite per categoria.
///
/// Regole:
/// - i saldi iniziali dei conti non sono entrate: li esclude chi legge i
///   movimenti dal database;
/// - i trasferimenti tra conti non sono né entrate né uscite;
/// - le uscite di una categoria sono la spesa netta del periodo (spese meno
///   rimborsi). Se i rimborsi superano le spese, il saldo positivo conta tra
///   le entrate e la categoria non compare tra le uscite;
/// - un movimento senza categoria è un'entrata se positivo, un'uscita
///   "senza categoria" se negativo.
///
/// Ne segue che la differenza (entrate − uscite) è la variazione del totale
/// dei conti nel periodo, saldi iniziali esclusi. Tutti gli importi sono in centesimi interi.
library;

import 'budget.dart';
import 'mese.dart';

/// Periodo del report, che finisce sempre con il mese scelto.
enum PeriodoReport {
  mese('Mese singolo'),
  treMesi('Tre mesi'),
  seiMesi('Sei mesi'),
  anno('Da inizio anno'),
  dodiciMesi('Dodici mesi'),

  /// Primo e ultimo mese scelti dall'utente; l'ultimo è il mese mostrato.
  aScelta('Mesi a scelta…');

  const PeriodoReport(this.etichetta);

  final String etichetta;

  /// Primo mese del periodo che termina con [fine]. Per [aScelta] serve il
  /// mese scelto, [inizioScelto]; senza, il periodo è il solo [fine]. Un
  /// inizio scelto dopo [fine] diventa [fine].
  Mese inizio(Mese fine, {Mese? inizioScelto}) => switch (this) {
    PeriodoReport.aScelta =>
      inizioScelto == null || inizioScelto > fine ? fine : inizioScelto,
    PeriodoReport.mese => fine,
    PeriodoReport.treMesi => fine.precedente.precedente,
    PeriodoReport.seiMesi => fine.indietro(5),
    PeriodoReport.dodiciMesi => fine.indietro(11),
    PeriodoReport.anno => Mese(fine.anno, 1),
  };
}

/// Uscite di una categoria nel periodo.
class VoceReport {
  const VoceReport({required this.categoriaId, required this.uscite});

  /// `null` per le uscite senza categoria.
  final String? categoriaId;

  /// Spesa netta, sempre positiva.
  final int uscite;
}

class Report {
  const Report({
    required this.inizio,
    required this.fine,
    required this.entrate,
    required this.perCategoria,
  });

  final Mese inizio;
  final Mese fine;

  final int entrate;

  /// Dalla categoria con più uscite; a parità, nell'ordine delle categorie.
  final List<VoceReport> perCategoria;

  int get uscite => perCategoria.fold(0, (s, v) => s + v.uscite);

  int get differenza => entrate - uscite;

  /// Quota di [voce] sul totale delle uscite, in millesimi arrotondati
  /// (519 = 51,9%).
  int millesimi(VoceReport voce) {
    final totale = uscite;
    if (totale == 0) return 0;
    return (voce.uscite * 1000 + totale ~/ 2) ~/ totale;
  }
}

/// Calcola il report dei mesi da [inizio] a [fine] compresi.
///
/// [categorie] dà l'ordine con cui si risolvono le parità; le categorie che
/// non vi compaiono vengono dopo.
Report calcolaReport({
  required Mese inizio,
  required Mese fine,
  required List<String> categorie,
  required Iterable<MovimentoBudget> movimenti,
}) {
  var entrate = 0;
  var senzaCategoria = 0;
  final netto = <String, int>{};

  for (final m in movimenti) {
    // Conta il mese del budget: un'entrata per il mese prossimo cade nel
    // mese dopo la sua data.
    if (m.trasferimento || m.mese < inizio || m.mese > fine) continue;
    final categoria = m.categoriaId;
    if (categoria == null) {
      if (m.importo > 0) {
        entrate += m.importo;
      } else {
        senzaCategoria -= m.importo;
      }
    } else {
      netto[categoria] = (netto[categoria] ?? 0) + m.importo;
    }
  }

  final voci = <VoceReport>[];
  for (final MapEntry(key: id, value: attivita) in netto.entries) {
    if (attivita < 0) {
      voci.add(VoceReport(categoriaId: id, uscite: -attivita));
    } else {
      entrate += attivita;
    }
  }
  final posizione = {for (final (i, id) in categorie.indexed) id: i};
  int ordine(VoceReport v) => posizione[v.categoriaId] ?? categorie.length;
  voci.sort((x, y) {
    final perImporto = y.uscite.compareTo(x.uscite);
    return perImporto != 0 ? perImporto : ordine(x).compareTo(ordine(y));
  });
  if (senzaCategoria > 0) {
    // Le uscite senza categoria restano in fondo, qualunque sia l'importo.
    voci.add(VoceReport(categoriaId: null, uscite: senzaCategoria));
  }

  return Report(
    inizio: inizio,
    fine: fine,
    entrate: entrate,
    perCategoria: voci,
  );
}

/// Cosa mostrano le viste "dove vanno i soldi" del Report.
enum MisuraReport {
  /// Quanto è stato assegnato alle categorie nel periodo.
  assegnato('Assegnato'),

  /// Quanto è stato speso nelle categorie nel periodo (spesa netta).
  speso('Speso');

  const MisuraReport(this.etichetta);

  final String etichetta;
}

/// Importo di una categoria in un gruppo; `categoriaId` è `null` per le
/// uscite senza categoria.
class VoceDistribuzione {
  const VoceDistribuzione({required this.categoriaId, required this.importo});

  final String? categoriaId;
  final int importo;
}

/// Un gruppo con le sue voci; `gruppoId` è `null` per le uscite senza
/// categoria.
class GruppoDistribuzione {
  GruppoDistribuzione({
    required this.gruppoId,
    required this.voci,
    required this.posizione,
  });

  final String? gruppoId;

  /// Dalla voce più grande; a parità, nell'ordine del Budget. Solo le voci
  /// con un importo positivo.
  final List<VoceDistribuzione> voci;

  /// Posizione del gruppo nel Budget: non cambia con gli importi, così il
  /// colore del gruppo resta lo stesso da un mese all'altro.
  final int posizione;

  late final int totale = voci.fold(0, (s, v) => s + v.importo);
}

/// Come si dividono le entrate di un periodo tra gruppi e categorie.
class Distribuzione {
  Distribuzione({
    required this.entrate,
    required this.gruppi,
    this.giaDisponibili = 0,
  });

  final int entrate;

  /// Soldi che c'erano già, oltre alle entrate del periodo: avanzo dei mesi
  /// prima e saldi iniziali. Solo per l'assegnato.
  final int giaDisponibili;

  /// Ciò che si divide tra i gruppi.
  int get disponibili => entrate + giaDisponibili;

  /// Dal gruppo con il totale più grande; a parità, nell'ordine del Budget.
  /// Solo i gruppi con un totale positivo; "senza categoria" è in fondo.
  final List<GruppoDistribuzione> gruppi;

  late final int totale = gruppi.fold(0, (s, g) => s + g.totale);

  /// Parte non assegnata (o non spesa); negativo se si è andati oltre.
  int get resto => disponibili - totale;

  /// Importo della voce più grande: la scala comune delle barrette.
  int get vocePiuGrande => gruppi
      .expand((g) => g.voci)
      .fold(0, (m, v) => v.importo > m ? v.importo : m);

  /// Quota di [importo] su [su], in millesimi arrotondati.
  static int millesimi(int importo, int su) =>
      su <= 0 ? 0 : (importo * 1000 + su ~/ 2) ~/ su;
}

/// Divide [importi] (per categoria) nei [gruppi], dati nell'ordine del
/// Budget, e ordina gruppi e voci dal più grande. Le categorie con importo
/// zero o negativo restano fuori, e così i gruppi vuoti; [senzaCategoria], se
/// positivo, diventa un gruppo in fondo.
Distribuzione distribuisci({
  required int entrate,
  required List<({String gruppoId, List<String> categorie})> gruppi,
  required Map<String, int> importi,
  int senzaCategoria = 0,
}) {
  final risultato = <GruppoDistribuzione>[];
  for (final (posizione, g) in gruppi.indexed) {
    final voci = [
      for (final c in g.categorie)
        if ((importi[c] ?? 0) > 0)
          VoceDistribuzione(categoriaId: c, importo: importi[c]!),
    ];
    // sort è stabile solo con mergeSort: a parità resta l'ordine del Budget.
    _ordinaStabile(voci, (v) => v.importo);
    if (voci.isNotEmpty) {
      risultato.add(
        GruppoDistribuzione(
          gruppoId: g.gruppoId,
          voci: voci,
          posizione: posizione,
        ),
      );
    }
  }
  _ordinaStabile(risultato, (g) => g.totale);
  if (senzaCategoria > 0) {
    risultato.add(
      GruppoDistribuzione(
        gruppoId: null,
        voci: [VoceDistribuzione(categoriaId: null, importo: senzaCategoria)],
        posizione: gruppi.length,
      ),
    );
  }
  return Distribuzione(entrate: entrate, gruppi: risultato);
}

/// Ordina dal valore più grande lasciando nell'ordine di partenza gli
/// elementi con lo stesso valore.
void _ordinaStabile<T>(List<T> elenco, int Function(T) valore) {
  final indici = {for (final (i, e) in elenco.indexed) e: i};
  elenco.sort((a, b) {
    final perValore = valore(b).compareTo(valore(a));
    return perValore != 0 ? perValore : indici[a]!.compareTo(indici[b]!);
  });
}

/// Un conto nel flusso delle uscite, con le sue uscite per gruppo.
class ContoUscite {
  ContoUscite({required this.contoId, required this.perGruppo});

  final String contoId;

  /// Uscite del conto per gruppo; la chiave `null` è "senza categoria".
  final Map<String?, int> perGruppo;

  late final int totale = perGruppo.values.fold(0, (s, v) => s + v);
}

/// Flusso delle uscite: da quali conti escono i soldi e in quali gruppi e
/// categorie vanno.
class FlussoUscite {
  FlussoUscite({required this.conti, required this.distribuzione});

  /// Dal conto con più uscite; solo i conti con uscite.
  final List<ContoUscite> conti;

  /// Gruppi e categorie, come in [distribuisci] (senza entrate).
  final Distribuzione distribuzione;
}

/// Costruisce il flusso delle uscite da [perConto]: per ogni conto, il
/// movimento netto di ogni categoria (chiave `null`: le uscite senza
/// categoria, già positive). Conta la spesa netta di ogni categoria su ogni
/// conto: un rimborso su un altro conto non la riduce.
FlussoUscite calcolaFlussoUscite({
  required List<({String gruppoId, List<String> categorie})> gruppi,
  required Map<String, Map<String?, int>> perConto,
}) {
  final gruppoDi = {
    for (final g in gruppi)
      for (final c in g.categorie) c: g.gruppoId,
  };
  final importi = <String, int>{};
  var senzaCategoria = 0;
  final conti = <ContoUscite>[];
  for (final MapEntry(key: conto, value: categorie) in perConto.entries) {
    final perGruppo = <String?, int>{};
    for (final MapEntry(key: categoria, value: uscite) in categorie.entries) {
      if (uscite <= 0) continue;
      if (categoria == null) {
        senzaCategoria += uscite;
        perGruppo[null] = (perGruppo[null] ?? 0) + uscite;
        continue;
      }
      final gruppo = gruppoDi[categoria];
      if (gruppo == null) continue;
      importi[categoria] = (importi[categoria] ?? 0) + uscite;
      perGruppo[gruppo] = (perGruppo[gruppo] ?? 0) + uscite;
    }
    final c = ContoUscite(contoId: conto, perGruppo: perGruppo);
    if (c.totale > 0) conti.add(c);
  }
  _ordinaStabile(conti, (c) => c.totale);
  return FlussoUscite(
    conti: conti,
    distribuzione: distribuisci(
      entrate: 0,
      gruppi: gruppi,
      importi: importi,
      senzaCategoria: senzaCategoria,
    ),
  );
}
