// SPDX-License-Identifier: GPL-3.0-or-later
/// Database locale di DuckySaving, gestito con Drift su SQLite.
///
/// Gli id sono UUID testuali e non numeri progressivi: quando arriverà la
/// sincronizzazione, dispositivi diversi potranno creare righe senza
/// scontrarsi sugli id. Gli importi sono centesimi interi.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/saldo_banca.dart';
import '../core/andamento.dart';
import '../core/budget.dart';
import '../core/filtro_report.dart';
import '../core/mese.dart';
import '../core/movimenti_banca.dart';
import '../core/report.dart';
import '../core/ricorrenza.dart';
import '../core/semaforo.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'annulla.dart';
import 'giorno.dart';
import 'sincronizzazione.dart';

part 'database.g.dart';

enum TipoConto { corrente, deposito, contanti, cartaDiCredito }

/// Oltre questi giorni una transazione non legata alla banca non si
/// considera più in attesa di addebito.
const giorniAttesaBanca = 15;

@DataClassName('Conto')
class Conti extends Table {
  TextColumn get id => text()();
  TextColumn get nome => text().withLength(min: 1)();
  TextColumn get tipo => textEnum<TipoConto>()();
  IntColumn get ordine => integer().withDefault(const Constant(0))();
  BoolColumn get chiuso => boolean().withDefault(const Constant(false))();

  /// Quando il conto è stato chiuso; `null` per i conti chiusi prima che la
  /// data si salvasse (e per quelli importati già chiusi).
  DateTimeColumn get chiusoIl => dateTime().nullable()();

