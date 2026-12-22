// SPDX-License-Identifier: GPL-3.0-or-later
/// Logica del budget a base zero, indipendente dal database.
///
/// Regole:
/// - un movimento senza categoria (e che non è un trasferimento tra conti) è
///   denaro "Da assegnare": un'entrata lo aumenta, un'uscita lo riduce;
/// - assegnare denaro a una categoria lo toglie da "Da assegnare";
/// - il disponibile di una categoria è riportato + assegnato + attività del
///   mese, dove l'attività è la somma (con segno) dei movimenti della categoria;
/// - a fine mese il disponibile positivo passa al mese successivo; quello
///   negativo (categoria sforata) segue la [GestioneSforamento] della
///   categoria: di norma la categoria riparte da zero e lo sforamento viene
///   tolto da "Da assegnare" del mese successivo, oppure resta nella
///   categoria e ne riduce il disponibile del mese successivo;
/// - i trasferimenti tra conti non toccano né le categorie né "Da assegnare";
/// - un movimento diviso tra più categorie conta una volta sola, parte per
///   parte ([ripartisci]);
/// - un'entrata da assegnare può valere per il mese della sua data oppure per
///   il mese successivo ([MovimentoBudget.meseSuccessivo]): lo stipendio che
///   arriva a fine mese si spende il mese dopo.
///
/// Ne segue la regola di controllo, valida per ogni mese considerando i
/// movimenti fino alla sua fine:
///
///     totale dei conti = somma dei disponibili + Da assegnare
///                        + entrate già arrivate per il mese dopo
///
/// Tutti gli importi sono in centesimi interi.
library;

import 'lingua.dart';
import 'mese.dart';

/// Cosa succede a fine mese al disponibile negativo di una categoria.
enum GestioneSforamento {
  /// La categoria riparte da zero e lo sforamento viene sottratto da
  /// "Da assegnare" del mese successivo. È il comportamento predefinito.
  daAssegnare,

  /// Lo sforamento passa al mese successivo nella categoria stessa, che parte
  /// in negativo; "Da assegnare" non cambia.
  categoria,
}

/// Un movimento di denaro su un conto, ridotto a ciò che serve al budget.
class MovimentoBudget {
  const MovimentoBudget({
    required this.data,
    required this.importo,
    this.categoriaId,
    this.trasferimento = false,
    this.meseSuccessivo = false,
    this.saldoIniziale = false,
  });

  final DateTime data;

  /// Centesimi, negativi per le uscite.
  final int importo;

  /// Categoria di spesa; `null` per le entrate da assegnare.
  final String? categoriaId;

  /// Vero per le due metà di un trasferimento tra conti.
  final bool trasferimento;

  /// Vero se il movimento da assegnare conta nel mese dopo quello della sua
  /// data ("Da assegnare: mese prossimo"). Vale solo senza categoria e fuori
  /// dai trasferimenti tra conti del budget.
  final bool meseSuccessivo;

  /// Vero per il saldo iniziale di un conto: conta in "Da assegnare", ma non
  /// è né un'entrata del mese né una spesa.
  final bool saldoIniziale;

  /// Mese in cui il movimento conta per il budget e per i report.
  Mese get mese {
    final m = Mese.di(data);
    return meseSuccessivo && categoriaId == null && !trasferimento
        ? m.successivo
        : m;
  }
}

/// Quanto di un movimento va a una categoria; `null` vuol dire senza
/// categoria.
typedef ImportoCategoria = ({String? categoriaId, int importo});

/// Una parte da scrivere in un movimento diviso tra più categorie.
class NuovaParte {
  const NuovaParte({
    required this.categoriaId,
    required this.importo,
    this.nota,
  });

  final String categoriaId;

  /// Centesimi, con il segno del totale.
  final int importo;
  final String? nota;
}

/// Perché delle parti non possono dividere un movimento.
enum ErroreParti {
  /// Il totale è zero.
  totaleZero,

  /// Meno di due parti.
  menoDiDue,

  /// Una parte a zero o con il segno diverso dal totale.
  segnoDiverso,

  /// La somma delle parti non è il totale.
  sommaDiversa,
}

