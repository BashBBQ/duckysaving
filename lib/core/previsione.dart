// SPDX-License-Identifier: GPL-3.0-or-later
/// Previsione del saldo dei conti nei prossimi mesi (DECISIONI.md, voce 81):
/// dal saldo di oggi, più i movimenti già programmati.
library;

import 'mese.dart';

/// Un conto da prevedere, con il saldo di oggi.
class ContoDaPrevedere {
  const ContoDaPrevedere({
    required this.id,
    required this.nome,
    required this.saldo,
    this.avvisa = true,
  });

  final String id;
  final String nome;

  /// Centesimi, movimenti di oggi compresi.
  final int saldo;

  /// Falso per le carte di credito: sotto zero ci stanno di norma.
  final bool avvisa;
}

/// Da dove viene un movimento della previsione.
enum OriginePrevista { registro, daConfermare, ricorrente }

/// Un movimento programmato: una volta di una ricorrente o una transazione
/// già nel registro con una data futura.
class MovimentoPrevisto {
  const MovimentoPrevisto({
    required this.data,
    required this.contoId,
    required this.importo,
    this.interno = false,
    this.nome,
    this.altroConto,
    this.trasferimento = false,
    this.origine = OriginePrevista.registro,
    this.stimato = false,
  });

  final DateTime data;
  final String contoId;

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  final int importo;

  /// Metà di un trasferimento tra due conti della previsione: sposta soldi,
  /// non è un'entrata né un'uscita.
  final bool interno;

  /// Beneficiario o categoria, se c'è.
  final String? nome;

  /// Vero per la metà di un trasferimento; [altroConto] è il nome dell'altro
  /// conto, se si conosce.
  final bool trasferimento;
  final String? altroConto;

  final OriginePrevista origine;

  /// Vero se l'importo è la media delle ultime volte.
  final bool stimato;
}

/// Un movimento contato in un conto e il saldo che lascia.
class VocePrevista {
  const VocePrevista({
    required this.movimento,
    required this.giorno,
    required this.saldo,
  });

  final MovimentoPrevisto movimento;

  /// Giorno in cui conta: quello del movimento, o oggi se è in ritardo.
  final DateTime giorno;

  /// Centesimi, dopo questo movimento.
  final int saldo;

  bool get inRitardo => movimento.data.isBefore(giorno);
}

/// Come va un conto nel periodo.
class PrevisioneConto {
  const PrevisioneConto({
    required this.conto,
    required this.fineMese,
    required this.minimo,
    required this.giornoMinimo,
    this.sottoZeroDal,
    this.voci = const [],
  });

  final ContoDaPrevedere conto;

  /// Saldo alla fine di ogni mese della previsione.
  final List<int> fineMese;

  /// Il saldo più basso del periodo, a fine giornata, e il primo giorno in
  /// cui ci arriva.
  final int minimo;
  final DateTime giornoMinimo;

  /// Primo giorno che si chiude sotto zero; `null` se non succede o se il
  /// conto non va avvisato ([ContoDaPrevedere.avvisa]).
  final DateTime? sottoZeroDal;

  /// I movimenti contati, in ordine di giorno; nello stesso giorno prima le
  /// entrate.
  final List<VocePrevista> voci;

  /// Vero se è sotto zero già oggi, prima dei movimenti programmati.
  bool get giaSottoZero => conto.avvisa && conto.saldo < 0;
}

/// Totali di un mese della previsione.
class PrevisioneMese {
  const PrevisioneMese({
    required this.mese,
    required this.entrate,
    required this.uscite,
    required this.saldo,
  });

  final Mese mese;

  /// Movimenti programmati del mese, senza i trasferimenti interni. Le
  /// [uscite] sono zero o negative.
  final int entrate;
  final int uscite;

  /// Somma di tutti i conti alla fine del mese.
  final int saldo;
}

class PrevisioneSaldo {
  const PrevisioneSaldo({
    required this.oggi,
    required this.mesi,
    required this.conti,
    this.stimate = const [],
    this.senzaImporto = const [],
  });

  final DateTime oggi;

  /// Dal mese di [oggi] in avanti.
  final List<PrevisioneMese> mesi;
  final List<PrevisioneConto> conti;

  /// Nomi delle ricorrenti a importo variabile contate con la media delle
  /// ultime volte.
  final List<String> stimate;

  /// Nomi delle ricorrenti a importo variabile che non si possono stimare:
  /// non contano nella previsione.
  final List<String> senzaImporto;

  /// Somma dei conti oggi.
  int get saldoOggi => conti.fold(0, (s, c) => s + c.conto.saldo);