  /// Conto fuori budget (investimenti, prestiti, crediti verso altri): il
  /// saldo si segue, ma i suoi movimenti non toccano categorie, "Da
  /// assegnare" e Report. Un trasferimento tra un conto nel budget e uno
  /// fuori conta, sul lato nel budget, come un'uscita o un'entrata.
  BoolColumn get fuoriBudget => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GruppoCategorie')
class GruppiCategorie extends Table {
  TextColumn get id => text()();
  TextColumn get nome => text().withLength(min: 1)();
  IntColumn get ordine => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('Categoria')
class Categorie extends Table {
  TextColumn get id => text()();
  TextColumn get gruppoId => text().references(GruppiCategorie, #id)();
  TextColumn get nome => text().withLength(min: 1)();
  IntColumn get ordine => integer().withDefault(const Constant(0))();
  BoolColumn get nascosta => boolean().withDefault(const Constant(false))();

  /// Importo dell'obiettivo in centesimi, se la categoria ne ha uno.
  IntColumn get obiettivoImporto => integer().nullable()();

  /// Scadenza dell'obiettivo come chiave `aaaamm` (vedi [Mese.chiave]).
  IntColumn get obiettivoScadenza => integer().nullable()();

  /// Dove finisce lo sforamento a fine mese.
  TextColumn get sforamento => textEnum<GestioneSforamento>().withDefault(
    Constant(GestioneSforamento.daAssegnare.name),
  )();

  /// Spesa fissa (affitto, rate, bollette): resta fuori dai colori del
  /// calendario dei giorni nel Report.
  BoolColumn get spesaFissa => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Denaro assegnato a una categoria in un mese: una riga per coppia.
@DataClassName('AssegnazioneMese')
@TableIndex(name: 'idx_assegnazioni_mese', columns: {#mese})
class Assegnazioni extends Table {
  TextColumn get categoriaId => text().references(Categorie, #id)();

  /// Chiave `aaaamm` del mese.
  IntColumn get mese => integer()();
  IntColumn get importo => integer()();

  @override
  Set<Column> get primaryKey => {categoriaId, mese};
}

@DataClassName('Transazione')
@TableIndex(name: 'idx_transazioni_data', columns: {#data})
@TableIndex(name: 'idx_transazioni_conto_data', columns: {#contoId, #data})
@TableIndex(
  name: 'idx_transazioni_categoria_data',
  columns: {#categoriaId, #data},
)
@TableIndex(name: 'idx_transazioni_trasferimento', columns: {#trasferimentoId})
class Transazioni extends Table {
  TextColumn get id => text()();
  TextColumn get contoId => text().references(Conti, #id)();

  /// Giorno di calendario, testo `AAAA-MM-GG` (`giorno.dart`).
  TextColumn get data => text().map(const ConvertitoreGiorno())();

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  IntColumn get importo => integer()();
  TextColumn get beneficiario => text().nullable()();

  /// Categoria di spesa. `null` per le entrate da assegnare e per i
  /// trasferimenti.
  TextColumn get categoriaId => text().nullable().references(Categorie, #id)();
  TextColumn get nota => text().nullable()();
  BoolColumn get riconciliata => boolean().withDefault(const Constant(false))();

  /// Id comune alle due metà di un trasferimento tra conti.
  TextColumn get trasferimentoId => text().nullable()();

  /// Vero per il saldo con cui si apre un conto: va in "Da assegnare" come
  /// un'entrata, ma il Report non lo conta tra le entrate.
  BoolColumn get saldoIniziale =>
      boolean().withDefault(const Constant(false))();

  /// Ricorrenza che ha generato la transazione, se c'è. Non è una chiave
  /// esterna: eliminando la ricorrenza le transazioni già inserite restano.
  TextColumn get ricorrenzaId => text().nullable()();

  /// Per un'entrata da assegnare (senza categoria): vero se conta nel mese
  /// dopo quello della sua data, "Da assegnare: mese prossimo".
  BoolColumn get meseSuccessivo =>
      boolean().withDefault(const Constant(false))();

  /// Id del movimento della banca da cui viene (o a cui è stata abbinata),
  /// per non importarlo due volte (BANCHE.md, punto 5).
  TextColumn get idEsterno => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Parte di una transazione divisa tra più categorie (schema 17). Una
/// transazione è divisa se ha delle parti: la sua categoria è nulla, non è un
/// trasferimento né un saldo iniziale e la somma delle parti è il suo
/// importo. Chi legge le categorie passa da
/// [DatabaseDuckySaving.importiPerCategoria].
@DataClassName('ParteTransazione')
@TableIndex(name: 'idx_parti_transazione', columns: {#transazioneId})
@TableIndex(name: 'idx_parti_categoria', columns: {#categoriaId})
class PartiTransazione extends Table {
  TextColumn get id => text()();

  /// Eliminando la transazione se ne vanno anche le parti. Il controllo è
  /// rimandato alla fine dell'operazione: così l'annulla può rimettere le
  /// righe in qualunque ordine.
  TextColumn get transazioneId => text().references(
    Transazioni,
    #id,
    onDelete: KeyAction.cascade,
    initiallyDeferred: true,
  )();

  /// L'app scrive sempre una categoria; resta nulla solo se la categoria è
  /// stata eliminata su un altro dispositivo.
  TextColumn get categoriaId => text().nullable().references(Categorie, #id)();

  /// Centesimi, con il segno della transazione.
  IntColumn get importo => integer()();
  TextColumn get nota => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Conto della banca collegato a un conto dell'app (BANCHE.md, punto 4).
/// Nessun segreto qui: chiave, id dell'app e sessione stanno nel portachiavi
/// del dispositivo.
@DataClassName('CollegamentoBanca')
class CollegamentiBanca extends Table {
  /// `identification_hash` del conto lato Enable Banking: resta uguale
  /// anche rinnovando il consenso, mentre l'`uid` cambia a ogni sessione e
  /// sta nel portachiavi.
  TextColumn get id => text()();
  TextColumn get contoId => text().references(Conti, #id)();

  /// Nome della banca (ASPSP), per esempio "ING".
  TextColumn get banca => text()();

  /// Nome o IBAN del conto bancario, per riconoscerlo.
  TextColumn get descrizione => text()();
  DateTimeColumn get scadenzaConsenso => dateTime()();
  DateTimeColumn get ultimoScarico => dateTime().nullable()();

  /// Data di partenza: i movimenti precedenti non si importano, perché il
  /// passato è già registrato a mano. `null` = tutto quello che la banca dà.
  TextColumn get dataInizio =>
      text().nullable().map(const ConvertitoreGiorno())();

  /// Vero quando l'utente ha scelto la data di partenza ("Tutto" o una
  /// data); prima del primo scarico l'app la chiede.
  BoolColumn get inizioScelto => boolean().withDefault(const Constant(false))();

  /// Posizione scelta a mano nell'elenco «Conti collegati» (si trascina);
  /// a parità, per descrizione.
  IntColumn get ordine => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Regola: beneficiario o causale che contiene [testo] → categoria.
@DataClassName('RegolaCategoria')
class RegoleBeneficiario extends Table {
  TextColumn get id => text()();
  TextColumn get testo => text()();
  TextColumn get categoriaId => text().references(Categorie, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Movimento della banca che potrebbe essere una di più transazioni inserite
/// a mano: resta qui, fuori dal budget, finché l'utente non sceglie nella
/// lista "Da abbinare" se è una di esse o un movimento nuovo.
@DataClassName('MovimentoDaAbbinare')
class MovimentiDaAbbinare extends Table {
  TextColumn get id => text()();
  TextColumn get contoId => text().references(Conti, #id)();

  /// Id del movimento della banca, come [Transazioni.idEsterno].
  TextColumn get idEsterno => text()();
  TextColumn get data => text().map(const ConvertitoreGiorno())();

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  IntColumn get importo => integer()();
  TextColumn get beneficiario => text().nullable()();
  TextColumn get causale => text().nullable()();

  /// Id delle transazioni candidate, separati da virgole, dalla più vicina.
  TextColumn get candidati => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Che fine ha fatto un movimento scaricato dalla banca ([StoricoBanca]).
enum EsitoBanca {
  /// Abbinato a una transazione scritta a mano (o da foglio).
  abbinataManuale,

  /// Abbinato a una transazione creata da una ricorrente.
  abbinataRicorrente,

  /// Aggiunto al registro come transazione nuova.
  nuova,

  /// In attesa nella lista "Da abbinare".
  daAbbinare,

  /// Scartato dalla lista "Da abbinare": non entra nel registro.
  ignorato,

  /// Già nel registro prima dello storico (versione 13): non si sa se era
  /// nuovo o abbinato a una spesa scritta a mano.
  registrato,
}

/// Storico dei movimenti scaricati dalle banche, uno per movimento: dove è
/// finito ([esito]) e a quale transazione è legato. Un movimento è unico per
/// conto e [idEsterno].
@DataClassName('MovimentoStorico')
class StoricoBanca extends Table {
  TextColumn get id => text()();

  /// Conto dell'app; senza vincolo, così lo storico non blocca nulla.
  TextColumn get contoId => text()();
  TextColumn get idEsterno => text()();

  /// Banca del collegamento al momento dello scarico (ING, Webank…).
  TextColumn get banca => text().nullable()();
  TextColumn get data => text().map(const ConvertitoreGiorno())();

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  IntColumn get importo => integer()();
  TextColumn get beneficiario => text().nullable()();
  TextColumn get causale => text().nullable()();
  TextColumn get esito => textEnum<EsitoBanca>()();

  /// Transazione legata; può non esistere più se è stata eliminata.
  TextColumn get transazioneId => text().nullable()();

  /// Quando è stato scaricato; `null` per le righe ricostruite.
  DateTimeColumn get scaricatoIl => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Transazione che si ripete: a ogni scadenza l'app la inserisce nel
/// registro oppure, se non è [Ricorrenze.automatica], prepara una transazione
/// da confermare (vedi [DatabaseDuckySaving.generaRicorrenti]).
@DataClassName('Ricorrenza')
class Ricorrenze extends Table {
  TextColumn get id => text()();
  TextColumn get tipo => textEnum<TipoMovimento>()();

  /// Centesimi, sempre positivi: il segno dipende da [tipo]. Zero vuol dire
  /// "importo variabile": si scrive a ogni conferma (lo stipendio, le
  /// bollette).
  IntColumn get importo => integer()();
  TextColumn get contoId => text().references(Conti, #id)();

  /// Conto di arrivo, solo per i trasferimenti.
  TextColumn get versoContoId => text().nullable().references(Conti, #id)();
  TextColumn get beneficiario => text().nullable()();
  TextColumn get categoriaId => text().nullable().references(Categorie, #id)();
  TextColumn get nota => text().nullable()();
  TextColumn get frequenza => textEnum<Frequenza>()();

  /// Prima scadenza della serie; le altre si contano da qui.
  TextColumn get inizio => text().map(const ConvertitoreGiorno())();

  /// Ultimo giorno in cui può cadere una scadenza, se la serie finisce.
  TextColumn get fine => text().nullable().map(const ConvertitoreGiorno())();

  /// Scadenze già preparate (o inserite), contate da [inizio].
  IntColumn get generate => integer().withDefault(const Constant(0))();

  /// Se vero, alla scadenza la transazione entra da sola nel registro;
  /// altrimenti va tra quelle da confermare.
  BoolColumn get automatica => boolean().withDefault(const Constant(true))();

  /// Senza categoria: le transazioni inserite valgono per il mese dopo la
  /// loro data (vedi [Transazioni.meseSuccessivo]).
  BoolColumn get meseSuccessivo =>
      boolean().withDefault(const Constant(false))();

  /// In pausa: le scadenze non si preparano e non contano nelle previsioni.
  /// Alla ripresa le volte passate nel frattempo si saltano (schema 15).
  BoolColumn get inPausa => boolean().withDefault(const Constant(false))();

  /// Importo variabile preso dalla banca (schema 19): senza [importo], la
  /// ricorrente non inserisce un promemoria a zero; quando lo scarico porta
  /// un movimento dello stesso conto e segno entro [giorniAbbinamento]
  /// giorni dalla scadenza, la transazione nasce con l'importo reale della
  /// banca. Se la banca non lo porta, resta la scadenza da confermare.
  BoolColumn get importoDaBanca =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Scadenza arrivata di una ricorrenza, in attesa di conferma: finché non
/// viene confermata non è una transazione e non conta in saldi e Budget.
@DataClassName('ScadenzaInAttesa')
class ScadenzeInAttesa extends Table {
  TextColumn get id => text()();
  TextColumn get ricorrenzaId => text().references(Ricorrenze, #id)();
  TextColumn get data => text().map(const ConvertitoreGiorno())();

  @override
  Set<Column> get primaryKey => {id};
}

/// Una scadenza da confermare con la sua ricorrenza.
class RigaDaConfermare {
  const RigaDaConfermare({required this.scadenza, required this.ricorrenza});

  final ScadenzaInAttesa scadenza;
  final RigaRicorrenza ricorrenza;
}

/// Una ricorrenza con i nomi che servono a mostrarla e la prossima scadenza.
class RigaRicorrenza {
  const RigaRicorrenza({
    required this.ricorrenza,
    required this.conto,
    this.versoConto,
    this.categoria,
    this.prossima,
  });

  final Ricorrenza ricorrenza;
  final String conto;
  final String? versoConto;
  final String? categoria;

  /// Prossima scadenza da inserire; `null` se la serie è finita.
  final DateTime? prossima;

  /// Importo con il segno del registro (uscite negative).
  int get importoConSegno => ricorrenza.tipo == TipoMovimento.uscita
      ? -ricorrenza.importo
      : ricorrenza.importo;
}

/// Saldo di un conto, diviso tra parte riconciliata e da riconciliare.
class SaldoConto {
  const SaldoConto({
    required this.conto,
    required this.riconciliato,
    required this.daRiconciliare,
  });

  final Conto conto;
  final int riconciliato;
  final int daRiconciliare;

  int get saldo => riconciliato + daRiconciliare;
}

/// Perché un'operazione è stata rifiutata.
enum MotivoRifiuto {
  gruppoSenzaNome,
  destinazioneAltroGruppo,
  gruppoConMovimenti,
  contoGiaChiuso,

  /// Argomento: numero di ricorrenti (int).
  contoConRicorrenti,

  /// Argomento: nome della banca (String).
  contoCollegatoABanca,
  saldoNonZero,
  destinazioneChiusa,
  trasferimentiNonSiDividono,
  contoFuoriBudgetSenzaCategorie,
  trasferimentoNonSiDivide,
  divisaCambiaLeParti,
  giaDivisa,
  partiTotaleZero,
  partiMenoDiDue,
  partiSegnoDiverso,
  partiSommaDiversa,

  /// Argomento: numero di ricorrenti attive (int).
  categoriaConRicorrenti,
}

/// Operazione rifiutata perché romperebbe i dati. Porta un codice
/// ([motivo]) e non un testo, così il messaggio segue la lingua della
/// schermata: [testo] per l'interfaccia, [messaggio] per la lingua corrente.
class OperazioneNonConsentita implements Exception {
  OperazioneNonConsentita(this.motivo, [this.argomento]);

  /// Il motivo di un [ErroreParti].
  OperazioneNonConsentita.parti(ErroreParti e)
    : motivo = switch (e) {
        ErroreParti.totaleZero => MotivoRifiuto.partiTotaleZero,
        ErroreParti.menoDiDue => MotivoRifiuto.partiMenoDiDue,
        ErroreParti.segnoDiverso => MotivoRifiuto.partiSegnoDiverso,
        ErroreParti.sommaDiversa => MotivoRifiuto.partiSommaDiversa,
      },
      argomento = null;

  final MotivoRifiuto motivo;
  final Object? argomento;

  /// Il testo per l'utente, nella lingua di [l].
  String testo(AppLocalizations l) => switch (motivo) {
    MotivoRifiuto.gruppoSenzaNome => l.rifGruppoSenzaNome,
    MotivoRifiuto.destinazioneAltroGruppo => l.rifDestinazioneAltroGruppo,
    MotivoRifiuto.gruppoConMovimenti => l.rifGruppoConMovimenti,
    MotivoRifiuto.contoGiaChiuso => l.rifContoGiaChiuso,
    MotivoRifiuto.contoConRicorrenti => l.rifContoConRicorrenti(
      argomento as int,
    ),
    MotivoRifiuto.contoCollegatoABanca => l.rifContoCollegatoABanca(
      argomento as String,
    ),
    MotivoRifiuto.saldoNonZero => l.rifSaldoNonZero,
    MotivoRifiuto.destinazioneChiusa => l.rifDestinazioneChiusa,
    MotivoRifiuto.trasferimentiNonSiDividono => l.rifTrasferimentiNonSiDividono,
    MotivoRifiuto.contoFuoriBudgetSenzaCategorie =>
      l.rifContoFuoriBudgetSenzaCategorie,
    MotivoRifiuto.trasferimentoNonSiDivide => l.rifTrasferimentoNonSiDivide,
    MotivoRifiuto.divisaCambiaLeParti => l.rifDivisaCambiaLeParti,
    MotivoRifiuto.giaDivisa => l.rifGiaDivisa,
    MotivoRifiuto.partiTotaleZero => l.rifPartiTotaleZero,
    MotivoRifiuto.partiMenoDiDue => l.rifPartiMenoDiDue,
    MotivoRifiuto.partiSegnoDiverso => l.rifPartiSegnoDiverso,
    MotivoRifiuto.partiSommaDiversa => l.rifPartiSommaDiversa,
    MotivoRifiuto.categoriaConRicorrenti => l.rifCategoriaConRicorrenti(
      argomento as int,
    ),
  };

  /// Il testo nella lingua corrente, per chi non ha un contesto.
  String get messaggio => testo(lCorrente);

  @override
  String toString() => messaggio;
}

/// Il file del budget è stato scritto da una versione più recente dell'app
/// ([versioneDelFile] contro [versioneDelProgramma]): non si apre e non si
/// tocca, perché una versione vecchia leggerebbe i dati nuovi a modo suo e
/// riporterebbe `user_version` indietro.
class BudgetDaVersionePiuNuova implements Exception {
  const BudgetDaVersionePiuNuova(
    this.versioneDelFile,
    this.versioneDelProgramma,
  );

  final int versioneDelFile;
  final int versioneDelProgramma;

  /// Il testo per l'utente, da tradurre con la lingua della schermata.
  String testo(AppLocalizations l) => l.budgetDaVersionePiuNuova;

  @override
  String toString() => testo(lCorrente);
}

/// Una categoria non si nasconde finché ha [attive] ricorrenti attive (né in
/// pausa né concluse).
class CategoriaConRicorrenti extends OperazioneNonConsentita {
  CategoriaConRicorrenti(this.attive)
    : super(MotivoRifiuto.categoriaConRicorrenti, attive);

  final int attive;
}

/// Riga del registro di un conto, con i nomi che servono a mostrarla.
class RigaRegistro {
  const RigaRegistro({
    required this.transazione,
    required this.conto,
    this.categoria,
    this.contoCollegato,
    this.parti = const [],
    this.nomiParti = const {},
    this.quota,
  });

  final Transazione transazione;

  /// Le parti, se la transazione è divisa tra più categorie.
  final List<ParteTransazione> parti;

  /// Nomi delle categorie delle [parti].
  final Map<String, String> nomiParti;

  /// Quando l'elenco mostra solo una categoria o un filtro, quanto della
  /// transazione divisa vi rientra.
  final int? quota;

  bool get divisa => parti.isNotEmpty;

  /// Importo che conta nell'elenco in cui si trova la riga.
  int get importo => quota ?? transazione.importo;

  /// Gli importi per categoria (vedi [ripartisci]).
  List<ImportoCategoria> get voci => ripartisci(
    categoriaId: transazione.categoriaId,
    importo: transazione.importo,
    parti: [
      for (final p in parti) (categoriaId: p.categoriaId, importo: p.importo),
    ],
  );

  RigaRegistro conQuota(int? quota) => RigaRegistro(
    transazione: transazione,
    conto: conto,
    categoria: categoria,
    contoCollegato: contoCollegato,
    parti: parti,
    nomiParti: nomiParti,
    quota: quota,
  );

  /// Per le esportazioni: una riga per categoria, ognuna con il suo importo e
  /// la nota della parte (o quella della transazione). Una riga non divisa
  /// resta com'è.
  List<RigaRegistro> perCategoria() {
    if (!divisa) return [this];
    RigaRegistro riga(String? categoriaId, int importo, String? nota) =>
        RigaRegistro(
          transazione: transazione.copyWith(
            categoriaId: Value(categoriaId),
            importo: importo,
            nota: Value(nota ?? transazione.nota),
          ),
          conto: conto,
          categoria: categoriaId == null ? null : nomiParti[categoriaId],
          contoCollegato: contoCollegato,
        );
    final resto =
        transazione.importo - parti.fold<int>(0, (s, p) => s + p.importo);
    return [
      for (final p in parti) riga(p.categoriaId, p.importo, p.nota),
      if (resto != 0) riga(null, resto, null),
    ];
  }

  /// Nome del conto della transazione.
  final String conto;

  /// Nome della categoria, se la transazione ne ha una; per una divisa
  /// "Divisa: …" con i nomi delle categorie.
  final String? categoria;

  /// Per un trasferimento, il nome dell'altro conto.
  final String? contoCollegato;

  bool get trasferimento => transazione.trasferimentoId != null;
}

/// Report di un periodo con i nomi di gruppi e categorie e l'assegnato.
class DatiReport {
  const DatiReport({
    required this.report,
    required this.nomiCategorie,
    this.nomiGruppi = const {},
    this.gruppi = const [],
    this.assegnato = const {},
    this.uscitePerConto = const {},
    this.nomiConti = const {},
    this.daAssegnare,
  });

  final Report report;

  /// "Da assegnare" del Budget alla fine del periodo; `null` con un filtro,
  /// che non si può applicare ai soldi già disponibili.
  final int? daAssegnare;

  /// Per ogni conto nel budget, le uscite nette di ogni categoria nel
  /// periodo (chiave `null`: uscite senza categoria).
  final Map<String, Map<String?, int>> uscitePerConto;

  /// Nome di ogni conto per id.
  final Map<String, String> nomiConti;

  /// Flusso delle uscite: conti → gruppi → categorie.
  FlussoUscite get flussoUscite =>
      calcolaFlussoUscite(gruppi: gruppi, perConto: uscitePerConto);

  /// Nome di ogni categoria per id, anche delle categorie nascoste.
  final Map<String, String> nomiCategorie;

  /// Nome di ogni gruppo per id.
  final Map<String, String> nomiGruppi;

  /// Tutti i gruppi con le loro categorie (anche nascoste), nell'ordine del
  /// Budget.
  final List<({String gruppoId, List<String> categorie})> gruppi;

  /// Assegnato a ogni categoria nei mesi del periodo.
  final Map<String, int> assegnato;

  String nome(VoceReport voce, String senza) =>
      nomiCategorie[voce.categoriaId] ?? senza;

  String nomeCategoria(String? id, String senza) => nomiCategorie[id] ?? senza;

  String nomeGruppo(String? id, String senza) => nomiGruppi[id] ?? senza;

  /// Entrate del periodo divise per gruppi secondo [misura]. Per l'assegnato
  /// contano anche i soldi già disponibili, così il resto è il "Da assegnare"
  /// del Budget.
  Distribuzione distribuzione(MisuraReport misura) => switch (misura) {
    MisuraReport.assegnato => _conGiaDisponibili(
      distribuisci(entrate: report.entrate, gruppi: gruppi, importi: assegnato),
    ),
    MisuraReport.speso => distribuisci(
      entrate: report.entrate,
      gruppi: gruppi,
      importi: {
        for (final v in report.perCategoria)
          if (v.categoriaId != null) v.categoriaId!: v.uscite,
      },
      senzaCategoria: report.perCategoria
          .where((v) => v.categoriaId == null)
          .fold(0, (s, v) => s + v.uscite),
    ),
  };

  Distribuzione _conGiaDisponibili(Distribuzione d) {
    final resto = daAssegnare;
    if (resto == null) return d;
    return Distribuzione(
      entrate: d.entrate,
      gruppi: d.gruppi,
      giaDisponibili: resto + d.totale - d.entrate,
    );
  }
}

/// Dati dei report su più mesi: la tabella delle entrate e delle uscite
/// (che dà anche l'andamento della spesa) e il patrimonio.
class DatiAndamento {
  const DatiAndamento({
    required this.tabella,
    required this.patrimonio,
    required this.nomiCategorie,
    required this.nomiGruppi,
  });

  final TabellaMensile tabella;

  /// Patrimonio alla fine di ogni mese della tabella, su tutti i conti.
  final List<PatrimonioMese> patrimonio;

  final Map<String, String> nomiCategorie;
  final Map<String, String> nomiGruppi;

  String nomeCategoria(String? id, String senza) => nomiCategorie[id] ?? senza;

  String nomeGruppo(String? id, String senza) => nomiGruppi[id] ?? senza;
}

/// Spesa per beneficiario in un periodo, con le transazioni di ognuno.
/// Beneficiario già usato, proposto nel modulo della transazione.
class BeneficiarioNoto {
  const BeneficiarioNoto({
    required this.nome,
    required this.categoriaId,
    required this.volte,
  });

  final String nome;

  /// Categoria dell'ultima transazione che ne ha una.
  final String? categoriaId;

  /// Transazioni con questo beneficiario.
  final int volte;
}

class DatiBeneficiari {
  const DatiBeneficiari({required this.voci, required this.righe});

  /// Dal beneficiario con più spesa.
  final List<SpesaBeneficiario> voci;

  /// Transazioni di ogni beneficiario per [SpesaBeneficiario.chiave], dalla
  /// più recente.
  final Map<String, List<RigaRegistro>> righe;

  int get totale => voci.fold(0, (s, v) => s + v.uscite);
}

@DriftDatabase(
  tables: [
    Conti,
    GruppiCategorie,
    Categorie,
    Assegnazioni,
    Transazioni,
    PartiTransazione,
    Ricorrenze,
    ScadenzeInAttesa,
    CollegamentiBanca,
    RegoleBeneficiario,
    MovimentiDaAbbinare,
    StoricoBanca,
  ],
)
class DatabaseDuckySaving extends _$DatabaseDuckySaving {
  DatabaseDuckySaving(super.e);

  // Si apre attraverso ArchivioBudget (archivio_budget.dart): un file per
  // budget nella cartella dei dati dell'app.

  static const _uuid = Uuid();

  /// Registro per annullare le modifiche (`annulla.dart`).
  late final RegistroAnnulla annulla = RegistroAnnulla(this);

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, da, a) async {
      // Drift chiama onUpgrade anche quando la versione del file è più alta
      // (e scrive `user_version` solo dopo che la migrazione è riuscita):
      // un errore qui lascia il file com'era.
      if (da > a) throw BudgetDaVersionePiuNuova(da, a);
      // Ogni passo si può rifare: una tabella creata in questa stessa
      // migrazione ha già le colonne nuove, e una migrazione interrotta a
      // metà ne ha aggiunte solo alcune.
      Future<void> aggiungi(TableInfo tabella, GeneratedColumn colonna) async {
        final c = await customSelect(
          'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
          variables: [
            Variable(tabella.actualTableName),
            Variable(colonna.name),
          ],
        ).get();
        if (c.isEmpty) await m.addColumn(tabella, colonna);
      }

      if (da < 2) {
        await aggiungi(transazioni, transazioni.saldoIniziale);
        // Prima della versione 2 il saldo iniziale si riconosceva solo dal
        // beneficiario che l'app gli dava.
        await (update(transazioni)..where(
              (t) =>
                  t.beneficiario.equals('Saldo iniziale') &
                  t.categoriaId.isNull() &
                  t.trasferimentoId.isNull(),
            ))
            .write(const TransazioniCompanion(saldoIniziale: Value(true)));
      }
      if (da < 3) {
        await aggiungi(categorie, categorie.spesaFissa);
        // Si parte dalle categorie del gruppo "Spese fisse", se c'è.
        final fisse = await (select(
          gruppiCategorie,
        )..where((g) => g.nome.equals('Spese fisse'))).get();
        for (final g in fisse) {
          await (update(categorie)..where((c) => c.gruppoId.equals(g.id)))
              .write(const CategorieCompanion(spesaFissa: Value(true)));
        }
      }
      if (da < 4) {
        await aggiungi(transazioni, transazioni.ricorrenzaId);
        await m.createTable(ricorrenze);
      }
      if (da < 5) await m.createTable(scadenzeInAttesa);
      if (da < 6) await aggiungi(conti, conti.fuoriBudget);
      // Prima della versione 7 le ricorrenti erano tutte da confermare e
      // restano così; quelle nuove sono automatiche se non si sceglie
      // altrimenti. Sotto la versione 4 la tabella è appena stata creata e
      // ha già la colonna.
      if (da >= 4 && da < 7) {
        await aggiungi(ricorrenze, ricorrenze.automatica);
        await update(ricorrenze)
            .write(const RicorrenzeCompanion(automatica: Value(false)));
      }
      if (da < 8) {
        await aggiungi(transazioni, transazioni.meseSuccessivo);
        await aggiungi(ricorrenze, ricorrenze.meseSuccessivo);
      }
      if (da < 9) {
        await aggiungi(conti, conti.chiusoIl);
      }
      if (da < 10) {
        await aggiungi(transazioni, transazioni.idEsterno);
        await m.createTable(collegamentiBanca);
        await m.createTable(regoleBeneficiario);
      }
      if (da < 11) await m.createTable(movimentiDaAbbinare);
      if (da >= 10 && da < 12) {
        await aggiungi(collegamentiBanca, collegamentiBanca.dataInizio);
        await aggiungi(collegamentiBanca, collegamentiBanca.inizioScelto);
      }
      // Lo storico legge i collegamenti, che devono avere già tutte le colonne.
      if (da >= 10 && da < 18) {
        await aggiungi(collegamentiBanca, collegamentiBanca.ordine);
      }
      if (da < 13) {
        await m.createTable(storicoBanca);
        await _ricostruisciStorico();
      }
      if (da >= 10 && da < 14) await _conciliaAbbinateBanca();
      if (da < 15) {
        await aggiungi(ricorrenze, ricorrenze.inPausa);
      }
      if (da < 16) {
        // Solo un'ottimizzazione: nessuna regola dipende dagli indici.
        for (final indice in [
          idxTransazioniData,
          idxTransazioniContoData,
          idxTransazioniCategoriaData,
          idxTransazioniTrasferimento,
          idxAssegnazioniMese,
        ]) {
          await customStatement(
            indice.createStatementsByDialect.values.first.replaceFirst(
              'CREATE INDEX',
              'CREATE INDEX IF NOT EXISTS',
            ),
          );
        }
      }
      if (da < 17) {
        await m.createTable(partiTransazione);
        for (final indice in [idxPartiTransazione, idxPartiCategoria]) {
          await customStatement(
            indice.createStatementsByDialect.values.first.replaceFirst(
              'CREATE INDEX',
              'CREATE INDEX IF NOT EXISTS',
            ),
          );
        }
        await RegistroSinc(this).rileggi(partiTransazione.actualTableName);
      }
      if (da >= 10 && da < 18) {
        // L'ordine dei collegamenti era per descrizione: si parte da lì.
        await aggiungi(collegamentiBanca, collegamentiBanca.ordine);
        final attuali = await (select(
          collegamentiBanca,
        )..orderBy([(c) => OrderingTerm(expression: c.descrizione)])).get();
        for (final (i, c) in attuali.indexed) {
          await (update(collegamentiBanca)..where((x) => x.id.equals(c.id)))
              .write(CollegamentiBancaCompanion(ordine: Value(i)));
        }
      }
      // Sotto la versione 4 la tabella è appena stata creata con la colonna.
      if (da >= 4 && da < 19) {
        await aggiungi(ricorrenze, ricorrenze.importoDaBanca);
      }
      if (da < 20) await _soloGiorni(da);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await annulla.prepara();
      // Dopo una migrazione i trigger della sincronizzazione devono coprire
      // le tabelle nuove anche se ora è spenta.
      if (details.hadUpgrade) await RegistroSinc(this).prepara();
    },
  );

  /// Colonne-giorno (`giorno.dart`) per tabella. Le altre date sono istanti.
  static const _colonneGiorno = {
    'transazioni': ['data'],
    'ricorrenze': ['inizio', 'fine'],
    'scadenze_in_attesa': ['data'],
    'movimenti_da_abbinare': ['data'],
    'storico_banca': ['data'],
    'collegamenti_banca': ['data_inizio'],
  };

  /// [_colonneGiorno] per la sincronizzazione (`_applicaUna`).
  static Map<String, List<String>> get colonneGiorno => _colonneGiorno;

  /// Schema 20: le colonne-giorno passano dal formato vecchio
  /// (`2027-01-01T00:00:00.000 +01:00`) a `AAAA-MM-GG`, le prime 10 lettere,
  /// che sono già il giorno scelto. Prima una copia verificata del file; poi
  /// tutto in una transazione, con i trigger della sincronizzazione fermi
  /// come in `_applica`: ogni dispositivo converte da sé i propri dati, e
  /// nulla parte verso gli altri. Si può rifare: tocca solo i testi lunghi.
  Future<void> _soloGiorni(int da) async {
    await _copiaPrimaDelloSchema20(da);
    final sinc = (await customSelect(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'sinc_info'",
    ).get()).isNotEmpty;
    await transaction(() async {
      if (sinc) {
        await customStatement(
          "INSERT INTO sinc_info (chiave, valore) VALUES ('applica', '1') "
          'ON CONFLICT (chiave) DO UPDATE SET valore = excluded.valore',
        );
      }
      for (final MapEntry(key: tabella, value: colonne)
          in _colonneGiorno.entries) {
        for (final c in colonne) {
          await customStatement(
            'UPDATE $tabella SET $c = substr($c, 1, 10) WHERE length($c) > 10',
          );
        }
      }
      if (sinc) {
        await customStatement("DELETE FROM sinc_info WHERE chiave = 'applica'");
      }
    });
  }

  /// Copia del database prima dello schema 20, in
  /// `backup/<file>/prima-dello-schema-20.sqlite` accanto al file: non
  /// rientra nei backup giornalieri e non si cancella da sola. Si verifica
  /// (integrità, versione, righe) prima di toccare i dati; se non riesce la
  /// migrazione si ferma. Un budget protetto resta cifrato con la stessa
  /// chiave. Se la copia c'è già (tentativo interrotto), si tiene quella.
  Future<void> _copiaPrimaDelloSchema20(int da) async {
    final file = (await customSelect(
      "SELECT file FROM pragma_database_list WHERE name = 'main'",
    ).getSingle()).read<String>('file');
    if (file.isEmpty) return; // Database in memoria.
    final origine = File(file);
    final nome = origine.uri.pathSegments.last.replaceFirst(
      RegExp(r'\.sqlite$'),
      '',
    );
    final cartella = Directory('${origine.parent.path}/backup/$nome');
    final copia = File('${cartella.path}/prima-dello-schema-20.sqlite');
    if (copia.existsSync()) return;
    cartella.createSync(recursive: true);
    final temporaneo = File('${copia.path}.tmp');
    if (temporaneo.existsSync()) temporaneo.deleteSync();
    var collegata = false;
    try {
      await customStatement('VACUUM INTO ?', [temporaneo.path]);
      await customStatement('ATTACH DATABASE ? AS copia', [temporaneo.path]);
      collegata = true;
      final controllo = await customSelect('PRAGMA copia.quick_check')
          .getSingle();
      final versione = await customSelect('PRAGMA copia.user_version')
          .getSingle();
      if (controllo.data.values.single != 'ok' ||
          versione.data.values.single != da) {
        throw StateError('Copia prima dello schema 20 non valida.');
      }
      for (final tabella in _colonneGiorno.keys) {
        final n = await customSelect(
          'SELECT (SELECT count(*) FROM main.$tabella) AS a, '
          '(SELECT count(*) FROM copia.$tabella) AS b',
        ).getSingle();
        if (n.read<int>('a') != n.read<int>('b')) {
          throw StateError('Copia prima dello schema 20 incompleta.');
        }
      }
      await customStatement('DETACH DATABASE copia');
      collegata = false;
      temporaneo.renameSync(copia.path);
    } catch (_) {
      if (collegata) await customStatement('DETACH DATABASE copia');
      if (temporaneo.existsSync()) temporaneo.deleteSync();
      rethrow;
    }
  }

  // ---------------------------------------------------------------------
  // Creazione

  Future<String> creaConto(
    String nome,
    TipoConto tipo, {
    int ordine = 0,
    bool fuoriBudget = false,
    bool chiuso = false,
  }) async {
    final id = _uuid.v4();
    await into(conti).insert(
      ContiCompanion.insert(
        id: id,
        nome: nome,
        tipo: tipo,
        ordine: Value(ordine),
        fuoriBudget: Value(fuoriBudget),
        chiuso: Value(chiuso),
      ),
    );
    return id;
  }

  Future<String> creaGruppo(String nome, {int ordine = 0}) async {
    final id = _uuid.v4();
    await into(gruppiCategorie).insert(
      GruppiCategorieCompanion.insert(
        id: id,
        nome: nome,
        ordine: Value(ordine),
      ),
    );
    return id;
  }

  Future<String> creaCategoria(
    String gruppoId,
    String nome, {
    int ordine = 0,
    Obiettivo? obiettivo,
    GestioneSforamento sforamento = GestioneSforamento.daAssegnare,
    bool spesaFissa = false,
  }) async {
    final id = _uuid.v4();
    await into(categorie).insert(
      CategorieCompanion.insert(
        id: id,
        gruppoId: gruppoId,
        nome: nome,
        ordine: Value(ordine),
        obiettivoImporto: Value(obiettivo?.importo),
        obiettivoScadenza: Value(obiettivo?.scadenza?.chiave),
        sforamento: Value(sforamento),
        spesaFissa: Value(spesaFissa),
      ),
    );
    return id;
  }

  /// Cambia il nome di una categoria (lo storico lo segue: punta all'id).
  Future<void> rinominaCategoria(String categoriaId, String nome) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(nome: Value(nome)),
      );

  /// Cambia il nome di un gruppo di categorie. Il nome non può essere vuoto.
  Future<void> rinominaGruppo(String gruppoId, String nome) async {
    final pulito = nome.trim();
    if (pulito.isEmpty) {
      throw OperazioneNonConsentita(MotivoRifiuto.gruppoSenzaNome);
    }
    await (update(gruppiCategorie)..where((g) => g.id.equals(gruppoId))).write(
      GruppiCategorieCompanion(nome: Value(pulito)),
    );
  }

  /// Quanti movimenti legano le categorie di [gruppoId]: transazioni,
  /// assegnazioni, ricorrenze e regole per beneficiario.
  Future<int> movimentiDelGruppo(String gruppoId) async {
    final ids = await _categorieDelGruppo(gruppoId);
    if (ids.isEmpty) return 0;
    final t = await (select(
      transazioni,
    )..where((x) => x.categoriaId.isIn(ids))).get();
    final a = await (select(
      assegnazioni,
    )..where((x) => x.categoriaId.isIn(ids))).get();
    final r = await (select(
      ricorrenze,
    )..where((x) => x.categoriaId.isIn(ids))).get();
    final g = await (select(
      regoleBeneficiario,
    )..where((x) => x.categoriaId.isIn(ids))).get();
    final p = await (select(
      partiTransazione,
    )..where((x) => x.categoriaId.isIn(ids))).get();
    return t.length + a.length + r.length + g.length + p.length;
  }

  Future<List<String>> _categorieDelGruppo(String gruppoId) async => [
    for (final c in await (select(
      categorie,
    )..where((c) => c.gruppoId.equals(gruppoId))).get())
      c.id,
  ];

  /// Elimina il gruppo [gruppoId] con le sue categorie. Transazioni,
  /// assegnazioni (sommate, mese per mese, a quelle già presenti),
  /// ricorrenze e regole per beneficiario passano a [destinazioneId], che
  /// deve essere una categoria di un altro gruppo. Se il gruppo non ha
  /// movimenti la destinazione non serve. Tutto in una sola transazione.
  Future<void> eliminaGruppo(
    String gruppoId, {
    String? destinazioneId,
  }) => transaction(() async {
    final ids = await _categorieDelGruppo(gruppoId);
    if (ids.isNotEmpty && destinazioneId != null) {
      final dest = await (select(
        categorie,
      )..where((c) => c.id.equals(destinazioneId))).getSingleOrNull();
      if (dest == null || dest.gruppoId == gruppoId) {
        throw OperazioneNonConsentita(MotivoRifiuto.destinazioneAltroGruppo);
      }
    }
    if (destinazioneId == null && await movimentiDelGruppo(gruppoId) > 0) {
      throw OperazioneNonConsentita(MotivoRifiuto.gruppoConMovimenti);
    }
    if (destinazioneId != null && ids.isNotEmpty) {
      await (update(transazioni)..where((x) => x.categoriaId.isIn(ids))).write(
        TransazioniCompanion(categoriaId: Value(destinazioneId)),
      );
      await (update(partiTransazione)..where((x) => x.categoriaId.isIn(ids)))
          .write(PartiTransazioneCompanion(categoriaId: Value(destinazioneId)));
      await (update(ricorrenze)..where((x) => x.categoriaId.isIn(ids))).write(
        RicorrenzeCompanion(categoriaId: Value(destinazioneId)),
      );
      await (update(
        regoleBeneficiario,
      )..where((x) => x.categoriaId.isIn(ids))).write(
        RegoleBeneficiarioCompanion(categoriaId: Value(destinazioneId)),
      );
      final righe = await (select(
        assegnazioni,
      )..where((x) => x.categoriaId.isIn(ids))).get();
      for (final r in righe) {
        final esistente =
            await (select(assegnazioni)..where(
                  (x) =>
                      x.categoriaId.equals(destinazioneId) &
                      x.mese.equals(r.mese),
                ))
                .getSingleOrNull();
        await (delete(assegnazioni)..where(
              (x) =>
                  x.categoriaId.equals(r.categoriaId) & x.mese.equals(r.mese),
            ))
            .go();
        await into(assegnazioni).insertOnConflictUpdate(
          AssegnazioniCompanion.insert(
            categoriaId: destinazioneId,
            mese: r.mese,
            importo: r.importo + (esistente?.importo ?? 0),
          ),
        );
      }
    }
    await (delete(categorie)..where((c) => c.gruppoId.equals(gruppoId))).go();
    await (delete(gruppiCategorie)..where((g) => g.id.equals(gruppoId))).go();
  });

  /// Nasconde [categoriaId] dal Budget e dalle scelte, o la ripristina.
  /// Transazioni, assegnazioni e importi restano dove sono. Per nasconderla
  /// non devono esserci ricorrenze che la usano.
  Future<void> impostaNascosta(
    String categoriaId,
    bool nascosta, {
    DateTime? oggi,
  }) async {
    if (nascosta) {
      final attive = (await ricorrentiAttive(categoriaId, oggi: oggi)).length;
      // Quelle in pausa o concluse non impediscono di nasconderla.
      if (attive > 0) throw CategoriaConRicorrenti(attive);
    }
    await (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
      CategorieCompanion(nascosta: Value(nascosta)),
    );
  }

  /// Ricorrenti di [categoriaId] che preparano ancora delle scadenze: né in
  /// pausa né concluse.
  Future<List<Ricorrenza>> ricorrentiAttive(
    String categoriaId, {
    DateTime? oggi,
  }) async => [
    for (final r in await (select(
      ricorrenze,
    )..where((r) => r.categoriaId.equals(categoriaId))).get())
      if (!r.inPausa &&
          prossimaScadenza(
                inizio: r.inizio,
                frequenza: r.frequenza,
                generate: r.generate,
                fine: r.fine,
              ) !=
              null)
        r,
  ];

  /// Categorie nascoste con il loro gruppo, nell'ordine del Budget.
  Future<List<(GruppoCategorie, Categoria)>> categorieNascoste() async {
    final query =
        select(categorie).join([
            innerJoin(
              gruppiCategorie,
              gruppiCategorie.id.equalsExp(categorie.gruppoId),
            ),
          ])
          ..where(categorie.nascosta)
          ..orderBy([
            OrderingTerm(expression: gruppiCategorie.ordine),
            OrderingTerm(expression: categorie.ordine),
          ]);
    return [
      for (final r in await query.get())
        (r.readTable(gruppiCategorie), r.readTable(categorie)),
    ];
  }

  /// Chiude un conto: sparisce dalla barra e dalle scelte, lo storico resta.
  /// Il saldo deve essere zero; altrimenti [trasferisciA] indica il conto
  /// aperto che riceve il saldo (con un trasferimento alla data [data]).
  /// Non si chiude un conto usato da ricorrenze o collegato a una banca.
  Future<void> chiudiConto(
    String contoId, {
    String? trasferisciA,
    DateTime? data,
  }) => transaction(() async {
    final saldo = (await saldiConti()).firstWhere(
      (s) => s.conto.id == contoId,
      orElse: () => throw OperazioneNonConsentita(MotivoRifiuto.contoGiaChiuso),
    );
    final usi =
        await (select(ricorrenze)..where(
              (r) => r.contoId.equals(contoId) | r.versoContoId.equals(contoId),
            ))
            .get();
    if (usi.isNotEmpty) {
      throw OperazioneNonConsentita(
        MotivoRifiuto.contoConRicorrenti,
        usi.length,
      );
    }
    final banca = await _bancaDelConto(contoId);
    if (banca != null) {
      throw OperazioneNonConsentita(MotivoRifiuto.contoCollegatoABanca, banca);
    }
    if (saldo.saldo != 0) {
      if (trasferisciA == null || trasferisciA == contoId) {
        throw OperazioneNonConsentita(MotivoRifiuto.saldoNonZero);
      }
      final destinazione = await (select(
        conti,
      )..where((c) => c.id.equals(trasferisciA))).getSingleOrNull();
      if (destinazione == null || destinazione.chiuso) {
        throw OperazioneNonConsentita(MotivoRifiuto.destinazioneChiusa);
      }
      final giorno = data ?? DateTime.now();
      if (saldo.saldo > 0) {
        await aggiungiTrasferimento(
          daContoId: contoId,
          aContoId: trasferisciA,
          data: giorno,
          importo: saldo.saldo,
          nota: 'Chiusura conto',
        );
      } else {
        await aggiungiTrasferimento(
          daContoId: trasferisciA,
          aContoId: contoId,
          data: giorno,
          importo: -saldo.saldo,
          nota: 'Chiusura conto',
        );
      }
    }
    await (update(conti)..where((c) => c.id.equals(contoId))).write(
      ContiCompanion(
        chiuso: const Value(true),
        chiusoIl: Value(DateTime.now()),
      ),
    );
  });

  /// Riapre un conto chiuso: torna in fondo all'elenco dei conti.
  Future<void> riapriConto(String contoId) => transaction(() async {
    final ultimo =
        await (select(conti)
              ..orderBy([(c) => OrderingTerm.desc(c.ordine)])
              ..limit(1))
            .getSingle();
    await (update(conti)..where((c) => c.id.equals(contoId))).write(
      ContiCompanion(
        chiuso: const Value(false),
        chiusoIl: const Value(null),
        ordine: Value(ultimo.ordine + 1),
      ),
    );
  });

  /// Segna [categoriaId] come spesa fissa, o la toglie.
  Future<void> impostaSpesaFissa(String categoriaId, bool valore) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(spesaFissa: Value(valore)),
      );

  /// Sceglie come trattare a fine mese lo sforamento di [categoriaId].
  /// Vale per tutti i mesi, anche quelli già passati.
  Future<void> impostaSforamento(
    String categoriaId,
    GestioneSforamento sforamento,
  ) => (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
    CategorieCompanion(sforamento: Value(sforamento)),
  );

  /// Quanto è assegnato a [categoriaId] in [mese], letto adesso.
  Future<int> assegnatoDi(String categoriaId, Mese mese) async {
    final riga =
        await (select(assegnazioni)..where(
              (a) =>
                  a.categoriaId.equals(categoriaId) &
                  a.mese.equals(mese.chiave),
            ))
            .getSingleOrNull();
    return riga?.importo ?? 0;
  }

  /// Imposta quanto è assegnato a [categoriaId] in [mese], sostituendo il
  /// valore precedente. Assegnare zero toglie la riga.
  Future<void> assegna(String categoriaId, Mese mese, int importo) async {
    if (importo == 0) {
      await (delete(assegnazioni)..where(
            (a) =>
                a.categoriaId.equals(categoriaId) & a.mese.equals(mese.chiave),
          ))
          .go();
      return;
    }
    await into(assegnazioni).insertOnConflictUpdate(
      AssegnazioniCompanion.insert(
        categoriaId: categoriaId,
        mese: mese.chiave,
        importo: importo,
      ),
    );
  }

  /// «Copri eccesso»: toglie in [mese] da ogni categoria di [prelievi] il
  /// suo importo (positivo, in centesimi) dall'assegnato. Con [destinazione]
  /// la somma passa a quella categoria (copre uno sforamento); senza, torna
  /// in «Da assegnare» (copre un assegnato in eccesso). Una sola operazione,
  /// annullabile.
  Future<void> copriEccesso(
    Mese mese,
    Map<String, int> prelievi, {
    String? destinazione,
  }) => transaction(() async {
    var totale = 0;
    for (final MapEntry(key: id, value: q) in prelievi.entries) {
      if (q <= 0 || id == destinazione) continue;
      await assegna(id, mese, await assegnatoDi(id, mese) - q);
      totale += q;
    }
    if (destinazione != null && totale > 0) {
      await assegna(
        destinazione,
        mese,
        await assegnatoDi(destinazione, mese) + totale,
      );
    }
  });

  /// Cambia nome e tipo di un conto e, se indicato, se è fuori budget.
  Future<void> aggiornaConto(
    String contoId,
    String nome,
    TipoConto tipo, {
    bool? fuoriBudget,
  }) => (update(conti)..where((c) => c.id.equals(contoId))).write(
    ContiCompanion(
      nome: Value(nome),
      tipo: Value(tipo),
      fuoriBudget: Value.absentIfNull(fuoriBudget),
    ),
  );

  /// La transazione "Saldo iniziale" del conto, se c'è (la più vecchia).
  Future<Transazione?> saldoInizialeConto(String contoId) async {
    final righe =
        await (select(transazioni)
              ..where((t) => t.contoId.equals(contoId) & t.saldoIniziale)
              ..orderBy([(t) => OrderingTerm(expression: t.data)])
              ..limit(1))
            .get();
    return righe.isEmpty ? null : righe.first;
  }

  /// Imposta il saldo iniziale del conto alla data indicata: corregge la
  /// transazione "Saldo iniziale" se esiste, altrimenti la crea; con importo
  /// zero la toglie. Come ogni entrata senza categoria, il saldo iniziale va
  /// in "Da assegnare" del mese di [data] (se negativo, lo riduce).
  Future<void> impostaSaldoIniziale(
    String contoId,
    int importo,
    DateTime data,
  ) => transaction(() async {
    final attuale = await saldoInizialeConto(contoId);
    if (attuale == null) {
      if (importo == 0) return;
      await aggiungiTransazione(
        contoId: contoId,
        data: data,
        importo: importo,
        beneficiario: 'Saldo iniziale',
        riconciliata: true,
        saldoIniziale: true,
      );
    } else if (importo == 0) {
      await (delete(transazioni)..where((t) => t.id.equals(attuale.id))).go();
    } else {
      await (update(transazioni)..where((t) => t.id.equals(attuale.id))).write(
        TransazioniCompanion(
          importo: Value(importo),
          data: Value(_soloGiorno(data)),
        ),
      );
    }
  });

  /// Registra un'entrata o un'uscita su un conto. Senza [categoriaId]
  /// l'importo va (o viene tolto) da "Da assegnare", nel mese della [data]
  /// oppure, con [meseSuccessivo], in quello dopo. Con [parti] la transazione
  /// è divisa tra più categorie (vedi [impostaParti]).
  Future<String> aggiungiTransazione({
    required String contoId,
    required DateTime data,
    required int importo,
    String? categoriaId,
    String? beneficiario,
    String? nota,
    bool riconciliata = false,
    bool saldoIniziale = false,
    String? ricorrenzaId,
    bool meseSuccessivo = false,
    String? seme,
    List<NuovaParte> parti = const [],
  }) => transaction(() async {
    if (parti.isNotEmpty && categoriaId != null) {
      throw ArgumentError('Una transazione divisa non ha una categoria sua');
    }
    final id = seme == null ? _uuid.v4() : _idDa(seme);
    await into(transazioni).insert(
      TransazioniCompanion.insert(
        id: id,
        contoId: contoId,
        data: _soloGiorno(data),
        importo: importo,
        categoriaId: Value(categoriaId),
        beneficiario: Value(beneficiario),
        nota: Value(nota),
        riconciliata: Value(riconciliata),
        saldoIniziale: Value(saldoIniziale),
        ricorrenzaId: Value(ricorrenzaId),
        meseSuccessivo: Value(
          meseSuccessivo && categoriaId == null && !saldoIniziale,
        ),
      ),
    );
    if (parti.isNotEmpty) await impostaParti(id, parti);
    return id;
  });

  // ---------------------------------------------------------------------
  // Transazioni divise tra più categorie

  /// Le parti di una transazione divisa, nell'ordine in cui sono state
  /// scritte; vuoto se non è divisa.
  Future<List<ParteTransazione>> partiDi(String transazioneId) =>
      (select(partiTransazione)
            ..where((p) => p.transazioneId.equals(transazioneId))
            ..orderBy([
              (p) => OrderingTerm(
                expression: const CustomExpression<int>('rowid'),
              ),
            ]))
          .get();

  /// Divide la transazione in [parti] (vedi [erroreParti]), che sostituiscono
  /// la sua categoria. Con un elenco vuoto torna intera, nella categoria
  /// [categoriaId]. Non si dividono trasferimenti, saldi iniziali e
  /// transazioni dei conti fuori budget.
  Future<void> impostaParti(
    String transazioneId,
    List<NuovaParte> parti, {
    String? categoriaId,
  }) => transaction(() async {
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    if (parti.isNotEmpty) {
      if (t.trasferimentoId != null || t.saldoIniziale) {
        throw OperazioneNonConsentita(MotivoRifiuto.trasferimentiNonSiDividono);
      }
      await _controllaDivisione(t.contoId, t.importo, parti);
    }
    await _scriviParti(transazioneId, parti);
    await (update(transazioni)..where((x) => x.id.equals(transazioneId))).write(
      TransazioniCompanion(
        categoriaId: Value(parti.isEmpty ? categoriaId : null),
        meseSuccessivo: parti.isEmpty && categoriaId == null
            ? const Value.absent()
            : const Value(false),
      ),
    );
  });

  Future<void> _controllaDivisione(
    String contoId,
    int importo,
    List<NuovaParte> parti,
  ) async {
    final errore = erroreParti(importo, parti);
    if (errore != null) throw OperazioneNonConsentita.parti(errore);
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingle();
    if (conto.fuoriBudget) {
      throw OperazioneNonConsentita(
        MotivoRifiuto.contoFuoriBudgetSenzaCategorie,
      );
    }
  }

  /// Riusa le righe già presenti, così con la sincronizzazione le modifiche
  /// si uniscono campo per campo.
  Future<void> _scriviParti(
    String transazioneId,
    List<NuovaParte> parti,
  ) async {
    final vecchie = await partiDi(transazioneId);
    for (final (i, p) in parti.indexed) {
      final riga = PartiTransazioneCompanion(
        transazioneId: Value(transazioneId),
        categoriaId: Value(p.categoriaId),
        importo: Value(p.importo),
        nota: Value(p.nota),
      );
      if (i < vecchie.length) {
        await (update(
          partiTransazione,
        )..where((x) => x.id.equals(vecchie[i].id))).write(riga);
      } else {
        await into(partiTransazione)
            .insert(riga.copyWith(id: Value(_uuid.v4())));
      }
    }
    for (final v in vecchie.skip(parti.length)) {
      await (delete(partiTransazione)..where((x) => x.id.equals(v.id))).go();
    }
  }

  /// Le parti di tutte le transazioni divise, per id della transazione.
  Future<Map<String, List<ParteTransazione>>> _tutteLeParti() async {
    final perTransazione = <String, List<ParteTransazione>>{};
    final righe =
        await (select(partiTransazione)..orderBy([
              (p) => OrderingTerm(
                expression: const CustomExpression<int>('rowid'),
              ),
            ]))
            .get();
    for (final p in righe) {
      perTransazione.putIfAbsent(p.transazioneId, () => []).add(p);
    }
    return perTransazione;
  }

  /// Le parti di [t]; ignorate per un trasferimento o un saldo iniziale, che
  /// non si dividono (possono capitare solo unendo modifiche di due
  /// dispositivi).
  static List<ParteTransazione> _partiValide(
    Transazione t,
    Map<String, List<ParteTransazione>> parti,
  ) => t.trasferimentoId != null || t.saldoIniziale
      ? const []
      : parti[t.id] ?? const [];

  static List<Transazione> _espandi(
    Transazione t,
    List<ParteTransazione> parti,
  ) => parti.isEmpty
      ? [t]
      : [
          for (final v in ripartisci(
            categoriaId: t.categoriaId,
            importo: t.importo,
            parti: [
              for (final p in parti)
                (categoriaId: p.categoriaId, importo: p.importo),
            ],
          ))
            t.copyWith(
              categoriaId: Value(v.categoriaId),
              importo: v.importo,
              meseSuccessivo: false,
            ),
        ];

  /// Gli importi per categoria di [righe]: ogni transazione com'è, oppure, se
  /// è divisa, una riga per parte con la sua categoria e il suo importo. Sono
  /// righe di calcolo, con id ripetuti: non si salvano. Budget e Report
  /// leggono le categorie solo da qui.
  Future<List<Transazione>> importiPerCategoria(
    Iterable<Transazione> righe,
  ) async {
    final parti = await _tutteLeParti();
    return [for (final t in righe) ..._espandi(t, _partiValide(t, parti))];
  }

  /// "Divisa: …" con i nomi delle categorie, per ogni transazione divisa.
  Future<Map<String, String>> nomiDivise() async {
    final nomi = {for (final c in await select(categorie).get()) c.id: c.nome};
    return {
      for (final MapEntry(:key, :value) in (await _tutteLeParti()).entries)
        key: _nomeDivisa(value, nomi),
    };
  }

  static String _nomeDivisa(
    List<ParteTransazione> parti,
    Map<String, String> nomi,
  ) {
    final l = lCorrente;
    final categorie = {
      for (final p in parti) nomi[p.categoriaId] ?? l.senzaCategoria,
    };
    return l.divisaNome(categorie.join(', '));
  }

  /// Vero se la transazione ha una parte in una delle categorie [ids].
  Expression<bool> _conParteIn($TransazioniTable t, Iterable<String> ids) =>
      t.id.isInQuery(
        selectOnly(partiTransazione)
          ..addColumns([partiTransazione.transazioneId])
          ..where(partiTransazione.categoriaId.isIn(ids)),
      );

  /// Vero se la transazione non ha parti.
  Expression<bool> _intera($TransazioniTable t) => t.id.isNotInQuery(
    selectOnly(partiTransazione)..addColumns([partiTransazione.transazioneId]),
  );

  /// Sposta [importo] (positivo, o zero per un promemoria) da un conto
  /// all'altro. Crea due righe, una
  /// per conto, legate dallo stesso id di trasferimento, che viene restituito.
  Future<String> aggiungiTrasferimento({
    required String daContoId,
    required String aContoId,
    required DateTime data,
    required int importo,
    String? nota,
    String? ricorrenzaId,
    String? categoriaId,
    bool meseSuccessivo = false,
    String? seme,
  }) async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    if (daContoId == aContoId) {
      throw ArgumentError('Un trasferimento richiede due conti diversi');
    }
    final trasferimentoId = seme == null ? _uuid.v4() : _idDa(seme);
    await transaction(() async {
      final (:categoriaPer, :meseSuccessivoPer) = await _metaTrasferimento(
        daContoId,
        aContoId,
        categoriaId,
        meseSuccessivo,
      );
      for (final (conto, segno) in [(daContoId, -1), (aContoId, 1)]) {
        await into(transazioni).insert(
          TransazioniCompanion.insert(
            id: seme == null ? _uuid.v4() : _idDa('$seme/$segno'),
            contoId: conto,
            data: _soloGiorno(data),
            importo: segno * importo,
            categoriaId: Value(categoriaPer(conto)),
            nota: Value(nota),
            trasferimentoId: Value(trasferimentoId),
            ricorrenzaId: Value(ricorrenzaId),
            meseSuccessivo: Value(meseSuccessivoPer(conto)),
          ),
        );
      }
    });
    return trasferimentoId;
  }

  /// La categoria (o il mese successivo) di un trasferimento conta solo tra
  /// un conto nel budget e uno fuori: va sulla metà nel budget, dove è
  /// un'uscita o un'entrata vera.
  Future<
    ({
      String? Function(String conto) categoriaPer,
      bool Function(String conto) meseSuccessivoPer,
    })
  >
  _metaTrasferimento(
    String daContoId,
    String aContoId,
    String? categoriaId,
    bool meseSuccessivo,
  ) async {
    String? Function(String conto) categoriaPer = (_) => null;
    bool Function(String conto) meseSuccessivoPer = (_) => false;
    if (categoriaId != null || meseSuccessivo) {
      final fuori = {
        for (final c in await (select(
          conti,
        )..where((c) => c.id.isIn([daContoId, aContoId]))).get())
          c.id: c.fuoriBudget,
      };
      if (fuori[daContoId] != fuori[aContoId]) {
        categoriaPer = (conto) => fuori[conto] == false ? categoriaId : null;
        meseSuccessivoPer = (conto) =>
            meseSuccessivo && categoriaId == null && fuori[conto] == false;
      }
    }
    return (categoriaPer: categoriaPer, meseSuccessivoPer: meseSuccessivoPer);
  }

  Future<void> segnaRiconciliata(String transazioneId, {bool valore = true}) =>
      (update(transazioni)..where((t) => t.id.equals(transazioneId))).write(
        TransazioniCompanion(riconciliata: Value(valore)),
      );

  /// Imposta l'obiettivo di una categoria; `null` lo toglie.
  Future<void> impostaObiettivo(String categoriaId, Obiettivo? obiettivo) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(
          obiettivoImporto: Value(obiettivo?.importo),
          obiettivoScadenza: Value(obiettivo?.scadenza?.chiave),
        ),
      );

  /// Riordina le categorie: [ordine] elenca tutte le categorie, ciascuna
  /// con il gruppo a cui appartiene, nell'ordine voluto. Così una categoria
  /// trascinata sotto un altro gruppo cambia anche gruppo.
  Future<void> riordinaCategorie(
    List<({String categoriaId, String gruppoId})> ordine,
  ) => transaction(() async {
    for (final (i, voce) in ordine.indexed) {
      await (update(
        categorie,
      )..where((c) => c.id.equals(voce.categoriaId))).write(
        CategorieCompanion(gruppoId: Value(voce.gruppoId), ordine: Value(i)),
      );
    }
  });

  /// Riordina i conti: [ids] elenca gli id nell'ordine voluto (prima i
  /// conti nel budget, poi quelli fuori budget, come nella barra laterale).
  Future<void> riordinaConti(List<String> ids) => transaction(() async {
    for (final (i, id) in ids.indexed) {
      await (update(
        conti,
      )..where((c) => c.id.equals(id))).write(ContiCompanion(ordine: Value(i)));
    }
  });

  /// Riordina i gruppi di categorie: [ordine] elenca gli id dei gruppi
  /// nell'ordine voluto.
  Future<void> riordinaGruppi(List<String> ordine) => transaction(() async {
    for (final (i, id) in ordine.indexed) {
      await (update(gruppiCategorie)..where((g) => g.id.equals(id))).write(
        GruppiCategorieCompanion(ordine: Value(i)),
      );
    }
  });

  /// Assegna in [mese] a ognuna delle [categorieId] l'importo indicato da
  /// [riferimento] (mese precedente o media dei tre mesi precedenti),
  /// sostituendo quanto già assegnato.
  Future<void> assegnaDaStorico(
    Iterable<String> categorieId,
    Mese mese,
    RiferimentoAssegnazione riferimento,
  ) async {
    await assegnaImporti(
      await proposteDaStorico(categorieId, mese, riferimento),
      mese,
    );
  }

  /// Sostituisce l'assegnato di [mese] con gli [importi] per categoria, in
  /// una sola operazione.
  Future<void> assegnaImporti(Map<String, int> importi, Mese mese) =>
      transaction(() async {
        for (final MapEntry(key: id, value: importo) in importi.entries) {
          await assegna(id, mese, importo);
        }
      });

  /// Importi che [assegnaDaStorico] assegnerebbe, per categoria.
  Future<Map<String, int>> proposteDaStorico(
    Iterable<String> categorieId,
    Mese mese,
    RiferimentoAssegnazione riferimento,
  ) async {
    final ids = categorieId.toList();
    final primo = mese.precedente.precedente.precedente;
    final righe =
        await (select(assegnazioni)..where(
              (a) =>
                  a.categoriaId.isIn(ids) &
                  a.mese.isBetweenValues(primo.chiave, mese.precedente.chiave),
            ))
            .get();
    final storico = {for (final id in ids) id: <Mese, int>{}};
    for (final r in righe) {
      storico[r.categoriaId]![Mese.daChiave(r.mese)] = r.importo;
    }
    return {
      for (final id in ids)
        id: importoDaStorico(storico[id]!, mese, riferimento),
    };
  }

  /// Cosa cambierebbe "Riempi il budget" in [mese] per le [categorieId]:
  /// solo le categorie il cui assegnato diventa diverso.
  ///
  /// La spesa di una categoria è quella netta del mese (i rimborsi oltre la
  /// spesa contano zero), senza trasferimenti tra conti del budget. Le
  /// ricorrenti sono le sole uscite con categoria; quelle a importo variabile
  /// (zero) non contano.
  Future<List<({String categoriaId, int attuale, int nuovo})>>
  anteprimaRiempimento(
    Iterable<String> categorieId,
    Mese mese,
    RiempimentoBudget tipo,
  ) async {
    final ids = categorieId.toList();
    final attuali = {for (final id in ids) id: 0};
    for (final a
        in await (select(assegnazioni)..where(
              (a) => a.categoriaId.isIn(ids) & a.mese.equals(mese.chiave),
            ))
            .get()) {
      attuali[a.categoriaId] = a.importo;
    }
    final Map<String, int> nuovi;
    switch (tipo) {
      case RiempimentoBudget.assegnatoMesePrecedente:
        nuovi = await proposteDaStorico(
          ids,
          mese,
          RiferimentoAssegnazione.mesePrecedente,
        );
      case RiempimentoBudget.spesaMesePrecedente:
      case RiempimentoBudget.mediaSpesaTreMesi:
      case RiempimentoBudget.mediaSpesaAnno:
        final mesi = switch (tipo) {
          RiempimentoBudget.spesaMesePrecedente => 1,
          RiempimentoBudget.mediaSpesaTreMesi => 3,
          _ => 12,
        };
        final spesa = await _spesaPerCategoria(ids, mese, mesi);
        nuovi = {for (final id in ids) id: mediaSpesa(spesa[id]!, mese, mesi)};
      case RiempimentoBudget.ricorrenti:
        nuovi = {for (final id in ids) id: 0};
        for (final r in await select(ricorrenze).get()) {
          final id = r.categoriaId;
          if (r.inPausa ||
              r.tipo != TipoMovimento.uscita ||
              !nuovi.containsKey(id)) {
            continue;
          }
          final quante = scadenzeNelPeriodo(
            inizio: r.inizio,
            frequenza: r.frequenza,
            da: mese.inizio,
            a: DateTime(mese.fine.year, mese.fine.month, 0),
            fine: r.fine,
          ).length;
          nuovi[id!] = nuovi[id]! + quante * r.importo;
        }
      case RiempimentoBudget.disponibileZero:
        final riepilogo = await budgetDelMese(mese);
        nuovi = {
          for (final id in ids)
            id: switch (riepilogo.voce(id)) {
              final v? => v.assegnato - v.disponibile,
              null => attuali[id]!,
            },
        };
      case RiempimentoBudget.azzera:
        nuovi = {for (final id in ids) id: 0};
    }
    return [
      for (final id in ids)
        if (nuovi[id] != attuali[id])
          (categoriaId: id, attuale: attuali[id]!, nuovo: nuovi[id]!),
    ];
  }

  /// Applica [anteprimaRiempimento]: sostituisce l'assegnato di [mese] delle
  /// categorie che cambiano, in una sola operazione.
  Future<void> riempiBudget(
    Iterable<String> categorieId,
    Mese mese,
    RiempimentoBudget tipo,
  ) async {
    final cambi = await anteprimaRiempimento(categorieId, mese, tipo);
    await transaction(() async {
      for (final c in cambi) {
        await assegna(c.categoriaId, mese, c.nuovo);
      }
    });
  }

  /// Spesa netta (positiva) per categoria nei [mesi] mesi prima di [mese].
  Future<Map<String, Map<Mese, int>>> _spesaPerCategoria(
    List<String> ids,
    Mese mese,
    int mesi,
  ) async {
    var primo = mese;
    for (var i = 0; i < mesi; i++) {
      primo = primo.precedente;
    }
    final movimenti =
        await (select(transazioni)..where(
              (t) =>
                  (t.categoriaId.isIn(ids) | _conParteIn(t, ids)) &
                  t.data.dalGiorno(primo.inizio) &
                  t.data.primaDelGiorno(mese.inizio),
            ))
            .get();
    final regole = await _regoleBudget();
    final netto = {for (final id in ids) id: <Mese, int>{}};
    for (final t in await importiPerCategoria(movimenti)) {
      final m = regole.movimento(t);
      final perMese = netto[t.categoriaId];
      if (perMese == null || m == null || m.trasferimento) continue;
      perMese[m.mese] = (perMese[m.mese] ?? 0) + m.importo;
    }
    return {
      for (final MapEntry(:key, :value) in netto.entries)
        key: {
          for (final MapEntry(key: m, value: v) in value.entries)
            m: v < 0 ? -v : 0,
        },
    };
  }

  /// Segna come riconciliate tutte le transazioni del conto.
  Future<void> riconciliaConto(String contoId) =>
      (update(transazioni)..where((t) => t.contoId.equals(contoId))).write(
        const TransazioniCompanion(riconciliata: Value(true)),
      );

  /// Le due righe di un trasferimento: prima quella del conto di partenza
  /// (importo negativo, o la prima a zero), poi quella di arrivo.
  Future<(Transazione, Transazione)> righeTrasferimento(
    String trasferimentoId,
  ) async {
    final righe =
        await (select(transazioni)
              ..where((t) => t.trasferimentoId.equals(trasferimentoId))
              ..orderBy([(t) => OrderingTerm(expression: t.importo)]))
            .get();
    return (righe.first, righe.last);
  }

  /// Modifica una transazione, o un trasferimento su entrambi i conti, con i
  /// dati del modulo: si può cambiare anche il tipo. [importo] è positivo, o
  /// zero per un promemoria. Restano lo stato "riconciliata" sui conti che
  /// non cambiano e il legame con la ricorrenza. Il saldo iniziale si cambia
  /// da "Modifica conto". [meseSuccessivo] vale per un'entrata senza
  /// categoria.
  ///
  /// Per le transazioni divise: [parti] le sostituisce (vuoto la riunisce);
  /// senza [parti] e senza [categoriaId] la divisione resta com'è, e allora
  /// l'importo non può cambiare. Dandole una categoria o facendone un
  /// trasferimento la divisione si toglie.
  Future<void> modificaTransazione(
    String transazioneId, {
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required DateTime data,
    bool meseSuccessivo = false,
    List<NuovaParte>? parti,
  }) => transaction(() async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    if (t.saldoIniziale) {
      throw StateError('Il saldo iniziale si cambia da "Modifica conto"');
    }
    final vecchie = t.trasferimentoId == null
        ? [t]
        : await (select(
            transazioni,
          )..where((x) => x.trasferimentoId.equals(t.trasferimentoId!))).get();
    final firmato = tipo == TipoMovimento.uscita ? -importo : importo;
    final prima = await partiDi(transazioneId);
    final bool divisa;
    if (tipo == TipoMovimento.trasferimento) {
      if (parti != null && parti.isNotEmpty) {
        throw OperazioneNonConsentita(MotivoRifiuto.trasferimentoNonSiDivide);
      }
      divisa = false;
    } else if (parti != null && parti.isNotEmpty) {
      if (categoriaId != null) {
        throw ArgumentError('Una transazione divisa non ha una categoria sua');
      }
      await _controllaDivisione(contoId, firmato, parti);
      divisa = true;
    } else {
      divisa = parti == null && categoriaId == null && prima.isNotEmpty;
      if (divisa && firmato != t.importo) {
        throw OperazioneNonConsentita(MotivoRifiuto.divisaCambiaLeParti);
      }
    }
    // La divisione che resta non può finire su un conto fuori budget.
    if (divisa && parti == null) {
      await _controllaDivisione(contoId, firmato, [
        for (final p in prima)
          NuovaParte(categoriaId: p.categoriaId ?? '', importo: p.importo),
      ]);
    }
    if (!divisa) {
      await _scriviParti(transazioneId, const []);
    } else if (parti != null) {
      await _scriviParti(transazioneId, parti);
    }
    final riconciliate = {
      for (final v in vecchie)
        if (v.riconciliata) v.contoId,
    };
    // Il modulo non mostra la categoria di un trasferimento (serve solo verso
    // un conto fuori budget): resta quella che aveva.
    final categoriaTrasferimento = vecchie
        .map((v) => v.categoriaId)
        .nonNulls
        .firstOrNull;
    final meseSuccessivoTrasferimento = vecchie.any((v) => v.meseSuccessivo);
    // Le righe si cambiano sul posto, tenendo i loro id: così, con la
    // sincronizzazione, due modifiche fatte su dispositivi diversi si
    // uniscono campo per campo invece di lasciare due transazioni.
    final giorno = _soloGiorno(data);
    final List<TransazioniCompanion> nuove;
    if (tipo == TipoMovimento.trasferimento) {
      if (versoContoId == null || versoContoId == contoId) {
        throw ArgumentError('Un trasferimento richiede due conti diversi');
      }
      final trasferimentoId = t.trasferimentoId ?? _uuid.v4();
      final (:categoriaPer, :meseSuccessivoPer) = await _metaTrasferimento(
        contoId,
        versoContoId,
        categoriaTrasferimento,
        meseSuccessivoTrasferimento,
      );
      nuove = [
        for (final (conto, segno) in [(contoId, -1), (versoContoId, 1)])
          TransazioniCompanion(
            contoId: Value(conto),
            data: Value(giorno),
            importo: Value(segno * importo),
            categoriaId: Value(categoriaPer(conto)),
            beneficiario: const Value(null),
            nota: Value(nota),
            riconciliata: Value(riconciliate.contains(conto)),
            trasferimentoId: Value(trasferimentoId),
            ricorrenzaId: Value(t.ricorrenzaId),
            meseSuccessivo: Value(meseSuccessivoPer(conto)),
          ),
      ];
    } else {
      nuove = [
        TransazioniCompanion(
          contoId: Value(contoId),
          data: Value(giorno),
          importo: Value(tipo == TipoMovimento.uscita ? -importo : importo),
          categoriaId: Value(categoriaId),
          beneficiario: Value(beneficiario),
          nota: Value(nota),
          riconciliata: Value(riconciliate.contains(contoId)),
          trasferimentoId: const Value(null),
          ricorrenzaId: Value(t.ricorrenzaId),
          meseSuccessivo: Value(
            tipo == TipoMovimento.entrata &&
                !divisa &&
                meseSuccessivo &&
                categoriaId == null,
          ),
        ),
      ];
    }
    // Ogni riga nuova riusa una riga vecchia, di preferenza quella dello
    // stesso conto; quelle in più si eliminano o si aggiungono.
    final libere = [...vecchie];
    final riuso = <TransazioniCompanion, Transazione?>{};
    for (final n in nuove) {
      final stesso = libere.where((v) => v.contoId == n.contoId.value);
      if (stesso.isNotEmpty) {
        riuso[n] = stesso.first;
        libere.remove(stesso.first);
      }
    }
    for (final n in nuove) {
      if (riuso.containsKey(n)) continue;
      // Di un trasferimento, un movimento della banca non passa a un altro
      // conto: la riga nuova ne usa una senza id, o nasce da zero.
      final i = libere.indexWhere(
        (v) => vecchie.length == 1 || v.idEsterno == null,
      );
      riuso[n] = i < 0 ? null : libere.removeAt(i);
    }
    for (final v in libere) {
      if (v.idEsterno == null) {
        await (delete(transazioni)..where((x) => x.id.equals(v.id))).go();
      } else {
        // Un movimento scaricato dalla banca non si cancella: non tornerebbe
        // più. Resta una transazione normale.
        await (update(transazioni)..where((x) => x.id.equals(v.id))).write(
          const TransazioniCompanion(trasferimentoId: Value(null)),
        );
      }
    }
    for (final MapEntry(key: n, value: v) in riuso.entries) {
      if (v == null) {
        await into(transazioni).insert(n.copyWith(id: Value(_uuid.v4())));
      } else {
        await (update(transazioni)..where((x) => x.id.equals(v.id))).write(n);
      }
    }
  });

  Future<void> eliminaTransazione(String transazioneId) =>
      transaction(() async {
        final t = await (select(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).getSingleOrNull();
        if (t == null) return;
        // Un trasferimento si elimina sempre per intero, su entrambi i conti.
        final trasferimentoId = t.trasferimentoId;
        if (trasferimentoId != null) {
          await (delete(
            transazioni,
          )..where((r) => r.trasferimentoId.equals(trasferimentoId))).go();
        } else {
          await (delete(
            transazioni,
          )..where((r) => r.id.equals(transazioneId))).go();
        }
      });

  // ---------------------------------------------------------------------
  // Transazioni ricorrenti

  /// Crea una ricorrenza, o la modifica se [id] è indicato, e ne restituisce
  /// l'id. [prossima] è la prima scadenza ancora da inserire.
  ///
  /// Modificando una ricorrenza senza cambiare frequenza né prossima
  /// scadenza, la serie resta agganciata alla data di inizio originale (una
  /// mensile del 31 torna al 31 dopo febbraio); altrimenti riparte da
  /// [prossima]. Le transazioni già inserite non cambiano.
  Future<String> salvaRicorrenza({
    String? id,
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required Frequenza frequenza,
    required DateTime prossima,
    DateTime? fine,
    bool automatica = true,
    bool meseSuccessivo = false,
    bool importoDaBanca = false,
  }) async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final trasferimento = tipo == TipoMovimento.trasferimento;
    if (trasferimento && (versoContoId == null || versoContoId == contoId)) {
      throw ArgumentError('Un trasferimento richiede due conti diversi');
    }
    prossima = _soloGiorno(prossima);
    return transaction(() async {
      var inizio = prossima;
      var generate = 0;
      if (id != null) {
        final attuale = await (select(
          ricorrenze,
        )..where((r) => r.id.equals(id))).getSingle();
        final prossimaAttuale = scadenza(
          attuale.inizio,
          attuale.frequenza,
          attuale.generate,
        );
        if (attuale.frequenza == frequenza && prossimaAttuale == prossima) {
          inizio = attuale.inizio;
          generate = attuale.generate;
        }
      }
      final riga = RicorrenzeCompanion.insert(
        id: id ?? _uuid.v4(),
        tipo: tipo,
        importo: importo,
        contoId: contoId,
        versoContoId: Value(trasferimento ? versoContoId : null),
        beneficiario: Value(trasferimento ? null : beneficiario),
        // Per un trasferimento la categoria conta solo verso un conto fuori
        // budget (vedi aggiungiTrasferimento).
        categoriaId: Value(categoriaId),
        nota: Value(nota),
        frequenza: frequenza,
        inizio: inizio,
        fine: Value(fine == null ? null : _soloGiorno(fine)),
        generate: Value(generate),
        automatica: Value(automatica),
        meseSuccessivo: Value(
          meseSuccessivo && categoriaId == null && tipo != TipoMovimento.uscita,
        ),
        // Solo per entrate e uscite senza importo fisso.
        importoDaBanca: Value(importoDaBanca && importo == 0 && !trasferimento),
      );
      await into(ricorrenze).insertOnConflictUpdate(riga);
      return riga.id.value;
    });
  }

  /// Elimina una ricorrenza con le sue scadenze da confermare. Le
  /// transazioni già confermate restano nel registro come transazioni normali.
  Future<void> eliminaRicorrenza(String id) => transaction(() async {
    await (delete(
      scadenzeInAttesa,
    )..where((s) => s.ricorrenzaId.equals(id))).go();
    await (update(transazioni)..where((t) => t.ricorrenzaId.equals(id))).write(
      const TransazioniCompanion(ricorrenzaId: Value(null)),
    );
    await (delete(ricorrenze)..where((r) => r.id.equals(id))).go();
  });

  /// Per ogni volta arrivata fino a [oggi] compreso, anche nei giorni in cui
  /// l'app è rimasta chiusa, inserisce la transazione nel registro (ricorrenti
  /// automatiche) o prepara una scadenza da confermare, ognuna con la sua
  /// data. Restituisce quante volte ha trattato.
  ///
  /// Si chiama all'apertura dell'app, al ritorno in primo piano e dopo aver
  /// salvato una ricorrenza; chiamarla più volte non crea doppioni.
  Future<int> generaRicorrenti({DateTime? oggi}) => transaction(() async {
    final adesso = oggi ?? DateTime.now();
    var preparate = 0;
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa) continue;
      final dovute = scadenzeDovute(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: adesso,
        fine: r.fine,
      );
      if (dovute.isEmpty) continue;
      for (final s in dovute) {
        // Automatica senza importo: entra come promemoria a zero.
        final seme = await _semeScadenza(r, s.numero, s.data);
        // La riga di quel giorno c'è già.
        if (seme == null) continue;
        if (_entraDaSola(r)) {
          await _inserisciDaRicorrenza(r, s.data, seme: seme);
          continue;
        }
        // Importo dalla banca: se lo scarico l'ha già portato, la voce si
        // lega a quel movimento e non resta niente da confermare.
        if (r.importoDaBanca && await _legaScaricataVariabile(r, s.data)) {
          continue;
        }
        await into(scadenzeInAttesa).insert(
          ScadenzeInAttesaCompanion.insert(
            id: _idDa(seme),
            ricorrenzaId: r.id,
            data: s.data,
          ),
        );
      }
      preparate += dovute.length;
      await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
        RicorrenzeCompanion(generate: Value(dovute.last.numero + 1)),
      );
    }
    return preparate;
  });

  /// [generaRicorrenti] all'apertura e al ritorno nell'app, fuori da
  /// «Annulla». Se aggiunge qualcosa il registro di «Annulla» si svuota:
  /// ricorda le righe per `rowid`, che le righe nuove possono riusare.
  Future<void> generaRicorrentiFuoriAnnulla({DateTime? oggi}) async {
    final fatte = await annulla.senzaRegistrare(
      () => generaRicorrenti(oggi: oggi),
    );
    if (fatte > 0) await annulla.dimentica();
  }

  /// Vero se alla scadenza la transazione di [r] entra da sola nel registro:
  /// automatica e con importo proprio (con l'importo dalla banca si aspetta
  /// il movimento, o la conferma).
  static bool _entraDaSola(Ricorrenza r) => r.automatica && !r.importoDaBanca;

  /// Lega alla ricorrente [r] (importo dalla banca) il movimento già scaricato
  /// dello stesso conto e segno più vicino a [data], entro
  /// [giorniAbbinamento] giorni: la transazione tiene il suo importo e, se
  /// non ne ha, prende la categoria della ricorrente. Vero se l'ha legato.
  Future<bool> _legaScaricataVariabile(Ricorrenza r, DateTime data) async {
    final scaricate =
        await (select(transazioni)..where(
              (t) =>
                  t.contoId.equals(r.contoId) &
                  t.idEsterno.isNotNull() &
                  t.ricorrenzaId.isNull() &
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false),
            ))
            .get();
    final id = scaricataPerRicorrenzaVariabile(
      data: data,
      entrata: r.tipo == TipoMovimento.entrata,
      scaricate: [
        for (final t in scaricate)
          (id: t.id, data: t.data, importo: t.importo, idEsterno: t.idEsterno),
      ],
    );
    if (id == null) return false;
    final t = scaricate.firstWhere((x) => x.id == id);
    final divisa = (await partiDi(t.id)).isNotEmpty;
    await (update(transazioni)..where((x) => x.id.equals(id))).write(
      TransazioniCompanion(
        ricorrenzaId: Value(r.id),
        categoriaId: t.categoriaId == null && !divisa
            ? Value(r.categoriaId)
            : const Value.absent(),
      ),
    );
    return true;
  }

  /// La scadenza di una ricorrente con importo dalla banca a cui lega il
  /// [movimento] (stesso conto e segno, data entro [giorniAbbinamento]
  /// giorni dalla scadenza, la più vicina), o `null`. Guarda le scadenze da
  /// confermare e la prossima non ancora preparata, che in quel caso si
  /// prepara ora.
  Future<ScadenzaInAttesa?> _scadenzaPerMovimento(
    String contoId,
    MovimentoBanca movimento,
  ) async {
    final entrata = movimento.importo > 0;
    final candidate =
        await (select(ricorrenze)..where(
              (r) =>
                  r.contoId.equals(contoId) &
                  r.importoDaBanca.equals(true) &
                  r.inPausa.equals(false) &
                  r.tipo.equalsValue(
                    entrata ? TipoMovimento.entrata : TipoMovimento.uscita,
                  ),
            ))
            .get();
    ScadenzaInAttesa? migliore;
    ({Ricorrenza r, int numero, DateTime data})? daPreparare;
    var distanza = giorniAbbinamento + 1;
    for (final r in candidate) {
      for (final s in await (select(
        scadenzeInAttesa,
      )..where((x) => x.ricorrenzaId.equals(r.id))).get()) {
        final d = giorniDiDistanza(s.data, movimento.data);
        if (d < distanza) {
          distanza = d;
          migliore = s;
          daPreparare = null;
        }
      }
      final prossime = scadenzeDovute(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        // Per giorni di calendario: con Duration, alla fine dell'ora legale
        // si arriva alle 23 del giorno prima.
        oggi: DateTime(
          movimento.data.year,
          movimento.data.month,
          movimento.data.day + giorniAbbinamento,
        ),
        fine: r.fine,
      );
      if (prossime.isEmpty) continue;
      final p = prossime.first;
      final d = giorniDiDistanza(p.data, movimento.data);
      if (d < distanza) {
        distanza = d;
        migliore = null;
        daPreparare = (r: r, numero: p.numero, data: p.data);
      }
    }
    if (daPreparare == null) return migliore;
    final (:r, :numero, :data) = daPreparare;
    final seme = await _semeScadenza(r, numero, data);
    if (seme == null) return null;
    final riga = ScadenzeInAttesaCompanion.insert(
      id: _idDa(seme),
      ricorrenzaId: r.id,
      data: data,
    );
    await into(scadenzeInAttesa).insert(riga);
    await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
      RicorrenzeCompanion(generate: Value(numero + 1)),
    );
    return (select(
      scadenzeInAttesa,
    )..where((x) => x.id.equals(riga.id.value))).getSingle();
  }

  /// Fa della scadenza [s] la transazione del [movimento] della banca, con
  /// il suo importo reale e la sua data; la scadenza esce dall'elenco da
  /// confermare. Restituisce l'id della transazione.
  Future<String> _confermaConMovimento(
    ScadenzaInAttesa s,
    MovimentoBanca movimento,
  ) async {
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(s.ricorrenzaId))).getSingle();
    final beneficiario = r.beneficiario ?? movimento.beneficiario;
    final id = await aggiungiTransazione(
      contoId: r.contoId,
      data: movimento.data,
      importo: movimento.importo,
      categoriaId: r.categoriaId,
      beneficiario: beneficiario,
      nota: notaConDicitura(
        r.nota,
        movimento.causale ?? movimento.beneficiario,
        beneficiario: beneficiario,
      ),
      riconciliata: true,
      ricorrenzaId: r.id,
      meseSuccessivo: r.meseSuccessivo,
      seme: await _semeConferma(r, s),
    );
    await (update(transazioni)..where((x) => x.id.equals(id))).write(
      TransazioniCompanion(idEsterno: Value(movimento.idEsterno)),
    );
    await (delete(scadenzeInAttesa)..where((x) => x.id.equals(s.id))).go();
    return id;
  }

  /// Il seme dell'id per la scadenza [numero] di [r], o `null` se la sua
  /// riga (di quel giorno) c'è già.
  ///
  /// Dipende dalla ricorrenza e dal numero della scadenza: se due
  /// dispositivi sincronizzati la preparano entrambi, è la stessa riga e non
  /// un doppione. Cambiando data o frequenza il conto riparte da zero: se
  /// quell'id è di un altro giorno, o di una riga eliminata, nel seme entra
  /// anche la data.
  Future<String?> _semeScadenza(Ricorrenza r, int numero, DateTime data) async {
    final base = '${r.id}/$numero';
    for (final seme in [base, '$base/${_giornoIso(data)}']) {
      final DateTime? presente;
      final String tabella, id;
      if (_entraDaSola(r)) {
        tabella = transazioni.actualTableName;
        id = _idDa(r.tipo == TipoMovimento.trasferimento ? '$seme/-1' : seme);
        presente = (await (select(
          transazioni,
        )..where((t) => t.id.equals(id))).getSingleOrNull())?.data;
      } else {
        tabella = scadenzeInAttesa.actualTableName;
        id = _idDa(seme);
        presente = (await (select(
          scadenzeInAttesa,
        )..where((x) => x.id.equals(id))).getSingleOrNull())?.data;
      }
      if (presente == data) return null;
      if (presente == null && !await _eliminata(tabella, id)) return seme;
    }
    return _uuid.v4();
  }

  /// Il seme per la transazione che conferma [s]: lo stesso su ogni
  /// dispositivo, così due conferme della stessa scadenza si uniscono.
  /// `null` (id casuale) se quell'id è già stato usato.
  Future<String?> _semeConferma(Ricorrenza r, ScadenzaInAttesa s) async {
    final seme = '${s.id}/${_giornoIso(s.data)}';
    final id = _idDa(r.tipo == TipoMovimento.trasferimento ? '$seme/-1' : seme);
    final presente = await (select(
      transazioni,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return presente == null &&
            !await _eliminata(transazioni.actualTableName, id)
        ? seme
        : null;
  }

  /// Vero se il registro della sincronizzazione dice che la riga [id] è stata
  /// eliminata: riusare quell'id non la farebbe comparire sugli altri
  /// dispositivi.
  Future<bool> _eliminata(String tabella, String id) async {
    final registro = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE name = 'sinc_registro'",
    ).get();
    if (registro.isEmpty) return false;
    final righe = await customSelect(
      'SELECT 1 FROM sinc_registro WHERE tabella = ? '
      "AND chiave = json_object('id', ?) "
      'AND colonna IS NULL AND valore IS NULL LIMIT 1',
      variables: [Variable.withString(tabella), Variable.withString(id)],
    ).get();
    return righe.isNotEmpty;
  }

  static String _giornoIso(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Inserisce nel registro la transazione di [r] alla [data], legata alla
  /// ricorrenza. [importo] (positivo) sostituisce quello della ricorrenza.
  Future<void> _inserisciDaRicorrenza(
    Ricorrenza r,
    DateTime data, {
    int? importo,
    String? seme,
  }) async {
    final valore = importo ?? r.importo;
    if (r.tipo == TipoMovimento.trasferimento) {
      await aggiungiTrasferimento(
        daContoId: r.contoId,
        aContoId: r.versoContoId!,
        data: data,
        importo: valore,
        nota: r.nota,
        ricorrenzaId: r.id,
        categoriaId: r.categoriaId,
        meseSuccessivo: r.meseSuccessivo,
        seme: seme,
      );
    } else {
      final firmato = r.tipo == TipoMovimento.uscita ? -valore : valore;
      // Se la banca ha già scaricato questo movimento, la voce della
      // ricorrenza si lega a quella transazione invece di crearne un doppione.
      final scaricate =
          await (select(transazioni)..where(
                (t) =>
                    t.contoId.equals(r.contoId) &
                    t.idEsterno.isNotNull() &
                    t.ricorrenzaId.isNull() &
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.equals(false) &
                    t.importo.equals(firmato),
              ))
              .get();
      final giaScaricata = scaricataPerRicorrenza(
        data: data,
        importo: firmato,
        scaricate: [
          for (final t in scaricate)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
        ],
      );
      if (giaScaricata != null) {
        final t = scaricate.firstWhere((x) => x.id == giaScaricata);
        final divisa = (await partiDi(t.id)).isNotEmpty;
        await (update(transazioni)..where((x) => x.id.equals(t.id))).write(
          TransazioniCompanion(
            ricorrenzaId: Value(r.id),
            categoriaId: t.categoriaId == null && !divisa
                ? Value(r.categoriaId)
                : const Value.absent(),
          ),
        );
        return;
      }
      await aggiungiTransazione(
        contoId: r.contoId,
        data: data,
        importo: firmato,
        categoriaId: r.categoriaId,
        beneficiario: r.beneficiario,
        nota: r.nota,
        ricorrenzaId: r.id,
        meseSuccessivo: r.meseSuccessivo,
        seme: seme,
      );
    }
  }

  /// Id stabile ricavato da [seme] (UUID versione 5): lo stesso seme dà lo
  /// stesso id su ogni dispositivo.
  static String _idDa(String seme) =>
      _uuid.v5(Namespace.url.value, 'duckysaving:$seme');

  /// Id di ciò che nasce da un movimento della banca: lo stesso su ogni
  /// dispositivo che lo scarica, così non restano doppioni. Casuale se quello
  /// stabile è già occupato o di una riga eliminata qui.
  Future<String> _idBanca(
    TableInfo tabella,
    String contoId,
    String idEsterno,
  ) async {
    final nome = tabella.actualTableName;
    final stabile = _idDa('banca/$nome/$contoId/$idEsterno');
    final occupato = await customSelect(
      'SELECT 1 FROM $nome WHERE id = ?',
      variables: [Variable.withString(stabile)],
    ).get();
    return occupato.isNotEmpty || await _eliminata(nome, stabile)
        ? _uuid.v4()
        : stabile;
  }

  /// Conferma una scadenza: diventa una transazione del registro, con i dati
  /// attuali della ricorrenza. [importo] (positivo, o zero per confermarla
  /// come promemoria senza importo) e [data] correggono quelli previsti.
  Future<void> confermaScadenza(
    String scadenzaId, {
    int? importo,
    DateTime? data,
  }) => transaction(() async {
    if (importo != null && importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final s = await (select(
      scadenzeInAttesa,
    )..where((x) => x.id.equals(scadenzaId))).getSingleOrNull();
    if (s == null) return;
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(s.ricorrenzaId))).getSingle();
    if (r.importo == 0 && importo == null) {
      throw ArgumentError('Questa ricorrente non ha un importo: va indicato');
    }
    await _inserisciDaRicorrenza(
      r,
      data ?? s.data,
      importo: importo,
      seme: await _semeConferma(r, s),
    );
    await (delete(scadenzeInAttesa)..where((x) => x.id.equals(s.id))).go();
  });

  /// Conferma tutte le scadenze in attesa, con importi e date previsti.
  /// Quelle delle ricorrenti senza importo restano: l'importo va scritto.
  Future<void> confermaTutteLeScadenze() => transaction(() async {
    final senzaImporto = {
      for (final r in await (select(
        ricorrenze,
      )..where((r) => r.importo.equals(0))).get())
        r.id,
    };
    for (final s in await select(scadenzeInAttesa).get()) {
      if (senzaImporto.contains(s.ricorrenzaId)) continue;
      await confermaScadenza(s.id);
    }
  });

  /// Scarta una scadenza: quella volta la transazione non avviene.
  Future<void> scartaScadenza(String scadenzaId) =>
      (delete(scadenzeInAttesa)..where((x) => x.id.equals(scadenzaId))).go();

  /// Numero di scadenze da confermare, per i contatori dei menu.
  Future<int> quanteDaConfermare() async {
    final quante = scadenzeInAttesa.id.count();
    final riga = await (selectOnly(
      scadenzeInAttesa,
    )..addColumns([quante])).getSingle();
    return riga.read(quante) ?? 0;
  }

  /// Scadenze da confermare, dalla più vecchia.
  Future<List<RigaDaConfermare>> elencoDaConfermare() async {
    final ricorrenze = {
      for (final r in await elencoRicorrenze()) r.ricorrenza.id: r,
    };
    final scadenze = await (select(
      scadenzeInAttesa,
    )..orderBy([(s) => OrderingTerm(expression: s.data)])).get();
    return [
      for (final s in scadenze)
        if (ricorrenze[s.ricorrenzaId] case final r?)
          RigaDaConfermare(scadenza: s, ricorrenza: r),
    ];
  }

  /// Uscite ricorrenti che cadono dopo [oggi] ed entro la fine del suo mese:
  /// il totale in centesimi (positivo) di quelle con importo e quante sono
  /// a importo variabile (non si sa quanto costeranno). Contano le uscite dei
  /// conti nel budget e i trasferimenti verso un conto fuori budget con una
  /// categoria (per il Budget sono spese); le entrate e gli altri
  /// trasferimenti no.
  Future<({int totale, int variabili})> spesePreviste({DateTime? oggi}) async {
    final adesso = oggi ?? DateTime.now();
    final fineMese = DateTime(adesso.year, adesso.month + 1, 0);
    final fuori = {
      for (final c in await select(conti).get())
        if (c.fuoriBudget) c.id,
    };
    var totale = 0;
    var variabili = 0;
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa) continue;
      final spesa = switch (r.tipo) {
        TipoMovimento.uscita => !fuori.contains(r.contoId),
        TipoMovimento.trasferimento =>
          !fuori.contains(r.contoId) &&
              fuori.contains(r.versoContoId) &&
              r.categoriaId != null,
        TipoMovimento.entrata => false,
      };
      if (!spesa) continue;
      final quante = scadenzePreviste(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: adesso,
        finoA: fineMese,
        fine: r.fine,
      ).length;
      if (r.importo <= 0) {
        variabili += quante;
      } else {
        totale += quante * r.importo;
      }
    }
    return (totale: totale, variabili: variabili);
  }

  /// Crea una transazione e, dalla stessa, una ricorrenza che la ripete:
  /// la transazione è la prima volta della serie. Restituisce l'id della
  /// ricorrenza.
  Future<String> ripetiTransazione({
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required DateTime data,
    required Frequenza frequenza,
    bool automatica = true,
    bool meseSuccessivo = false,
  }) => transaction(() async {
    final id = await salvaRicorrenza(
      tipo: tipo,
      importo: importo,
      contoId: contoId,
      versoContoId: versoContoId,
      beneficiario: beneficiario,
      categoriaId: categoriaId,
      nota: nota,
      frequenza: frequenza,
      prossima: data,
      automatica: automatica,
      meseSuccessivo: meseSuccessivo,
    );
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(id))).getSingle();
    await _inserisciDaRicorrenza(r, r.inizio);
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      const RicorrenzeCompanion(generate: Value(1)),
    );
    return id;
  });

  /// Trasforma la transazione [transazioneId], già nel registro, nella prima
  /// volta di una nuova ricorrente: ne copia conto, importo, beneficiario,
  /// categoria e nota. Le prossime volte partono dalla scadenza dopo la sua
  /// data. Restituisce l'id della ricorrente.
  Future<String> ripetiTransazioneEsistente(
    String transazioneId, {
    required Frequenza frequenza,
    bool automatica = true,
  }) => transaction(() async {
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    final id = await salvaRicorrenza(
      tipo: t.importo < 0 ? TipoMovimento.uscita : TipoMovimento.entrata,
      importo: t.importo.abs(),
      contoId: t.contoId,
      beneficiario: t.beneficiario,
      categoriaId: t.categoriaId,
      nota: t.nota,
      frequenza: frequenza,
      prossima: t.data,
      automatica: automatica,
      meseSuccessivo: t.meseSuccessivo,
    );
    // La transazione è la volta numero 0: il conto riparte dalla 1.
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      const RicorrenzeCompanion(generate: Value(1)),
    );
    await (update(transazioni)..where((x) => x.id.equals(transazioneId))).write(
      TransazioniCompanion(ricorrenzaId: Value(id)),
    );
    return id;
  });

  /// Mette in pausa la ricorrenza [id] o la fa ripartire. Alla ripresa le
  /// scadenze cadute prima di [oggi] si saltano: non entrano nel registro.
  Future<void> impostaPausa(String id, bool pausa, {DateTime? oggi}) =>
      transaction(() async {
        final r = await (select(
          ricorrenze,
        )..where((x) => x.id.equals(id))).getSingle();
        var generate = r.generate;
        if (!pausa && r.inPausa) {
          final adesso = oggi ?? DateTime.now();
          final ieri = DateTime(adesso.year, adesso.month, adesso.day - 1);
          while (true) {
            final saltate = scadenzeDovute(
              inizio: r.inizio,
              frequenza: r.frequenza,
              generate: generate,
              oggi: ieri,
              fine: r.fine,
            );
            if (saltate.isEmpty) break;
            generate = saltate.last.numero + 1;
          }
        }
        await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
          RicorrenzeCompanion(inPausa: Value(pausa), generate: Value(generate)),
        );
      });

  /// Sposta la ricorrenza [id] nella categoria [categoriaId]. Le transazioni
  /// già nel registro restano dove sono.
  Future<void> spostaRicorrenza(String id, String categoriaId) async {
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      RicorrenzeCompanion(categoriaId: Value(categoriaId)),
    );
  }

  /// Tutte le ricorrenze, dalla prossima scadenza più vicina; quelle finite
  /// vanno in fondo.
  Future<List<RigaRicorrenza>> elencoRicorrenze() async {
    final nomiConti = {for (final c in await select(conti).get()) c.id: c.nome};
    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    final righe = [
      for (final r in await select(ricorrenze).get())
        RigaRicorrenza(
          ricorrenza: r,
          conto: nomiConti[r.contoId] ?? '',
          versoConto: nomiConti[r.versoContoId],
          categoria: nomiCategorie[r.categoriaId],
          prossima: prossimaScadenza(
            inizio: r.inizio,
            frequenza: r.frequenza,
            generate: r.generate,
            fine: r.fine,
          ),
        ),
    ];
    righe.sort((a, b) {
      final pa = a.prossima, pb = b.prossima;
      if (pa == null || pb == null) {
        if (pa == pb) return 0;
        return pa == null ? 1 : -1;
      }
      final c = pa.compareTo(pb);
      if (c != 0) return c;
      return (a.ricorrenza.beneficiario ?? '').compareTo(
        b.ricorrenza.beneficiario ?? '',
      );
    });
    return righe;
  }

  // ---------------------------------------------------------------------
  // Letture

  /// Avvisa a ogni modifica del database, per aggiornare le schermate.
  Stream<void> modifiche() => tableUpdates();

  /// Vero se non c'è ancora nessun conto: è il primo avvio.
  Future<bool> vuoto() async {
    final quanti = conti.id.count();
    final riga = await (selectOnly(conti)..addColumns([quanti])).getSingle();
    return riga.read(quanti) == 0;
  }

  /// Transazioni di un conto, dalla più recente. Con [contoId] `null`
  /// restituisce quelle di tutti i conti.
  ///
  /// Con [perInserimento], a parità di data viene prima la transazione
  /// inserita per ultima (invece di quella con l'importo maggiore).
  ///
  /// Con [senzaChiusi], il registro di tutti i conti salta quelli chiusi.
  /// Con [mese] solo quelle di quel mese, o da [mese] a [finoA] compresi.
  Future<List<RigaRegistro>> registroConto(
    String? contoId, {
    bool perInserimento = false,
    bool senzaChiusi = false,
    Mese? mese,
    Mese? finoA,
    String? categoriaId,
    bool soloDivise = false,
  }) async {
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    (soloDivise ? _intera(t).not() : const Constant(true)) &
                    (contoId != null
                        ? t.contoId.equals(contoId)
                        : senzaChiusi
                        ? t.contoId.isNotInQuery(
                            selectOnly(conti)
                              ..addColumns([conti.id])
                              ..where(conti.chiuso),
                          )
                        : const Constant(true)) &
                    // Il filtro per mese e categoria è in SQL: legge solo le
                    // righe che servono (e usa gli indici).
                    (mese != null
                        ? t.data.dalGiorno(DateTime(mese.anno, mese.numero)) &
                              t.data.primaDelGiorno((finoA ?? mese).fine)
                        : const Constant(true)) &
                    (categoriaId != null
                        ? t.categoriaId.equals(categoriaId) |
                              _conParteIn(t, [categoriaId])
                        : const Constant(true)),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.data),
                (t) => perInserimento
                    ? OrderingTerm.desc(const CustomExpression<int>('rowid'))
                    : OrderingTerm.desc(t.importo),
              ]))
            .get();

    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    final nomiConti = {for (final c in await select(conti).get()) c.id: c.nome};

    // L'altra metà di ogni trasferimento, per sapere da o verso quale conto.
    final idTrasferimenti = {
      for (final t in righe)
        if (t.trasferimentoId != null) t.trasferimentoId!,
    };
    // Per ogni trasferimento, i conti delle sue due metà.
    final contiTrasferimento = <String, List<String>>{};
    if (idTrasferimenti.isNotEmpty) {
      final meta = await (select(
        transazioni,
      )..where((t) => t.trasferimentoId.isIn(idTrasferimenti))).get();
      for (final m in meta) {
        contiTrasferimento
            .putIfAbsent(m.trasferimentoId!, () => [])
            .add(m.contoId);
      }
    }
    String? altroConto(Transazione t) {
      final conti = contiTrasferimento[t.trasferimentoId];
      if (conti == null) return null;
      final altro = conti.where((c) => c != t.contoId);
      return altro.isEmpty ? null : nomiConti[altro.first];
    }

    final parti = await _tutteLeParti();
    RigaRegistro riga(Transazione t) {
      final sue = _partiValide(t, parti);
      return RigaRegistro(
        transazione: t,
        conto: nomiConti[t.contoId] ?? '',
        categoria: sue.isNotEmpty
            ? _nomeDivisa(sue, nomiCategorie)
            : nomiCategorie[t.categoriaId],
        contoCollegato: altroConto(t),
        parti: sue,
        nomiParti: {
          for (final id in sue.map((p) => p.categoriaId).nonNulls)
            id: nomiCategorie[id] ?? lCorrente.senzaCategoria,
        },
      );
    }

    // La riga come compare nell'elenco di [categoriaId], o `null` se non ne fa
    // parte. Di una transazione divisa conta solo quanto va in quella
    // categoria.
    RigaRegistro? nellElenco(RigaRegistro r) {
      if (categoriaId == null) return r;
      if (!r.divisa) {
        return r.transazione.categoriaId == categoriaId ? r : null;
      }
      final sue = r.voci.where((v) => v.categoriaId == categoriaId);
      if (sue.isEmpty) return null;
      return r.conQuota(sue.fold<int>(0, (s, v) => s + v.importo));
    }

    return [for (final t in righe) ?nellElenco(riga(t))];
  }

  /// Transazioni divise le cui parti non tornano: somma diversa dal totale
  /// (per esempio divise su due dispositivi, con le parti doppie), meno di
  /// due parti, segni discordi, categoria mancante o rimasta anche sulla
  /// transazione, conto fuori budget. Si sistemano riaprendole: nulla si
  /// cancella da solo.
  Future<List<RigaRegistro>> divisioniDaControllare() async {
    final fuori = (await _regoleBudget()).contiFuori;
    return [
      for (final r in await registroConto(null, soloDivise: true))
        if (r.divisa &&
            (r.transazione.categoriaId != null ||
                fuori.contains(r.transazione.contoId) ||
                r.parti.any((p) => p.categoriaId == null) ||
                erroreParti(r.transazione.importo, [
                      for (final p in r.parti)
                        NuovaParte(
                          categoriaId: p.categoriaId ?? '',
                          importo: p.importo,
                        ),
                    ]) !=
                    null))
          r,
    ];
  }

  /// Saldi dei conti aperti (con [chiusi] vero, solo di quelli chiusi),
  /// nell'ordine scelto dall'utente. I chiusi vanno dal più recente: quelli
  /// senza data di chiusura sono in fondo, nell'ordine dei conti.
  Future<List<SaldoConto>> saldiConti({bool chiusi = false}) async {
    final elenco =
        await (select(conti)
              ..where((c) => chiusi ? c.chiuso : c.chiuso.not())
              ..orderBy([
                if (chiusi)
                  (c) => OrderingTerm(
                    expression: c.chiusoIl,
                    mode: OrderingMode.desc,
                  ),
                (c) => OrderingTerm(expression: c.ordine),
              ]))
            .get();

    final somma = transazioni.importo.sum();
    final righe =
        await (selectOnly(transazioni)
              ..addColumns([
                transazioni.contoId,
                transazioni.riconciliata,
                somma,
              ])
              ..groupBy([transazioni.contoId, transazioni.riconciliata]))
            .get();

    final riconciliato = <String, int>{};
    final daRiconciliare = <String, int>{};
    for (final r in righe) {
      final mappa = r.read(transazioni.riconciliata)!
          ? riconciliato
          : daRiconciliare;
      mappa[r.read(transazioni.contoId)!] = r.read(somma) ?? 0;
    }

    return [
      for (final c in elenco)
        SaldoConto(
          conto: c,
          riconciliato: riconciliato[c.id] ?? 0,
          daRiconciliare: daRiconciliare[c.id] ?? 0,
        ),
    ];
  }

  /// Categorie visibili, ordinate per gruppo e poi per posizione nel gruppo.
  Future<List<(GruppoCategorie, Categoria)>> categorieOrdinate({
    bool nascoste = false,
  }) async {
    final query =
        select(categorie).join([
            innerJoin(
              gruppiCategorie,
              gruppiCategorie.id.equalsExp(categorie.gruppoId),
            ),
          ])
          ..where(nascoste ? categorie.nascosta : categorie.nascosta.not())
          ..orderBy([
            OrderingTerm(expression: gruppiCategorie.ordine),
            OrderingTerm(expression: categorie.ordine),
          ]);
    final righe = await query.get();
    return [
      for (final r in righe)
        (r.readTable(gruppiCategorie), r.readTable(categorie)),
    ];
  }

  /// Budget di [mese] per le categorie visibili, o con [nascoste] per quelle
  /// nascoste (di cui interessano le voci, non il "Da assegnare").
  Future<RiepilogoBudget> budgetDelMese(
    Mese mese, {
    bool nascoste = false,
  }) async {
    final elenco = await categorieOrdinate(nascoste: nascoste);
    final mesi = await budgetDeiMesi(mese, 1, [
      [for (final (_, c) in elenco) c.id],
    ]);
    return mesi.single.single;
  }

  /// Budget di [quanti] mesi consecutivi da [primo] con una sola lettura dei
  /// dati e una sola passata di calcolo (vedi [calcolaBudgetMesi]). Per ogni
  /// mese c'è un riepilogo per ciascun elenco di categorie in [viste].
  Future<List<List<RiepilogoBudget>>> budgetDeiMesi(
    Mese primo,
    int quanti,
    List<List<String>> viste,
  ) async {
    var ultimo = primo;
    for (var i = 1; i < quanti; i++) {
      ultimo = ultimo.successivo;
    }
    // Servono anche le categorie nascoste: i loro sforamenti contano.
    final tutteLeCategorie = await select(categorie).get();
    final tutteLeAssegnazioni = await (select(
      assegnazioni,
    )..where((a) => a.mese.isSmallerOrEqualValue(ultimo.chiave))).get();
    final movimenti = await importiPerCategoria(
      await (select(
        transazioni,
      )..where((t) => t.data.primaDelGiorno(ultimo.fine))).get(),
    );
    final regole = await _regoleBudget();

    return calcolaBudgetMesi(
      primo: primo,
      quanti: quanti,
      viste: viste,
      assegnazioni: [
        for (final a in tutteLeAssegnazioni)
          Assegnazione(
            categoriaId: a.categoriaId,
            mese: Mese.daChiave(a.mese),
            importo: a.importo,
          ),
      ],
      movimenti: [for (final t in movimenti) ?regole.movimento(t)],
      obiettivi: {
        for (final c in tutteLeCategorie)
          if (c.obiettivoImporto != null)
            c.id: Obiettivo(
              importo: c.obiettivoImporto!,
              scadenza: c.obiettivoScadenza == null
                  ? null
                  : Mese.daChiave(c.obiettivoScadenza!),
            ),
      },
      sforamento: {
        for (final c in tutteLeCategorie)
          if (c.sforamento != GestioneSforamento.daAssegnare)
            c.id: c.sforamento,
      },
    );
  }

  /// Report dei mesi da [inizio] a [fine] compresi. I saldi iniziali dei
  /// conti non sono entrate e restano fuori.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano; l'assegnato
  /// si limita alle categorie scelte.
  Future<DatiReport> reportPeriodo(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final movimenti = await _movimentiReport(inizio, fine, filtro);
    return _report(inizio, fine, filtro, movimenti);
  }

  /// [reportPeriodo] con i [movimenti] del periodo già letti.
  Future<DatiReport> _report(
    Mese inizio,
    Mese fine,
    FiltroReport filtro,
    List<Transazione> movimenti,
  ) async {
    final elenco = await categorieOrdinate();
    final elencoGruppi = await (select(
      gruppiCategorie,
    )..orderBy([(g) => OrderingTerm(expression: g.ordine)])).get();
    final tutte = await (select(
      categorie,
    )..orderBy([(c) => OrderingTerm(expression: c.ordine)])).get();
    final sommaAssegnato = assegnazioni.importo.sum();
    final righeAssegnato =
        await (selectOnly(assegnazioni)
              ..addColumns([assegnazioni.categoriaId, sommaAssegnato])
              ..where(
                assegnazioni.mese.isBetweenValues(inizio.chiave, fine.chiave),
              )
              ..groupBy([assegnazioni.categoriaId]))
            .get();
    final regole = await _regoleBudget();
    final senzaFiltri =
        filtro.conti == null &&
        filtro.categorie == null &&
        filtro.beneficiari == null;
    return DatiReport(
      daAssegnare: senzaFiltri ? (await budgetDelMese(fine)).daAssegnare : null,
      report: calcolaReport(
        inizio: inizio,
        fine: fine,
        categorie: [for (final (_, c) in elenco) c.id],
        movimenti: [for (final t in movimenti) ?regole.movimento(t)],
      ),
      nomiCategorie: {for (final c in tutte) c.id: c.nome},
      nomiGruppi: {for (final g in elencoGruppi) g.id: g.nome},
      gruppi: [
        for (final g in elencoGruppi)
          (
            gruppoId: g.id,
            categorie: [
              for (final c in tutte)
                if (c.gruppoId == g.id) c.id,
            ],
          ),
      ],
      assegnato: {
        for (final r in righeAssegnato)
          if (filtro.accettaCategoria(r.read(assegnazioni.categoriaId)!))
            r.read(assegnazioni.categoriaId)!: r.read(sommaAssegnato) ?? 0,
      },
      uscitePerConto: _uscitePerConto(movimenti, regole),
      nomiConti: {for (final c in await select(conti).get()) c.id: c.nome},
    );
  }

  /// Report mese per mese da [inizio] a [fine]: entrate e uscite per gruppo
  /// e categoria (con le stesse regole di [reportPeriodo]) e il patrimonio a
  /// fine mese su tutti i conti, anche fuori budget, saldi iniziali compresi.
  ///
  /// Il periodo comincia dal mese della prima transazione, se è dopo
  /// [inizio]: i mesi in cui l'app non era ancora usata non abbassano le
  /// medie.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano; il
  /// patrimonio dipende solo dal filtro sui conti.
  Future<DatiAndamento> andamentoMesi(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final primaData = transazioni.data.min();
    final prima = (await (selectOnly(
      transazioni,
    )..addColumns([primaData])).getSingle()).read(primaData);
    if (prima != null) {
      final primoMese = Mese.di(const ConvertitoreGiorno().fromSql(prima));
      if (primoMese > inizio) inizio = primoMese > fine ? fine : primoMese;
    }
    final movimenti = await _movimentiReport(inizio, fine, filtro);
    final dati = await _report(inizio, fine, filtro, movimenti);
    final regole = await _regoleBudget();
    final tutti = await (select(
      transazioni,
    )..where((t) => t.data.primaDelGiorno(fine.fine))).get();
    return DatiAndamento(
      tabella: tabellaMensile(
        mesi: reportMensili(
          inizio: inizio,
          fine: fine,
          categorie: [for (final g in dati.gruppi) ...g.categorie],
          movimenti: [for (final t in movimenti) ?regole.movimento(t)],
        ),
        gruppi: dati.gruppi,
      ),
      patrimonio: calcolaPatrimonio(
        inizio: inizio,
        fine: fine,
        movimenti: [
          for (final t in tutti)
            if (filtro.accettaConto(t.contoId))
              (
                contoId: t.contoId,
                data: t.data,
                importo: t.importo,
                saldoIniziale: t.saldoIniziale,
              ),
        ],
      ),
      nomiCategorie: dati.nomiCategorie,
      nomiGruppi: dati.nomiGruppi,
    );
  }

  /// Spesa per beneficiario da [inizio] a [fine]: le uscite (meno i
  /// rimborsi) dei conti nel budget, comprese quelle verso un conto fuori
  /// budget ("Trasferimento a …"). Restano fuori i trasferimenti tra conti del
  /// budget, i saldi iniziali, le entrate senza categoria e i promemoria
  /// senza importo.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano.
  Future<DatiBeneficiari> beneficiariPeriodo(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final regole = await _regoleBudget();
    final righe = <String, List<RigaRegistro>>{};
    final movimenti = <({String nome, int importo})>[];
    for (final r in await registroConto(null, mese: inizio, finoA: fine)) {
      final t = r.transazione;
      final m = regole.movimento(t);
      if (m == null || m.trasferimento || t.saldoIniziale || t.importo == 0) {
        continue;
      }
      final contata = rigaDelBeneficiario(r, filtro);
      if (contata == null) continue;
      final importo = contata.importo;
      final nome = r.trasferimento
          ? lCorrente.ricTrasferimentoA(
              r.contoCollegato ?? lCorrente.contoEliminato,
            )
          : t.beneficiario ?? '';
      movimenti.add((nome: nome, importo: importo));
      righe.putIfAbsent(chiaveBeneficiario(nome), () => []).add(contata);
    }
    final voci = spesaPerBeneficiario(movimenti);
    return DatiBeneficiari(
      voci: voci,
      righe: {for (final v in voci) v.chiave: righe[v.chiave]!},
    );
  }

  /// Transazioni che contano nel Report dei mesi da [inizio] a [fine],
  /// saldi iniziali esclusi, secondo il mese del budget: un'entrata per il
  /// mese prossimo con la data nel mese prima di [inizio] c'è, una con la
  /// data in [fine] no.
  Future<List<Transazione>> _movimentiReport(
    Mese inizio,
    Mese fine,
    FiltroReport filtro,
  ) async {
    final elenco =
        await (select(transazioni)..where(
              (t) =>
                  t.data.dalGiorno(inizio.precedente.inizio) &
                  t.data.primaDelGiorno(fine.fine) &
                  t.saldoIniziale.not(),
            ))
            .get();
    bool nelPeriodo(Transazione t) {
      final mese = meseDelBudget(t);
      return inizio <= mese && mese <= fine;
    }

    final voci = await importiPerCategoria(elenco);
    return _filtra(voci.where(nelPeriodo).toList(), filtro);
  }

  /// Mese in cui [t] conta per Budget e Report: quello della data, o il
  /// successivo per un'entrata "Da assegnare: mese prossimo".
  static Mese meseDelBudget(Transazione t) {
    final mese = Mese.di(t.data);
    return t.meseSuccessivo && t.categoriaId == null ? mese.successivo : mese;
  }

  /// [r] come conta tra le spese per beneficiario con [filtro]: di una divisa
  /// solo le parti che passano (le entrate senza categoria restano fuori).
  /// `null` se non ne conta nulla.
  RigaRegistro? rigaDelBeneficiario(RigaRegistro r, FiltroReport filtro) {
    final contate = [
      for (final v in _espandi(r.transazione, r.parti))
        if (!(v.categoriaId == null && v.importo > 0) && _accetta(v, filtro))
          v.importo,
    ];
    if (contate.isEmpty) return null;
    final importo = contate.fold<int>(0, (s, v) => s + v);
    return r.conQuota(importo == r.transazione.importo ? null : importo);
  }

  static bool _accetta(Transazione t, FiltroReport filtro) => filtro.accetta(
    contoId: t.contoId,
    categoriaId: t.categoriaId,
    beneficiario: t.beneficiario,
  );

  static List<Transazione> _filtra(
    List<Transazione> elenco,
    FiltroReport filtro,
  ) => filtro.vuoto
      ? elenco
      : [
          for (final t in elenco)
            if (_accetta(t, filtro)) t,
        ];

  /// Beneficiari delle transazioni, per i filtri del Report: uno per chiave
  /// (vedi [chiaveBeneficiario]), con il nome più usato, in ordine
  /// alfabetico. Restano fuori i trasferimenti e i saldi iniziali.
  Future<List<({String chiave, String nome})>> beneficiariNoti() async {
    // Conta in SQL i beneficiari uguali alla lettera; chiave e nome più usato
    // si ricavano da pochi gruppi invece che da tutte le transazioni.
    final volte = transazioni.id.count();
    final righe =
        await (selectOnly(transazioni)
              ..addColumns([transazioni.beneficiario, volte])
              ..where(
                transazioni.trasferimentoId.isNull() &
                    transazioni.saldoIniziale.not(),
              )
              ..groupBy([transazioni.beneficiario]))
            .get();
    final conteggi = <String, Map<String, int>>{};
    for (final r in righe) {
      final nome = (r.read(transazioni.beneficiario) ?? '').trim();
      final nomi = conteggi.putIfAbsent(chiaveBeneficiario(nome), () => {});
      nomi[nome] = (nomi[nome] ?? 0) + r.read(volte)!;
    }
    final elenco = [
      for (final MapEntry(key: chiave, value: nomi) in conteggi.entries)
        (
          chiave: chiave,
          nome: () {
            final piuUsato = nomi.entries
                .reduce((a, b) => b.value > a.value ? b : a)
                .key;
            return piuUsato.isEmpty ? senzaBeneficiario : piuUsato;
          }(),
        ),
    ]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return elenco;
  }

  /// Beneficiari già usati, per l'autocompletamento del modulo: uno per
  /// chiave (vedi [chiaveBeneficiario]) con il nome più usato e la categoria
  /// della transazione più recente che ne ha una. Dal più usato. Restano
  /// fuori trasferimenti, saldi iniziali e transazioni senza beneficiario.
  Future<List<BeneficiarioNoto>> beneficiariPerModulo() async {
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.not() &
                    t.beneficiario.isNotNull(),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    final nomi = <String, Map<String, int>>{};
    final categorie = <String, String>{};
    for (final t in righe) {
      final nome = t.beneficiario!.trim();
      if (nome.isEmpty) continue;
      final chiave = chiaveBeneficiario(nome);
      final conteggi = nomi.putIfAbsent(chiave, () => {});
      conteggi[nome] = (conteggi[nome] ?? 0) + 1;
      // Le righe vanno dalla più recente: vince la prima categoria trovata.
      if (t.categoriaId case final c?) categorie.putIfAbsent(chiave, () => c);
    }
    final elenco = [
      for (final MapEntry(key: chiave, value: conteggi) in nomi.entries)
        BeneficiarioNoto(
          nome: conteggi.entries
              .reduce((a, b) => b.value > a.value ? b : a)
              .key,
          categoriaId: categorie[chiave],
          volte: conteggi.values.fold(0, (s, v) => s + v),
        ),
    ]..sort((a, b) => b.volte.compareTo(a.volte));
    return elenco;
  }

  /// Quante transazioni hanno il beneficiario [nome] (senza badare a
  /// maiuscole e spazi ai lati), trasferimenti e saldi iniziali esclusi.
  Future<int> contaBeneficiario(String nome) async =>
      (await _conBeneficiario(nome)).length;

  Future<List<Transazione>> _conBeneficiario(String nome) async {
    final chiave = chiaveBeneficiario(nome);
    // Prima i nomi distinti (pochi) con la stessa chiave, poi le sole
    // transazioni che li hanno.
    final distinti =
        await (selectOnly(transazioni, distinct: true)
              ..addColumns([transazioni.beneficiario])
              ..where(
                transazioni.trasferimentoId.isNull() &
                    transazioni.saldoIniziale.not() &
                    transazioni.beneficiario.isNotNull(),
              ))
            .get();
    final nomi = [
      for (final r in distinti)
        if (r.read(transazioni.beneficiario)!.trim().isNotEmpty &&
            chiaveBeneficiario(r.read(transazioni.beneficiario)!) == chiave)
          r.read(transazioni.beneficiario)!,
    ];
    if (nomi.isEmpty) return const [];
    return (select(transazioni)..where(
          (t) =>
              t.trasferimentoId.isNull() &
              t.saldoIniziale.not() &
              t.beneficiario.isIn(nomi),
        ))
        .get();
  }

  /// Rinomina il beneficiario [vecchio] in [nuovo] in tutte le transazioni e
  /// nelle ricorrenti. Restituisce quante transazioni ha cambiato.
  Future<int> rinominaBeneficiario(String vecchio, String nuovo) =>
      transaction(() async {
        final chiave = chiaveBeneficiario(vecchio);
        final righe = await _conBeneficiario(vecchio);
        for (final t in righe) {
          await (update(transazioni)..where((x) => x.id.equals(t.id))).write(
            TransazioniCompanion(beneficiario: Value(nuovo)),
          );
        }
        for (final r in await select(ricorrenze).get()) {
          final b = r.beneficiario;
          if (b == null || b.trim().isEmpty) continue;
          if (chiaveBeneficiario(b) != chiave) continue;
          await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
            RicorrenzeCompanion(beneficiario: Value(nuovo)),
          );
        }
        return righe.length;
      });

  /// Uscite nette per conto e categoria, per il flusso delle uscite. Restano
  /// fuori trasferimenti, conti fuori budget ed entrate senza categoria.
  static Map<String, Map<String?, int>> _uscitePerConto(
    List<Transazione> movimenti,
    _RegoleBudget regole,
  ) {
    final perConto = <String, Map<String?, int>>{};
    for (final t in movimenti) {
      final m = regole.movimento(t);
      if (m == null || m.trasferimento) continue;
      if (m.categoriaId == null && m.importo >= 0) continue;
      final categorie = perConto.putIfAbsent(t.contoId, () => {});
      categorie[m.categoriaId] = (categorie[m.categoriaId] ?? 0) - m.importo;
    }
    return perConto;
  }

  /// Assegnato e speso nelle categorie per ogni mese di [anno], per il
  /// semaforo del calendario dei mesi. Lo speso è la spesa netta per
  /// categoria (i rimborsi oltre la spesa non contano).
  Future<Map<Mese, ({int assegnato, int speso})>> spesaPerMese(int anno) async {
    final da = Mese(anno, 1);
    final a = Mese(anno, 12);
    final somma = assegnazioni.importo.sum();
    final righe =
        await (selectOnly(assegnazioni)
              ..addColumns([assegnazioni.mese, somma])
              ..where(assegnazioni.mese.isBetweenValues(da.chiave, a.chiave))
              ..groupBy([assegnazioni.mese]))
            .get();
    final assegnato = {
      for (final r in righe)
        Mese.daChiave(r.read(assegnazioni.mese)!): r.read(somma) ?? 0,
    };
    final movimenti =
        await (select(transazioni)..where(
              (t) =>
                  t.data.dalGiorno(da.inizio) &
                  t.data.primaDelGiorno(a.fine) &
                  (t.categoriaId.isNotNull() | _intera(t).not()),
            ))
            .get();
    final regole = await _regoleBudget();
    // Attività netta per mese e categoria.
    final attivita = <Mese, Map<String, int>>{};
    for (final t in await importiPerCategoria(movimenti)) {
      if (t.categoriaId == null) continue;
      if (regole.movimento(t)?.trasferimento ?? true) continue;
      final perCategoria = attivita.putIfAbsent(Mese.di(t.data), () => {});
      perCategoria[t.categoriaId!] =
          (perCategoria[t.categoriaId!] ?? 0) + t.importo;
    }
    return {
      for (var n = 1; n <= 12; n++)
        Mese(anno, n): (
          assegnato: assegnato[Mese(anno, n)] ?? 0,
          speso: (attivita[Mese(anno, n)] ?? const {}).values
              .where((v) => v < 0)
              .fold(0, (s, v) => s - v),
        ),
    };
  }

  /// Transazioni che formano lo speso di una categoria in [mese], dalla più
  /// recente: le stesse che il Budget conta (niente conti fuori budget né
  /// trasferimenti tra conti del budget). Possono esserci anche entrate, come
  /// i rimborsi, che riducono lo speso.
  Future<List<RigaRegistro>> movimentiCategoria(
    String categoriaId,
    Mese mese,
  ) async {
    final regole = await _regoleBudget();
    return [
      for (final r in await registroConto(
        null,
        perInserimento: true,
        mese: mese,
        categoriaId: categoriaId,
      ))
        if (!(regole.movimento(r.transazione)?.trasferimento ?? true)) r,
    ];
  }

  /// Calendario della spesa di [mese] e le sue transazioni (dalla più
  /// recente), per la vista giorno per giorno del Report.
  Future<({CalendarioSpesa calendario, List<RigaRegistro> movimenti})>
  calendarioDelMese(
    Mese mese, {
    DateTime? oggi,
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final fisse = {
      for (final c in await (select(
        categorie,
      )..where((c) => c.spesaFissa)).get())
        c.id,
    };
    final regole = await _regoleBudget();
    // I conti fuori budget restano fuori anche dal calendario. Di una
    // transazione divisa contano le parti che passano il filtro.
    final righe = <RigaRegistro>[];
    final voci = <Transazione>[];
    for (final r in await registroConto(null, mese: mese)) {
      if (regole.movimento(r.transazione) == null) continue;
      final passano = [
        for (final v in _espandi(r.transazione, r.parti))
          if (_accetta(v, filtro)) v,
      ];
      if (passano.isEmpty) continue;
      final importo = passano.fold<int>(0, (s, v) => s + v.importo);
      righe.add(importo == r.transazione.importo ? r : r.conQuota(importo));
      voci.addAll(passano);
    }
    final calendario = calcolaCalendario(
      mese: mese,
      oggi: oggi ?? DateTime.now(),
      movimenti: [
        for (final t in voci)
          // Le entrate senza categoria non sono spesa.
          if (t.categoriaId != null || t.importo < 0)
            MovimentoGiorno(
              data: t.data,
              importo: t.importo,
              fissa: fisse.contains(t.categoriaId),
              trasferimento: regole.movimento(t)!.trasferimento,
              saldoIniziale: t.saldoIniziale,
            ),
      ],
    );
    return (calendario: calendario, movimenti: righe);
  }

  /// Regole per i conti fuori budget: quali movimenti contano e quali
  /// trasferimenti escono dal budget.
  Future<_RegoleBudget> _regoleBudget() async {
    final fuori = {
      for (final c in await (select(conti)..where((c) => c.fuoriBudget)).get())
        c.id,
    };
    if (fuori.isEmpty) return const _RegoleBudget({}, {});
    final meta =
        await (select(transazioni)..where(
              (t) => t.trasferimentoId.isNotNull() & t.contoId.isIn(fuori),
            ))
            .get();
    return _RegoleBudget(fuori, {for (final m in meta) m.trasferimentoId!});
  }

  static DateTime _soloGiorno(DateTime d) => DateTime(d.year, d.month, d.day);

  // ---------------------------------------------------------------------
  // Banche (BANCHE.md)

  Future<List<CollegamentoBanca>> elencoCollegamentiBanca() =>
      (select(collegamentiBanca)..orderBy([
            (c) => OrderingTerm(expression: c.ordine),
            (c) => OrderingTerm(expression: c.descrizione),
          ]))
          .get();

  /// Riordina i conti collegati: [ids] elenca gli id dei collegamenti
  /// nell'ordine voluto.
  Future<void> riordinaCollegamenti(List<String> ids) => transaction(() async {
    for (final (i, id) in ids.indexed) {
      await (update(collegamentiBanca)..where((c) => c.id.equals(id))).write(
        CollegamentiBancaCompanion(ordine: Value(i)),
      );
    }
  });

  /// Movimenti di [contoId] che la banca non ha ancora: non legati a un
  /// movimento scaricato né riconciliati, degli ultimi
  /// [giorniAttesaBanca] giorni (o futuri), dal più recente. Per ogni
  /// movimento in "Da abbinare" si toglie la sua prima candidata, perché la
  /// banca quella spesa l'ha già.
  Future<List<MovimentoInAttesa>> movimentiInAttesaBanca(
    String contoId, {
    DateTime? oggi,
  }) async {
    final giorno = _soloGiorno(oggi ?? DateTime.now());
    final dal = DateTime(
      giorno.year,
      giorno.month,
      giorno.day - giorniAttesaBanca,
    );
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.contoId.equals(contoId) &
                    t.idEsterno.isNull() &
                    t.riconciliata.not() &
                    t.saldoIniziale.not() &
                    t.data.dalGiorno(dal),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    final arrivate = <String>{};
    for (final m in await (select(
      movimentiDaAbbinare,
    )..where((m) => m.contoId.equals(contoId))).get()) {
      final prima = m.candidati
          .split(',')
          .where((id) => !arrivate.contains(id))
          .firstOrNull;
      if (prima != null) arrivate.add(prima);
    }
    return [
      for (final t in righe)
        if (!arrivate.contains(t.id))
          MovimentoInAttesa(
            importo: t.importo,
            nome:
                t.beneficiario ??
                (t.trasferimentoId != null ? 'trasferimento' : 'senza nome'),
          ),
    ];
  }

  /// Collega il conto bancario [uid] (il suo `identification_hash`) al conto [contoId], o aggiorna il
  /// collegamento (per esempio dopo un rinnovo del consenso).
  Future<void> salvaCollegamentoBanca({
    required String uid,
    required String contoId,
    required String banca,
    required String descrizione,
    required DateTime scadenzaConsenso,
  }) async {
    final esistente = await (select(
      collegamentiBanca,
    )..where((c) => c.id.equals(uid))).getSingleOrNull();
    // Un collegamento nuovo va in fondo; uno rinnovato resta dov'è.
    final ultimo = esistente != null
        ? null
        : await (select(collegamentiBanca)
                ..orderBy([(c) => OrderingTerm.desc(c.ordine)])
                ..limit(1))
              .getSingleOrNull();
    await into(collegamentiBanca).insertOnConflictUpdate(
      CollegamentiBancaCompanion.insert(
        id: uid,
        contoId: contoId,
        banca: banca,
        descrizione: descrizione,
        scadenzaConsenso: scadenzaConsenso,
        ultimoScarico: Value(
          esistente?.contoId == contoId ? esistente?.ultimoScarico : null,
        ),
        dataInizio: Value(
          esistente?.contoId == contoId ? esistente?.dataInizio : null,
        ),
        inizioScelto: Value(
          esistente?.contoId == contoId && (esistente?.inizioScelto ?? false),
        ),
        ordine: Value(
          esistente?.ordine ?? (ultimo == null ? 0 : ultimo.ordine + 1),
        ),
      ),
    );
  }

  /// Sceglie da quando importare i movimenti del collegamento [uid]: da
  /// [data] o, se `null`, tutto. Lo scarico successivo riparte da lì (i
  /// movimenti già importati si riconoscono e si saltano).
  Future<void> impostaDataInizio(String uid, DateTime? data) =>
      (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
        CollegamentiBancaCompanion(
          dataInizio: Value(data == null ? null : _soloGiorno(data)),
          inizioScelto: const Value(true),
          ultimoScarico: const Value(null),
        ),
      );

  Future<void> eliminaCollegamentoBanca(String uid) =>
      (delete(collegamentiBanca)..where((c) => c.id.equals(uid))).go();

  Future<List<RegolaCategoria>> elencoRegoleBeneficiario() => (select(
    regoleBeneficiario,
  )..orderBy([(r) => OrderingTerm(expression: r.testo)])).get();

  /// Aggiunge la regola [testo] → [categoriaId]; se c'è già una regola con lo
  /// stesso testo, ne cambia la categoria.
  Future<void> salvaRegolaBeneficiario(String testo, String categoriaId) =>
      transaction(() async {
        final chiave = chiaveTesto(testo);
        final tutte = await select(regoleBeneficiario).get();
        final uguale = tutte
            .where((r) => chiaveTesto(r.testo) == chiave)
            .firstOrNull;
        if (uguale != null) {
          await (update(
            regoleBeneficiario,
          )..where((r) => r.id.equals(uguale.id))).write(
            RegoleBeneficiarioCompanion(categoriaId: Value(categoriaId)),
          );
        } else {
          await into(regoleBeneficiario).insert(
            RegoleBeneficiarioCompanion.insert(
              id: _uuid.v4(),
              testo: testo.trim(),
              categoriaId: categoriaId,
            ),
          );
        }
      });

  Future<void> eliminaRegolaBeneficiario(String id) =>
      (delete(regoleBeneficiario)..where((r) => r.id.equals(id))).go();

  /// Uscite arrivate dalla banca ancora senza categoria, dalla più recente.
  Future<List<Transazione>> daCategorizzare() async {
    final regole = await _regoleBudget();
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.idEsterno.isNotNull() &
                    t.categoriaId.isNull() &
                    _intera(t) &
                    t.importo.isSmallerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    // Fuori budget le uscite non hanno categoria; un trasferimento verso un
    // conto fuori budget invece è, nel budget, una spesa da categorizzare.
    return [
      for (final t in righe)
        if (regole.movimento(t) case final m? when !m.trasferimento) t,
    ];
  }

  /// Dà la categoria [categoriaId] alla transazione [transazioneId] e, se
  /// [regola] non è vuota, crea la regola e la applica alle altre uscite da
  /// categorizzare che la rispettano. Restituisce quante transazioni ha
  /// cambiato.
  Future<int> categorizza(
    String transazioneId,
    String categoriaId, {
    String? regola,
  }) => transaction(() async {
    if ((await partiDi(transazioneId)).isNotEmpty) {
      throw OperazioneNonConsentita(MotivoRifiuto.giaDivisa);
    }
    await (update(transazioni)..where((t) => t.id.equals(transazioneId))).write(
      TransazioniCompanion(categoriaId: Value(categoriaId)),
    );
    var cambiate = 1;
    final testo = regola?.trim() ?? '';
    if (testo.isNotEmpty) {
      await salvaRegolaBeneficiario(testo, categoriaId);
      final chiave = chiaveTesto(testo);
      for (final t in await daCategorizzare()) {
        final dove = chiaveTesto('${t.beneficiario ?? ''} ${t.nota ?? ''}');
        if (!dove.contains(chiave)) continue;
        await (update(transazioni)..where((r) => r.id.equals(t.id))).write(
          TransazioniCompanion(categoriaId: Value(categoriaId)),
        );
        cambiate++;
      }
    }
    return cambiate;
  });

  /// Importa nel conto [contoId] i movimenti scaricati dalla banca: salta
  /// quelli già scaricati, abbina quelli già inseriti a mano o da foglio
  /// (dando loro l'id della banca: restano con categoria e note dell'utente),
  /// mette nella lista "Da abbinare" quelli con più candidate e aggiunge gli
  /// altri, con la categoria delle regole o dell'ultimo uso del beneficiario.
  /// Se [uid] (id del collegamento) è indicato, segna la data dell'ultimo
  /// scarico.
  Future<
    ({
      int nuove,
      int abbinate,
      int saltate,
      int daCategorizzare,
      int daAbbinare,
      List<String> idNuove,
    })
  >
  importaMovimentiBanca(
    String contoId,
    List<MovimentoBanca> movimenti, {
    String? uid,
    DateTime? ora,
  }) => transaction(() async {
    // I movimenti prima della data di partenza del collegamento restano
    // fuori: quel periodo è già registrato a mano.
    final collegamento = uid == null
        ? null
        : await (select(
            collegamentiBanca,
          )..where((c) => c.id.equals(uid))).getSingleOrNull();
    // Un conto chiuso (anche prima che la chiusura chiedesse di scollegare la
    // banca, o su un altro dispositivo) non riceve movimenti.
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingle();
    final inizio = collegamento?.dataInizio;
    final banca = collegamento?.banca ?? await _bancaDelConto(contoId);
    final adesso = ora ?? DateTime.now();
    final daImportare = [
      for (final m in movimenti)
        if (!conto.chiuso && (inizio == null || !m.data.isBefore(inizio))) m,
    ];
    final presenti = await (select(
      transazioni,
    )..where((t) => t.contoId.equals(contoId))).get();
    final inAttesa = await (select(
      movimentiDaAbbinare,
    )..where((m) => m.contoId.equals(contoId))).get();
    // `entry_reference` è unico per conto bancario, non tra conti diversi:
    // il confronto si fa solo sul conto collegato.
    // Ciò che è nello storico non torna, anche se la transazione è stata poi
    // scartata, eliminata o spostata su un altro conto.
    final visti = await (select(
      storicoBanca,
    )..where((s) => s.contoId.equals(contoId))).get();
    final esiti = confrontaMovimenti(
      movimenti: daImportare,
      noti: {
        for (final m in inAttesa) m.idEsterno,
        for (final m in visti) m.idEsterno,
      },
      presenti: [
        for (final t in presenti)
          if (!t.saldoIniziale)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
      ],
    );
    await _accorciaBeneficiari(presenti);
    final categorie = await _categorieBanca(contoId);
    final perId = {for (final t in presenti) t.id: t};
    Future<void> storico(
      MovimentoBanca m,
      EsitoBanca esito,
      String? transazioneId,
    ) => _registraStorico(
      contoId: contoId,
      idEsterno: m.idEsterno,
      banca: banca,
      data: _soloGiorno(m.data),
      importo: m.importo,
      beneficiario: m.beneficiario,
      causale: m.causale,
      esito: esito,
      transazioneId: transazioneId,
      scaricatoIl: adesso,
    );
    var nuove = 0, abbinate = 0, saltate = 0, senza = 0, dubbi = 0;
    final idNuove = <String>[];
    for (final e in esiti) {
      switch (e) {
        case GiaScaricato():
          saltate++;
        case Abbinato(:final transazioneId):
          final t = perId[transazioneId];
          await (update(
            transazioni,
          )..where((t) => t.id.equals(transazioneId))).write(
            TransazioniCompanion(
              idEsterno: Value(e.movimento.idEsterno),
              riconciliata: const Value(true),
              nota: Value(
                notaConDicitura(
                  t?.nota,
                  e.movimento.causale ?? e.movimento.beneficiario,
                  beneficiario: t?.beneficiario,
                ),
              ),
            ),
          );
          await storico(
            e.movimento,
            perId[transazioneId]?.ricorrenzaId == null
                ? EsitoBanca.abbinataManuale
                : EsitoBanca.abbinataRicorrente,
            transazioneId,
          );
          abbinate++;
        case Dubbio(:final movimento, :final candidati):
          await into(movimentiDaAbbinare).insert(
            MovimentiDaAbbinareCompanion.insert(
              id: await _idBanca(
                movimentiDaAbbinare,
                contoId,
                movimento.idEsterno,
              ),
              contoId: contoId,
              idEsterno: movimento.idEsterno,
              data: _soloGiorno(movimento.data),
              importo: movimento.importo,
              beneficiario: Value(movimento.beneficiario),
              causale: Value(movimento.causale),
              candidati: candidati.join(','),
            ),
          );
          await storico(movimento, EsitoBanca.daAbbinare, null);
          dubbi++;
        case Nuovo(:final movimento):
          // Ricorrente con importo dalla banca: il movimento è la sua volta.
          final scadenza = await _scadenzaPerMovimento(contoId, movimento);
          if (scadenza != null) {
            final id = await _confermaConMovimento(scadenza, movimento);
            await storico(movimento, EsitoBanca.abbinataRicorrente, id);
            abbinate++;
            break;
          }
          final (:id, :categorizzata) = await _inserisciDaBanca(
            contoId,
            movimento,
            categorie,
          );
          if (!categorizzata) senza++;
          await storico(movimento, EsitoBanca.nuova, id);
          idNuove.add(id);
          nuove++;
      }
    }
    if (uid != null && !conto.chiuso) {
      Future<void> salvaData() =>
          (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
            CollegamentiBancaCompanion(ultimoScarico: Value(adesso)),
          );
      // Senza novità la sola data dell'ultimo scarico non è una modifica da
      // proporre di annullare («Modifica salvata»): si salva fuori registro.
      if (nuove + abbinate + dubbi == 0) {
        await annulla.senzaRegistrare(salvaData);
      } else {
        await salvaData();
      }
    }
    return (
      nuove: nuove,
      abbinate: abbinate,
      saltate: saltate,
      daCategorizzare: senza,
      daAbbinare: dubbi,
      idNuove: idNuove,
    );
  });

  /// Unisce in trasferimenti i bonifici tra conti propri scaricati da banche
  /// diverse ([trovaTrasferimentiPropri]): le due metà prendono lo stesso
  /// `trasferimentoId` e perdono la categoria, così non contano come spesa
  /// ed entrata. Tra un conto nel budget e uno fuori budget la metà nel
  /// budget tiene la categoria ([_metaTrasferimento]). [idNuove] sono le transazioni appena scaricate. Restituisce
  /// quanti trasferimenti ha creato.
  Future<int> unisciTrasferimentiBanca(List<String> idNuove) {
    if (idNuove.isEmpty) return Future.value(0);
    return transaction(() async {
      final collegati = {
        for (final c in await elencoCollegamentiBanca()) c.contoId,
      };
      final nuove = await (select(
        transazioni,
      )..where((t) => t.id.isIn(idNuove))).get();
      if (nuove.isEmpty || collegati.length < 2) return 0;
      final primo = nuove
          .map((t) => t.data)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final dal = DateTime(
        primo.year,
        primo.month,
        primo.day - giorniTrasferimento - 1,
      );
      final righe =
          await (select(transazioni)..where(
                (t) =>
                    t.idEsterno.isNotNull() &
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.equals(false) &
                    _intera(t) &
                    t.contoId.isIn(collegati) &
                    t.data.dalGiorno(dal),
              ))
              .get();
      final coppie = trovaTrasferimentiPropri([
        for (final t in righe)
          (
            id: t.id,
            contoId: t.contoId,
            data: t.data,
            importo: t.importo,
            idEsterno: t.idEsterno,
          ),
      ], nuove: idNuove.toSet());
      final fuori = (await _regoleBudget()).contiFuori;
      final contoDi = {for (final t in righe) t.id: t.contoId};
      for (final c in coppie) {
        await _fondiInTrasferimento(
          uscita: c.uscita,
          entrata: c.entrata,
          fuoriUscita: fuori.contains(contoDi[c.uscita]),
          fuoriEntrata: fuori.contains(contoDi[c.entrata]),
        );
      }
      return coppie.length;
    });
  }

  /// Dà alle due transazioni lo stesso `trasferimentoId`. Tra un conto nel
  /// budget e uno fuori la metà nel budget è una spesa (o un'entrata) vera:
  /// tiene la sua categoria, come nei trasferimenti scritti a mano. Negli
  /// altri casi nessuna metà ha categoria.
  Future<void> _fondiInTrasferimento({
    required String uscita,
    required String entrata,
    required bool fuoriUscita,
    required bool fuoriEntrata,
  }) async {
    final trasferimentoId = _uuid.v4();
    final misto = fuoriUscita != fuoriEntrata;
    for (final (id, fuori) in [
      (uscita, fuoriUscita),
      (entrata, fuoriEntrata),
    ]) {
      final tiene = misto && !fuori;
      await (update(transazioni)..where((t) => t.id.equals(id))).write(
        TransazioniCompanion(
          trasferimentoId: Value(trasferimentoId),
          categoriaId: tiene ? const Value.absent() : const Value(null),
          meseSuccessivo: tiene ? const Value.absent() : const Value(false),
        ),
      );
    }
  }

  /// Per le transazioni nuove della banca che non sono trasferimenti: se su
  /// un altro conto c'è una transazione uguale e opposta, entro
  /// [giorniTrasferimento] giorni, l'altra metà
  /// ([trovaSuggerimentiTrasferimento]). Chiave: id della transazione.
  Future<Map<String, Transazione>> suggerimentiTrasferimento(
    Iterable<String> idTransazioni,
  ) async {
    final ids = idTransazioni.toList();
    if (ids.isEmpty) return {};
    final chiusi = {
      for (final c in await select(conti).get())
        if (c.chiuso) c.id,
    };
    final nuove =
        await (select(transazioni)..where(
              (t) =>
                  t.id.isIn(ids) &
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false) &
                  _intera(t),
            ))
            .get();
    if (nuove.isEmpty) return {};
    final primo = nuove
        .map((t) => t.data)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final dal = DateTime(
      primo.year,
      primo.month,
      primo.day - giorniTrasferimento - 1,
    );
    final altre =
        await (select(transazioni)..where(
              (t) =>
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false) &
                  _intera(t) &
                  t.data.dalGiorno(dal),
            ))
            .get();
    TransazioneRegistro registro(Transazione t) => (
      id: t.id,
      contoId: t.contoId,
      data: t.data,
      importo: t.importo,
      idEsterno: t.idEsterno,
    );
    final perId = {for (final t in altre) t.id: t};
    final scelte = trovaSuggerimentiTrasferimento(
      nuove: [
        for (final t in nuove)
          if (!chiusi.contains(t.contoId)) registro(t),
      ],
      altre: [
        for (final t in altre)
          if (!chiusi.contains(t.contoId)) registro(t),
      ],
    );
    return {
      for (final MapEntry(:key, :value) in scelte.entries) key: ?perId[value],
    };
  }

  /// Conferma un suggerimento: le due transazioni diventano un trasferimento
  /// (uscita ed entrata si riconoscono dal segno). Falso se una non esiste
  /// più, è già un trasferimento o i segni non sono opposti.
  Future<bool> confermaTrasferimentoSuggerito(String idA, String idB) =>
      transaction(() async {
        final righe = await (select(
          transazioni,
        )..where((t) => t.id.isIn([idA, idB]))).get();
        if (righe.length != 2 ||
            righe.any((t) => t.trasferimentoId != null) ||
            righe[0].importo != -righe[1].importo ||
            righe[0].importo == 0) {
          return false;
        }
        final fuori = (await _regoleBudget()).contiFuori;
        final uscita = righe.firstWhere((t) => t.importo < 0);
        final entrata = righe.firstWhere((t) => t.importo > 0);
        await _fondiInTrasferimento(
          uscita: uscita.id,
          entrata: entrata.id,
          fuoriUscita: fuori.contains(uscita.contoId),
          fuoriEntrata: fuori.contains(entrata.contoId),
        );
        return true;
      });

  /// Transazioni già scaricate con la descrizione lunga della banca come
  /// beneficiario: il beneficiario diventa il nome breve
  /// ([pulisciBeneficiario]) e il testo intero passa nella nota, se è vuota.
  /// Senza nota libera non si tocca nulla, così il testo non si perde.
  Future<void> _accorciaBeneficiari(List<Transazione> righe) async {
    for (final t in righe) {
      final b = t.beneficiario;
      if (t.idEsterno == null || b == null || t.trasferimentoId != null) {
        continue;
      }
      final breve = pulisciBeneficiario(b);
      if (breve == b || (t.nota != null && t.nota != b)) continue;
      await (update(transazioni)..where((r) => r.id.equals(t.id))).write(
        TransazioniCompanion(beneficiario: Value(breve), nota: Value(b)),
      );
    }
  }

  /// Regole e ultime categorie dei beneficiari, per i movimenti nuovi del
  /// conto [contoId]. Su un conto fuori budget le transazioni non hanno
  /// categoria: nessuna regola.
  Future<
    ({
      List<RegolaBeneficiario> regole,
      Map<String, String> ultime,
      bool fuoriBudget,
    })
  >
  _categorieBanca(String contoId) async {
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingleOrNull();
    if (conto?.fuoriBudget ?? false) {
      return (
        regole: const <RegolaBeneficiario>[],
        ultime: const <String, String>{},
        fuoriBudget: true,
      );
    }
    final regole = [
      for (final r in await select(regoleBeneficiario).get())
        (testo: r.testo, categoriaId: r.categoriaId),
    ];
    final ultime = <String, String>{};
    for (final b in await beneficiariPerModulo()) {
      if (b.categoriaId case final c?) ultime[chiaveTesto(b.nome)] = c;
    }
    return (regole: regole, ultime: ultime, fuoriBudget: false);
  }

  /// Aggiunge un movimento della banca come transazione nuova. Restituisce
  /// l'id e se ha una categoria (falso per un'uscita rimasta senza).
  Future<({String id, bool categorizzata})> _inserisciDaBanca(
    String contoId,
    MovimentoBanca movimento,
    ({
      List<RegolaBeneficiario> regole,
      Map<String, String> ultime,
      bool fuoriBudget,
    })
    categorie,
  ) async {
    final categoria = movimento.importo < 0
        ? categoriaPer(
            movimento,
            regole: categorie.regole,
            ultime: categorie.ultime,
          )
        : null;
    final id = await _idBanca(transazioni, contoId, movimento.idEsterno);
    await into(transazioni).insert(
      TransazioniCompanion.insert(
        id: id,
        contoId: contoId,
        data: _soloGiorno(movimento.data),
        importo: movimento.importo,
        beneficiario: Value(movimento.beneficiario),
        categoriaId: Value(categoria),
        nota: Value(
          movimento.causale == movimento.beneficiario
              ? null
              : movimento.causale,
        ),
        idEsterno: Value(movimento.idEsterno),
        // Il movimento viene dalla banca: è già confermato.
        riconciliata: const Value(true),
      ),
    );
    return (
      id: id,
      categorizzata:
          movimento.importo >= 0 || categoria != null || categorie.fuoriBudget,
    );
  }

  /// Movimenti della banca in attesa di scelta ("Da abbinare"), ognuno con
  /// le transazioni candidate ancora libere (non legate alla banca), dalla
  /// più vicina per data.
  Future<List<({MovimentoDaAbbinare movimento, List<Transazione> candidate})>>
  daAbbinare() async {
    final righe = await (select(
      movimentiDaAbbinare,
    )..orderBy([(m) => OrderingTerm.desc(m.data)])).get();
    final ids = {for (final r in righe) ...r.candidati.split(',')};
    final trovate = {
      for (final t in await (select(
        transazioni,
      )..where((t) => t.id.isIn(ids) & t.idEsterno.isNull())).get())
        t.id: t,
    };
    return [
      for (final r in righe)
        (
          movimento: r,
          candidate: [for (final id in r.candidati.split(',')) ?trovate[id]],
        ),
    ];
  }

  /// Il movimento in attesa [id] è la transazione [transazioneId]: questa
  /// riceve l'id della banca (tiene categoria e note) e il movimento esce
  /// dalla lista.
  Future<void> abbinaMovimento(String id, String transazioneId) =>
      transaction(() async {
        final m = await (select(
          movimentiDaAbbinare,
        )..where((r) => r.id.equals(id))).getSingleOrNull();
        if (m == null) return;
        final t = await (select(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).getSingleOrNull();
        // Sparita nel frattempo, o già di un altro movimento: resta in lista.
        if (t == null || t.idEsterno != null) return;
        await (update(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).write(
          TransazioniCompanion(
            idEsterno: Value(m.idEsterno),
            riconciliata: const Value(true),
            nota: Value(
              notaConDicitura(
                t.nota,
                m.causale ?? m.beneficiario,
                beneficiario: t.beneficiario,
              ),
            ),
          ),
        );
        await _registraStoricoDa(
          m,
          t.ricorrenzaId == null
              ? EsitoBanca.abbinataManuale
              : EsitoBanca.abbinataRicorrente,
          transazioneId,
        );
        await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(id))).go();
      });

  /// Il movimento in attesa [id] non va nel registro (per esempio è già
  /// registrato in un altro modo): esce dalla lista, resta nello storico come
  /// ignorato e non torna con gli scarichi successivi.
  Future<void> ignoraMovimento(String id) => transaction(() async {
    final m = await (select(
      movimentiDaAbbinare,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (m == null) return;
    await _registraStoricoDa(m, EsitoBanca.ignorato, null);
    await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(id))).go();
  });

  /// Rimette in "Da abbinare" il movimento ignorato [storicoId], con le
  /// candidate di oggi; se non ce ne sono entra nel registro come nuovo.
  Future<void> ripristinaIgnorato(String storicoId) => transaction(() async {
    final s = await (select(
      storicoBanca,
    )..where((r) => r.id.equals(storicoId))).getSingleOrNull();
    if (s == null || s.esito != EsitoBanca.ignorato) return;
    final movimento = MovimentoBanca(
      idEsterno: s.idEsterno,
      data: s.data,
      importo: s.importo,
      beneficiario: s.beneficiario,
      causale: s.causale,
      contabilizzato: true,
    );
    final presenti = await (select(
      transazioni,
    )..where((t) => t.contoId.equals(s.contoId))).get();
    final esito = confrontaMovimenti(
      movimenti: [movimento],
      noti: const {},
      presenti: [
        for (final t in presenti)
          if (!t.saldoIniziale)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
      ],
    ).single;
    // Rimesso in lista anche con una sola candidata: la scelta è dell'utente.
    final candidati = switch (esito) {
      Dubbio(:final candidati) => candidati,
      Abbinato(:final transazioneId) => [transazioneId],
      _ => const <String>[],
    };
    if (candidati.isEmpty) {
      final (:id, categorizzata: _) = await _inserisciDaBanca(
        s.contoId,
        movimento,
        await _categorieBanca(s.contoId),
      );
      await (update(storicoBanca)..where((r) => r.id.equals(storicoId))).write(
        StoricoBancaCompanion(
          esito: const Value(EsitoBanca.nuova),
          transazioneId: Value(id),
        ),
      );
      return;
    }
    await into(movimentiDaAbbinare).insert(
      MovimentiDaAbbinareCompanion.insert(
        id: await _idBanca(movimentiDaAbbinare, s.contoId, s.idEsterno),
        contoId: s.contoId,
        idEsterno: s.idEsterno,
        data: s.data,
        importo: s.importo,
        beneficiario: Value(s.beneficiario),
        causale: Value(s.causale),
        candidati: candidati.join(','),
      ),
    );
    await (update(storicoBanca)..where((r) => r.id.equals(storicoId))).write(
      const StoricoBancaCompanion(esito: Value(EsitoBanca.daAbbinare)),
    );
  });

  /// Il movimento in attesa [id] è nuovo: diventa una transazione del conto,
  /// con la categoria delle regole, e esce dalla lista.
  Future<void> movimentoNuovo(String id) => transaction(() async {
    final m = await (select(
      movimentiDaAbbinare,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (m == null) return;
    final nuova = await _inserisciDaBanca(
      m.contoId,
      MovimentoBanca(
        idEsterno: m.idEsterno,
        data: m.data,
        importo: m.importo,
        beneficiario: m.beneficiario,
        causale: m.causale,
        contabilizzato: true,
      ),
      await _categorieBanca(m.contoId),
    );
    await _registraStoricoDa(m, EsitoBanca.nuova, nuova.id);
    await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(m.id))).go();
  });

  /// Segna nello storico il movimento in attesa [m] con l'[esito].
  Future<void> _registraStoricoDa(
    MovimentoDaAbbinare m,
    EsitoBanca esito,
    String? transazioneId,
  ) async => _registraStorico(
    contoId: m.contoId,
    idEsterno: m.idEsterno,
    banca: await _bancaDelConto(m.contoId),
    data: m.data,
    importo: m.importo,
    beneficiario: m.beneficiario,
    causale: m.causale,
    esito: esito,
    transazioneId: transazioneId,
    scaricatoIl: null,
  );

  /// Scrive o aggiorna la riga dello storico del movimento [idEsterno] del
  /// conto [contoId]. Su una riga che c'è già restano banca e data dello
  /// scarico, se le nuove mancano.
  Future<void> _registraStorico({
    required String contoId,
    required String idEsterno,
    required String? banca,
    required DateTime data,
    required int importo,
    required String? beneficiario,
    required String? causale,
    required EsitoBanca esito,
    required String? transazioneId,
    required DateTime? scaricatoIl,
  }) async {
    final esistente =
        await (select(storicoBanca)..where(
              (s) => s.contoId.equals(contoId) & s.idEsterno.equals(idEsterno),
            ))
            .get();
    if (esistente.isEmpty) {
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(contoId, idEsterno),
          contoId: contoId,
          idEsterno: idEsterno,
          banca: Value(banca),
          data: data,
          importo: importo,
          beneficiario: Value(beneficiario),
          causale: Value(causale),
          esito: esito,
          transazioneId: Value(transazioneId),
          scaricatoIl: Value(scaricatoIl),
        ),
      );
      return;
    }
    await (update(
      storicoBanca,
    )..where((s) => s.id.equals(esistente.first.id))).write(
      StoricoBancaCompanion(
        esito: Value(esito),
        transazioneId: Value(transazioneId),
        banca: banca == null ? const Value.absent() : Value(banca),
        scaricatoIl: scaricatoIl == null
            ? const Value.absent()
            : Value(scaricatoIl),
      ),
    );
  }

  /// Banca collegata al conto [contoId], se c'è.
  static String _idStorico(String contoId, String idEsterno) =>
      _idDa('storico:$contoId:$idEsterno');

  Future<String?> _bancaDelConto(String contoId) async =>
      (await (select(collegamentiBanca)
                ..where((c) => c.contoId.equals(contoId))
                ..limit(1))
              .getSingleOrNull())
          ?.banca;

  /// Migrazione alla versione 13: lo storico parte dai movimenti già
  /// scaricati (nel registro o in "Da abbinare"). Per quelli nel registro
  /// si sa solo se vengono da una ricorrente.
  Future<void> _ricostruisciStorico() async {
    final banche = {
      for (final c in await select(collegamentiBanca).get()) c.contoId: c.banca,
    };
    // I movimenti già nello storico si saltano e l'id dipende solo da conto
    // e id della banca: rifare la migrazione (anche su due dispositivi che
    // poi si sincronizzano) non crea doppioni.
    final presenti = {
      for (final s in await select(storicoBanca).get())
        (s.contoId, s.idEsterno),
    };
    final scaricate = await (select(
      transazioni,
    )..where((t) => t.idEsterno.isNotNull())).get();
    for (final t in scaricate) {
      if (!presenti.add((t.contoId, t.idEsterno!))) continue;
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(t.contoId, t.idEsterno!),
          contoId: t.contoId,
          idEsterno: t.idEsterno!,
          banca: Value(banche[t.contoId]),
          data: t.data,
          importo: t.importo,
          beneficiario: Value(t.beneficiario),
          causale: Value(t.nota),
          esito: t.ricorrenzaId == null
              ? EsitoBanca.registrato
              : EsitoBanca.abbinataRicorrente,
          transazioneId: Value(t.id),
        ),
      );
    }
    for (final m in await select(movimentiDaAbbinare).get()) {
      if (!presenti.add((m.contoId, m.idEsterno))) continue;
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(m.contoId, m.idEsterno),
          contoId: m.contoId,
          idEsterno: m.idEsterno,
          banca: Value(banche[m.contoId]),
          data: m.data,
          importo: m.importo,
          beneficiario: Value(m.beneficiario),
          causale: Value(m.causale),
          esito: EsitoBanca.daAbbinare,
        ),
      );
    }
  }