/// Perché [parti] non possono dividere un movimento di [totale] centesimi,
/// o `null` se vanno bene: almeno due, nessuna a zero, tutte con il segno del
/// totale e con somma pari al totale. Il testo per l'utente lo dà
/// `OperazioneNonConsentita`.
ErroreParti? erroreParti(int totale, List<NuovaParte> parti) {
  if (totale == 0) return ErroreParti.totaleZero;
  if (parti.length < 2) return ErroreParti.menoDiDue;
  if (parti.any((p) => p.importo == 0 || p.importo.sign != totale.sign)) {
    return ErroreParti.segnoDiverso;
  }
  if (parti.fold(0, (s, p) => s + p.importo) != totale) {
    return ErroreParti.sommaDiversa;
  }
  return null;
}

/// Gli importi per categoria di un movimento: lui stesso se non è diviso,
/// altrimenti le sue [parti]. È l'unico modo in cui Budget e Report leggono
/// le categorie, così nulla conta due volte.
///
/// La somma restituita è sempre [importo]: se le parti non tornano (due
/// dispositivi che modificano la stessa transazione), la differenza resta
/// senza categoria e i conti continuano a quadrare.
List<ImportoCategoria> ripartisci({
  required String? categoriaId,
  required int importo,
  Iterable<ImportoCategoria> parti = const [],
}) {
  if (parti.isEmpty) return [(categoriaId: categoriaId, importo: importo)];
  final resto = importo - parti.fold<int>(0, (s, p) => s + p.importo);
  return [...parti, if (resto != 0) (categoriaId: null, importo: resto)];
}

/// Denaro assegnato a una categoria in un mese.
class Assegnazione {
  const Assegnazione({
    required this.categoriaId,
    required this.mese,
    required this.importo,
  });

  final String categoriaId;
  final Mese mese;
  final int importo;
}

/// Obiettivo di risparmio di una categoria.
class Obiettivo {
  const Obiettivo({required this.importo, this.scadenza});

  /// Importo da raggiungere nel disponibile della categoria.
  final int importo;

  /// Ultimo mese utile, compreso; `null` se non c'è scadenza.
  final Mese? scadenza;
}

/// Situazione di un obiettivo in un mese.
class StatoObiettivo {
  const StatoObiettivo({
    required this.obiettivo,
    required this.mancante,
    required this.percentuale,
    required this.quotaMensile,
    this.quotaDalMeseSuccessivo = false,
  });

  final Obiettivo obiettivo;

  /// Vero se la quota parte dal mese dopo quello considerato (raccolta
  /// chiusa dal pagamento nel mese).
  final bool quotaDalMeseSuccessivo;

  /// Quanto manca per arrivare all'importo (mai negativo).
  final int mancante;

  /// Avanzamento da 0 a 100, arrotondato per difetto.
  final int percentuale;

  /// Quanto assegnare ogni mese, a partire da quello considerato, per
  /// arrivare all'importo entro la scadenza; `null` se non c'è scadenza.
  final int? quotaMensile;

  bool get raggiunto => mancante == 0;
}

/// Riga del budget di una categoria in un mese.
class VoceBudget {
  const VoceBudget({
    required this.categoriaId,
    required this.riportato,
    required this.assegnato,
    required this.attivita,
    this.obiettivo,
  });

  final String categoriaId;

  /// Disponibile ereditato dal mese precedente. È negativo solo se la
  /// categoria era sforata e usa [GestioneSforamento.categoria].
  final int riportato;

  final int assegnato;

  /// Somma con segno dei movimenti del mese: negativa se si è speso.
  final int attivita;

  final StatoObiettivo? obiettivo;

  /// Spesa netta del mese, positiva: è il contrario dell'attività.
  int get speso => -attivita;

  int get disponibile => riportato + assegnato + attivita;

  bool get sforata => disponibile < 0;

  /// Speso del mese superiore a quanto assegnato nel mese. Serve una spesa
  /// reale: con assegnato negativo (soldi spostati) e speso 0 non è uno
  /// sforamento.
  bool get spesoOltreAssegnato => speso > 0 && speso > assegnato;
}

/// Budget di un mese.
class RiepilogoBudget {
  RiepilogoBudget({
    required this.mese,
    required this.voci,
    required this.daAssegnare,
    this.entrateMese = 0,
    this.saldiIniziali = 0,
    this.usciteSenzaCategoria = 0,
    this.numeroUsciteSenzaCategoria = 0,
    this.sforamentoMesePrecedente = 0,
    this.rimastoMesePrecedente = 0,
    this.assegnatoMese = 0,
  });