  /// I conti che vanno sotto zero, dal primo che ci arriva.
  List<PrevisioneConto> get sottoZero => [
    for (final c in conti)
      if (c.sottoZeroDal != null) c,
  ]..sort((a, b) => a.sottoZeroDal!.compareTo(b.sottoZeroDal!));
}

/// Calcola la previsione per [quantiMesi] mesi, da quello di [oggi].
///
/// Il saldo si guarda alla fine di ogni giorno: se lo stipendio e l'affitto
/// cadono lo stesso giorno conta la loro somma, non chi arriva prima. I
/// [movimenti] con una data passata (in ritardo, da confermare) valgono come
/// se fossero di oggi; quelli di altri conti o oltre il periodo non contano.
PrevisioneSaldo calcolaPrevisione({
  required DateTime oggi,
  required int quantiMesi,
  required List<ContoDaPrevedere> conti,
  required Iterable<MovimentoPrevisto> movimenti,
  List<String> stimate = const [],
  List<String> senzaImporto = const [],
}) {
  assert(quantiMesi > 0, 'Serve almeno un mese');
  final inizio = DateTime(oggi.year, oggi.month, oggi.day);
  final mesi = [Mese.di(inizio)];
  while (mesi.length < quantiMesi) {
    mesi.add(mesi.last.successivo);
  }
  final fine = mesi.last.fine;
  final noti = {for (final c in conti) c.id};

  // Per conto, il totale dei movimenti di ogni giorno.
  final perGiorno = <String, Map<DateTime, int>>{};
  final contati = <String, List<(DateTime, MovimentoPrevisto)>>{};
  final entrate = <Mese, int>{};
  final uscite = <Mese, int>{};
  for (final m in movimenti) {
    if (!noti.contains(m.contoId)) continue;
    var giorno = DateTime(m.data.year, m.data.month, m.data.day);
    if (giorno.isBefore(inizio)) giorno = inizio;
    if (!giorno.isBefore(fine)) continue;
    final giorni = perGiorno[m.contoId] ??= {};
    giorni[giorno] = (giorni[giorno] ?? 0) + m.importo;
    (contati[m.contoId] ??= []).add((giorno, m));
    if (m.interno) continue;
    final totali = m.importo < 0 ? uscite : entrate;
    final mese = Mese.di(giorno);
    totali[mese] = (totali[mese] ?? 0) + m.importo;
  }

  List<VocePrevista> voci(ContoDaPrevedere c) {
    final elenco = contati[c.id] ?? [];
    elenco.sort((a, b) {
      final giorno = a.$1.compareTo(b.$1);
      return giorno != 0 ? giorno : b.$2.importo.compareTo(a.$2.importo);
    });
    var saldo = c.saldo;
    return [
      for (final (giorno, m) in elenco)
        VocePrevista(movimento: m, giorno: giorno, saldo: saldo += m.importo),
    ];
  }

  PrevisioneConto prevedi(ContoDaPrevedere c) {
    final giorni = perGiorno[c.id] ?? const <DateTime, int>{};
    final date = giorni.keys.toList()..sort();
    var saldo = c.saldo + (giorni[inizio] ?? 0);
    var minimo = saldo;
    var giornoMinimo = inizio;
    var sottoZeroDal = c.avvisa && saldo < 0 ? inizio : null;
    final fineMese = <int>[];
    var i = 0;
    for (final m in mesi) {
      for (; i < date.length && date[i].isBefore(m.fine); i++) {
        final giorno = date[i];
        if (giorno == inizio) continue;
        saldo += giorni[giorno]!;
        if (saldo < minimo) {
          minimo = saldo;
          giornoMinimo = giorno;
        }
        if (c.avvisa && saldo < 0) sottoZeroDal ??= giorno;
      }
      fineMese.add(saldo);
    }
    return PrevisioneConto(
      conto: c,
      fineMese: fineMese,
      minimo: minimo,
      giornoMinimo: giornoMinimo,
      sottoZeroDal: sottoZeroDal,
      voci: voci(c),
    );
  }

  final previsti = [for (final c in conti) prevedi(c)];
  return PrevisioneSaldo(
    oggi: inizio,
    conti: previsti,
    stimate: stimate,
    senzaImporto: senzaImporto,
    mesi: [
      for (final (i, m) in mesi.indexed)
        PrevisioneMese(
          mese: m,
          entrate: entrate[m] ?? 0,
          uscite: uscite[m] ?? 0,
          saldo: previsti.fold(0, (s, c) => s + c.fineMese[i]),
        ),
    ],
  );
}

/// Media degli [importi], arrotondata al centesimo (a metà, lontano da zero).
int mediaImporti(List<int> importi) {
  final totale = importi.fold(0, (s, i) => s + i);
  final n = importi.length;
  final media = (totale.abs() * 2 + n) ~/ (n * 2);
  return totale < 0 ? -media : media;
}