  /// Storico dei movimenti scaricati, dal più recente, ognuno con la
  /// transazione legata (se esiste ancora) e il nome della sua categoria.
  Future<
    List<
      ({
        MovimentoStorico movimento,
        Transazione? transazione,
        String? categoria,
      })
    >
  >
  storicoMovimentiBanca() async {
    final righe =
        await (select(storicoBanca)..orderBy([
              (s) => OrderingTerm.desc(s.data),
              (s) => OrderingTerm.desc(s.importo),
            ]))
            .get();
    final ids = {for (final r in righe) ?r.transazioneId};
    final trans = {
      for (final t in await (select(
        transazioni,
      )..where((t) => t.id.isIn(ids))).get())
        t.id: t,
    };
    final categorie = {
      for (final (g, c) in [
        ...await categorieOrdinate(),
        ...await categorieOrdinate(nascoste: true),
      ])
        c.id: '${g.nome}: ${c.nome}',
    };
    final divise = await nomiDivise();
    return [
      for (final r in righe)
        if (trans[r.transazioneId] case final t)
          (
            movimento: r,
            transazione: t,
            categoria: divise[t?.id] ?? categorie[t?.categoriaId],
          ),
    ];
  }

  /// Coppie di doppioni già nel registro: una transazione arrivata dalla
  /// banca e una inserita a mano sullo stesso conto, stesso importo, data
  /// vicina (vedi [trovaDoppioniImportati]). Dalla più recente.
  Future<List<({Transazione banca, Transazione manuale})>>
  doppioniImportati() async {
    // Una metà di trasferimento può essere la voce scritta a mano, mai la
    // copia della banca da eliminare: già confermata, resta fuori.
    final tutte =
        await (select(transazioni)..where(
              (t) =>
                  t.saldoIniziale.equals(false) &
                  (t.trasferimentoId.isNull() | t.idEsterno.isNull()),
            ))
            .get();
    final perId = {for (final t in tutte) t.id: t};
    final coppie = [
      for (final c in trovaDoppioniImportati([
        for (final t in tutte)
          (
            id: t.id,
            contoId: t.contoId,
            data: t.data,
            importo: t.importo,
            idEsterno: t.idEsterno,
          ),
      ]))
        (banca: perId[c.banca]!, manuale: perId[c.manuale]!),
    ]..sort((a, b) => b.banca.data.compareTo(a.banca.data));
    return coppie;
  }