  final Mese mese;

  /// Una voce per categoria, nello stesso ordine delle categorie ricevute.
  final List<VoceBudget> voci;

  /// Denaro ancora da assegnare; negativo se si è assegnato più di quanto c'è.
  final int daAssegnare;

  /// Entrate da assegnare che contano nel mese (saldi iniziali compresi).
  final int entrateMese;

  /// Parte di [entrateMese] fatta di saldi iniziali (negativa se prevalgono i
  /// debiti). Serve solo a mostrarla a parte.
  final int saldiIniziali;

  /// Parte di [entrateMese] fatta di uscite senza categoria (zero o negativo):
  /// riducono "Da assegnare" e di norma sono una dimenticanza. Serve solo a
  /// mostrarle a parte; non cambia nessun calcolo.
  final int usciteSenzaCategoria;

  /// Quante sono le uscite di [usciteSenzaCategoria].
  final int numeroUsciteSenzaCategoria;

  /// Entrate del mese senza saldi iniziali e uscite senza categoria.
  int get entrateSole => entrateMese - saldiIniziali - usciteSenzaCategoria;

  /// Sforamenti del mese precedente sottratti a "Da assegnare" (zero o
  /// negativo): solo le categorie con la regola predefinita.
  final int sforamentoMesePrecedente;

  /// "Da assegnare" che restava alla fine del mese precedente, prima dei suoi
  /// sforamenti. Vale sempre: rimasto + sforamenti + entrate − assegnato del
  /// mese (di tutte le categorie) = [daAssegnare].
  final int rimastoMesePrecedente;

  /// Assegnato nel mese a tutte le categorie.
  final int assegnatoMese;

  late final Map<String, VoceBudget> _perId = {
    for (final v in voci) v.categoriaId: v,
  };

  VoceBudget? voce(String categoriaId) => _perId[categoriaId];

  int get totaleAssegnato => voci.fold(0, (s, v) => s + v.assegnato);
  int get totaleSpeso => voci.fold(0, (s, v) => s + v.speso);
  int get totaleDisponibile => voci.fold(0, (s, v) => s + v.disponibile);

  Iterable<VoceBudget> get sforate => voci.where((v) => v.sforata);
}

/// Calcola il budget di [mese].
///
/// [categorie] sono gli id delle categorie da riportare, nell'ordine voluto;
/// [obiettivi] associa a una categoria il suo obiettivo; [sforamento] indica
/// come trattare gli sforamenti delle categorie che non usano quello
/// predefinito ([GestioneSforamento.daAssegnare]). I movimenti
/// successivi a [mese] e le assegnazioni dei mesi successivi sono ignorati.
RiepilogoBudget calcolaBudget({
  required Mese mese,
  required List<String> categorie,
  required Iterable<Assegnazione> assegnazioni,
  required Iterable<MovimentoBudget> movimenti,
  Map<String, Obiettivo> obiettivi = const {},
  Map<String, GestioneSforamento> sforamento = const {},
}) => calcolaBudgetMesi(
  primo: mese,
  quanti: 1,
  viste: [categorie],
  assegnazioni: assegnazioni,
  movimenti: movimenti,
  obiettivi: obiettivi,
  sforamento: sforamento,
).single.single;

/// Budget di [quanti] mesi consecutivi da [primo], calcolati in una sola
/// passata sui dati: il risultato di ogni mese è identico a quello di
/// [calcolaBudget] per quel mese.
///
/// Ogni elemento di [viste] è un elenco di categorie da riportare (per
/// esempio le visibili e le nascoste); per ogni mese si ottiene un
/// [RiepilogoBudget] per vista, nello stesso ordine. Gli [obiettivi] valgono
/// per le categorie di tutte le viste.
List<List<RiepilogoBudget>> calcolaBudgetMesi({
  required Mese primo,
  required int quanti,
  required List<List<String>> viste,
  required Iterable<Assegnazione> assegnazioni,
  required Iterable<MovimentoBudget> movimenti,
  Map<String, Obiettivo> obiettivi = const {},
  Map<String, GestioneSforamento> sforamento = const {},
}) {
  assert(quanti > 0);
  var ultimo = primo;
  for (var i = 1; i < quanti; i++) {
    ultimo = ultimo.successivo;
  }

  // Assegnato, attività ed entrate per mese e categoria, fino all'ultimo
  // mese richiesto.
  final assegnato = <int, Map<String, int>>{};
  final attivita = <int, Map<String, int>>{};
  final assegnatoMese = <int, int>{};
  final entrateMese = <int, int>{};
  final saldiIniziali = <int, int>{};
  final usciteSenzaCat = <int, int>{};
  final numeroUsciteSenzaCat = <int, int>{};
  int? primoMese;

  void segnaMese(int chiave) {
    if (primoMese == null || chiave < primoMese!) primoMese = chiave;
  }

  for (final a in assegnazioni) {
    if (a.mese > ultimo) continue;
    final chiave = a.mese.chiave;
    assegnatoMese[chiave] = (assegnatoMese[chiave] ?? 0) + a.importo;
    final perCategoria = assegnato.putIfAbsent(chiave, () => {});
    perCategoria[a.categoriaId] =
        (perCategoria[a.categoriaId] ?? 0) + a.importo;
    segnaMese(chiave);
  }

  for (final m in movimenti) {
    if (m.trasferimento) continue;
    final meseMovimento = m.mese;
    if (meseMovimento > ultimo) continue;
    final chiave = meseMovimento.chiave;
    final id = m.categoriaId;
    if (id == null) {
      // Le entrate non segnano il primo mese: contano solo nei totali.
      entrateMese[chiave] = (entrateMese[chiave] ?? 0) + m.importo;
      if (m.saldoIniziale) {
        saldiIniziali[chiave] = (saldiIniziali[chiave] ?? 0) + m.importo;
      } else if (m.importo < 0) {
        usciteSenzaCat[chiave] = (usciteSenzaCat[chiave] ?? 0) + m.importo;
        numeroUsciteSenzaCat[chiave] = (numeroUsciteSenzaCat[chiave] ?? 0) + 1;
      }
    } else {
      final perCategoria = attivita.putIfAbsent(chiave, () => {});
      perCategoria[id] = (perCategoria[id] ?? 0) + m.importo;
      segnaMese(chiave);
    }
  }

  // Totali di entrate e assegnato fino a [primo] escluso: i mesi prima di
  // quelli con categorie contano solo qui.
  var entrate = 0;
  var totaleAssegnato = 0;
  for (final e in entrateMese.entries) {
    if (e.key < primo.chiave) entrate += e.value;
  }
  for (final e in assegnatoMese.entries) {
    if (e.key < primo.chiave) totaleAssegnato += e.value;
  }

  // Si scorrono i mesi dal primo con dati all'ultimo richiesto, portando
  // avanti il disponibile positivo e accumulando gli sforamenti dei mesi
  // chiusi.
  final idCategorie = <String>{
    for (final v in viste) ...v,
    for (final m in assegnato.values) ...m.keys,
    for (final m in attivita.values) ...m.keys,
  };
  final riportato = {for (final id in idCategorie) id: 0};
  var sforamentiChiusi = 0;
  var sforamentoPrecedente = 0;

  void chiudiMese(Mese m) {
    sforamentoPrecedente = 0;
    for (final id in idCategorie) {
      final disponibile =
          riportato[id]! +
          (assegnato[m.chiave]?[id] ?? 0) +
          (attivita[m.chiave]?[id] ?? 0);
      if (disponibile < 0 && sforamento[id] != GestioneSforamento.categoria) {
        sforamentiChiusi += disponibile;
        sforamentoPrecedente += disponibile;
        riportato[id] = 0;
      } else {
        riportato[id] = disponibile;
      }
    }
  }

  if (primoMese != null) {
    for (var m = Mese.daChiave(primoMese!); m < primo; m = m.successivo) {
      chiudiMese(m);
    }
  }

  final risultato = <List<RiepilogoBudget>>[];
  var mese = primo;
  for (var i = 0; i < quanti; i++) {
    if (i > 0) {
      final precedente = mese;
      mese = mese.successivo;
      // Un mese prima del primo con dati non chiude nulla: come in
      // [calcolaBudget], gli sforamenti partono dal primo mese con dati.
      if (primoMese != null && precedente.chiave >= primoMese!) {
        chiudiMese(precedente);
      } else {
        sforamentoPrecedente = 0;
      }
    }
    final entrateDelMese = entrateMese[mese.chiave] ?? 0;
    final assegnatoDelMese = assegnatoMese[mese.chiave] ?? 0;
    entrate += entrateDelMese;
    totaleAssegnato += assegnatoDelMese;

    risultato.add([
      for (final categorie in viste)
        RiepilogoBudget(
          mese: mese,
          voci: [
            for (final id in categorie)
              _voce(id, mese, riportato[id]!, assegnato, attivita, obiettivi),
          ],
          daAssegnare: entrate - totaleAssegnato + sforamentiChiusi,
          entrateMese: entrateDelMese,
          saldiIniziali: saldiIniziali[mese.chiave] ?? 0,
          usciteSenzaCategoria: usciteSenzaCat[mese.chiave] ?? 0,
          numeroUsciteSenzaCategoria: numeroUsciteSenzaCat[mese.chiave] ?? 0,
          assegnatoMese: assegnatoDelMese,
          sforamentoMesePrecedente: sforamentoPrecedente,
          rimastoMesePrecedente:
              entrate -
              entrateDelMese -
              (totaleAssegnato - assegnatoDelMese) +
              (sforamentiChiusi - sforamentoPrecedente),
        ),
    ]);
  }
  return risultato;
}