  /// Coppie unite al massimo in una volta, perché l'operazione resti
  /// annullabile (due righe del registro per coppia).
  static const maxCoppieUnite = RegistroAnnulla.maxRigheOperazione ~/ 2 - 10;

  /// Migrazione alla versione 14: le transazioni legate alla banca sono
  /// riconciliate e quelle abbinate a mano ricevono in coda alla nota il
  /// testo della banca, se non c'è già.
  Future<void> _conciliaAbbinateBanca() async {
    await (update(
          transazioni,
        )..where((t) => t.idEsterno.isNotNull() & t.riconciliata.equals(false)))
        .write(const TransazioniCompanion(riconciliata: Value(true)));
    final abbinate =
        await (select(storicoBanca)..where(
              (s) =>
                  s.transazioneId.isNotNull() &
                  s.esito.isInValues([
                    EsitoBanca.abbinataManuale,
                    EsitoBanca.abbinataRicorrente,
                  ]),
            ))
            .get();
    for (final s in abbinate) {
      final t = await (select(
        transazioni,
      )..where((t) => t.id.equals(s.transazioneId!))).getSingleOrNull();
      if (t == null) continue;
      final nota = notaConDicitura(
        t.nota,
        s.causale ?? s.beneficiario,
        beneficiario: t.beneficiario,
      );
      if (nota == t.nota) continue;
      await (update(transazioni)..where((r) => r.id.equals(t.id))).write(
        TransazioniCompanion(nota: Value(nota)),
      );
    }
  }