VoceBudget _voce(
  String id,
  Mese mese,
  int riportato,
  Map<int, Map<String, int>> assegnato,
  Map<int, Map<String, int>> attivita,
  Map<String, Obiettivo> obiettivi,
) {
  final voce = VoceBudget(
    categoriaId: id,
    riportato: riportato,
    assegnato: assegnato[mese.chiave]?[id] ?? 0,
    attivita: attivita[mese.chiave]?[id] ?? 0,
  );
  final obiettivo = obiettivi[id];
  if (obiettivo == null) return voce;
  return VoceBudget(
    categoriaId: id,
    riportato: voce.riportato,
    assegnato: voce.assegnato,
    attivita: voce.attivita,
    obiettivo: statoObiettivo(
      obiettivo: obiettivo,
      mese: mese,
      riportato: voce.riportato,
      attivita: voce.attivita,
      disponibile: voce.disponibile,
    ),
  );
}

/// Calcola lo stato di un obiettivo in [mese].
///
/// La quota mensile divide ciò che manca per i mesi da [mese] alla scadenza
/// compresi, arrotondando per eccesso al centesimo. Si parte da ciò che
/// mancava a inizio mese ([riportato]), così assegnare nel mese non cambia la
/// quota.
///
/// Se nel mese si è speso intaccando il riportato (l'[attivita] è negativa e
/// il [disponibile] è sceso sotto il riportato) si considera pagato ciò che si
/// accantonava: il mese del pagamento chiude la raccolta e la nuova parte dal
/// mese successivo, da ciò che resta ([disponibile]).
StatoObiettivo statoObiettivo({
  required Obiettivo obiettivo,
  required Mese mese,
  required int riportato,
  int attivita = 0,
  required int disponibile,
}) {
  final mancante = obiettivo.importo - disponibile;
  final percentuale = obiettivo.importo <= 0
      ? 100
      : (disponibile <= 0
            ? 0
            : (disponibile >= obiettivo.importo
                  ? 100
                  : disponibile * 100 ~/ obiettivo.importo));

  int? quota;
  final scadenza = obiettivo.scadenza;
  final pagato = attivita < 0 && disponibile < riportato;
  if (scadenza != null) {
    final daCoprire = pagato
        ? obiettivo.importo - disponibile
        : obiettivo.importo - riportato;
    final mesi = (pagato ? mese.successivo : mese).mesiFinoA(scadenza);
    if (daCoprire <= 0) {
      quota = 0;
    } else if (mesi == 0) {
      quota = mancante < 0 ? 0 : mancante;
    } else {
      quota = (daCoprire + mesi - 1) ~/ mesi;
    }
  }

  return StatoObiettivo(
    obiettivo: obiettivo,
    mancante: mancante < 0 ? 0 : mancante,
    percentuale: percentuale,
    quotaMensile: quota,
    quotaDalMeseSuccessivo: scadenza != null && pagato,
  );
}

/// Da dove prendere l'importo quando si assegna "come in passato".
enum RiferimentoAssegnazione {
  /// Lo stesso importo assegnato nel mese precedente.
  mesePrecedente,

  /// La media di quanto assegnato nei tre mesi precedenti.
  mediaTreMesi,
}

/// Importo da assegnare in [mese] secondo [riferimento], dato [storico]
/// (assegnato per mese di una categoria).
///
/// La media divide sempre per tre: un mese senza assegnazione conta come
/// zero. Si arrotonda al centesimo più vicino; a metà strada si va verso
/// l'importo più grande in valore assoluto (100,005 € diventa 100,01 €).
int importoDaStorico(
  Map<Mese, int> storico,
  Mese mese,
  RiferimentoAssegnazione riferimento,
) {
  switch (riferimento) {
    case RiferimentoAssegnazione.mesePrecedente:
      return storico[mese.precedente] ?? 0;
    case RiferimentoAssegnazione.mediaTreMesi:
      var somma = 0;
      var m = mese;
      for (var i = 0; i < 3; i++) {
        m = m.precedente;
        somma += storico[m] ?? 0;
      }
      return dividiArrotondando(somma, 3);
  }
}

/// Divisione intera arrotondata al più vicino, metà lontano da zero.
int dividiArrotondando(int dividendo, int divisore) {
  assert(divisore > 0);
  final quoziente = (dividendo.abs() * 2 + divisore) ~/ (divisore * 2);
  return dividendo < 0 ? -quoziente : quoziente;
}

/// Assegnato di "Come lo speso": quanto si è speso; zero se i rimborsi
/// superano le spese.
int comeLoSpeso(int speso) => speso > 0 ? speso : 0;

/// Come riempire l'assegnato di un mese con "Riempi il budget".
enum RiempimentoBudget {
  /// Lo stesso assegnato del mese precedente.
  assegnatoMesePrecedente,

  /// Pari alla spesa del mese precedente.
  spesaMesePrecedente,

  /// Media della spesa dei 3 mesi precedenti.
  mediaSpesaTreMesi,

  /// Media della spesa dei 12 mesi precedenti.
  mediaSpesaAnno,

  /// Totale delle uscite ricorrenti programmate nel mese.
  ricorrenti,

  /// Quanto basta perché il disponibile sia zero.
  disponibileZero,

  /// Tutto a zero.
  azzera,
}

/// Importo da assegnare in [mese] pari alla media della spesa dei [mesi] mesi
/// precedenti, data la [spesa] di ogni mese (positiva; un mese mancante vale
/// zero). Si divide sempre per [mesi] e si arrotonda al centesimo più vicino,
/// a metà strada verso l'importo più grande (vedi [dividiArrotondando]).
int mediaSpesa(Map<Mese, int> spesa, Mese mese, int mesi) {
  var somma = 0;
  var m = mese;
  for (var i = 0; i < mesi; i++) {
    m = m.precedente;
    somma += spesa[m] ?? 0;
  }
  return dividiArrotondando(somma, mesi);
}

/// Quota di [parte] sul [totale] assegnato, in formato italiano con un
/// decimale («58,8%»), calcolata sui centesimi interi. Senza un totale
/// positivo, o con una parte negativa, non c'è niente da mostrare: `null`.
String? quotaAssegnato(int parte, int totale) {
  if (totale <= 0 || parte < 0) return null;
  final millesimi = (parte * 1000 + totale ~/ 2) ~/ totale;
  return '${millesimi ~/ 10}${Lingua.inglese ? '.' : ','}${millesimi % 10}%';
}

/// Suggerisce da quali categorie prelevare per coprire [daCoprire] centesimi
/// (positivo). [disponibili] elenca, nell'ordine voluto, il disponibile
/// positivo di ciascuna categoria: si prende prima da quelle con più
/// disponibile, senza mai superarlo. Se la somma dei disponibili non basta si
/// prende tutto il possibile. Le categorie non toccate non compaiono.
Map<String, int> suggerisciCopertura(
  int daCoprire,
  Map<String, int> disponibili,
) {
  final ordine = disponibili.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final prelievi = <String, int>{};
  var resto = daCoprire;
  for (final e in ordine) {
    if (resto <= 0) break;
    final q = e.value < resto ? e.value : resto;
    prelievi[e.key] = q;
    resto -= q;
  }
  return prelievi;
}