  /// Unisce le coppie di doppioni ([doppioniImportati]): la transazione
  /// inserita a mano riceve l'id della banca e tiene data, categoria e note;
  /// prende dalla copia della banca solo i campi che le mancano (categoria,
  /// beneficiario, nota) e lo stato di riconciliata. La copia della banca si
  /// elimina. Si annulla come le altre modifiche. Restituisce quante coppie
  /// ha unito (al massimo [maxCoppieUnite]).
  Future<int> unisciDoppioni(
    List<({String banca, String manuale})> coppie,
  ) => transaction(() async {
    var unite = 0;
    for (final c in coppie.take(maxCoppieUnite)) {
      final b = await (select(
        transazioni,
      )..where((t) => t.id.equals(c.banca))).getSingleOrNull();
      final m = await (select(
        transazioni,
      )..where((t) => t.id.equals(c.manuale))).getSingleOrNull();
      if (b == null ||
          m == null ||
          b.idEsterno == null ||
          m.idEsterno != null ||
          b.importo != m.importo ||
          b.contoId != m.contoId) {
        continue;
      }
      // La divisione della copia della banca passa a quella scritta a
      // mano, se questa non ha già una categoria o delle parti sue.
      var divisa = (await partiDi(m.id)).isNotEmpty;
      if (!divisa &&
          m.categoriaId == null &&
          m.trasferimentoId == null &&
          (await partiDi(b.id)).isNotEmpty) {
        await (update(partiTransazione)
              ..where((p) => p.transazioneId.equals(b.id)))
            .write(PartiTransazioneCompanion(transazioneId: Value(m.id)));
        divisa = true;
      }
      await (delete(transazioni)..where((t) => t.id.equals(b.id))).go();
      await (update(storicoBanca)..where(
            (s) =>
                s.contoId.equals(b.contoId) & s.idEsterno.equals(b.idEsterno!),
          ))
          .write(
            StoricoBancaCompanion(
              transazioneId: Value(m.id),
              esito: Value(
                m.ricorrenzaId == null
                    ? EsitoBanca.abbinataManuale
                    : EsitoBanca.abbinataRicorrente,
              ),
            ),
          );
      await (update(transazioni)..where((t) => t.id.equals(m.id))).write(
        TransazioniCompanion(
          idEsterno: Value(b.idEsterno),
          // Un trasferimento resta senza categoria.
          categoriaId: Value(
            m.trasferimentoId == null && !divisa
                ? m.categoriaId ?? b.categoriaId
                : m.categoriaId,
          ),
          meseSuccessivo: divisa ? const Value(false) : const Value.absent(),
          beneficiario: Value(m.beneficiario ?? b.beneficiario),
          nota: Value(
            notaConDicitura(
              m.nota,
              b.nota ?? b.beneficiario,
              beneficiario: m.beneficiario ?? b.beneficiario,
            ),
          ),
          riconciliata: const Value(true),
        ),
      );
      unite++;
    }
    return unite;
  });
}

/// Come contano per il budget i movimenti quando ci sono conti fuori budget.
class _RegoleBudget {
  const _RegoleBudget(this.contiFuori, this.trasferimentiVersoFuori);

  final Set<String> contiFuori;

  /// Trasferimenti con una metà su un conto fuori budget.
  final Set<String> trasferimentiVersoFuori;

  /// Il movimento visto dal budget, oppure `null` se la transazione è su un
  /// conto fuori budget. Un trasferimento verso un conto fuori budget conta,
  /// sul lato nel budget, come un'uscita (o un'entrata) normale.
  MovimentoBudget? movimento(Transazione t) {
    if (contiFuori.contains(t.contoId)) return null;
    final id = t.trasferimentoId;
    return MovimentoBudget(
      data: t.data,
      importo: t.importo,
      categoriaId: t.categoriaId,
      trasferimento: id != null && !trasferimentiVersoFuori.contains(id),
      meseSuccessivo: t.meseSuccessivo,
      saldoIniziale: t.saldoIniziale,
    );
  }
}
