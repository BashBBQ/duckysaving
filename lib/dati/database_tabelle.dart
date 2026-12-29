// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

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

  /// Ultimi saldi letti dalla banca (JSON di `SaldiBanca`, con data e ora
  /// dello scarico): viaggiano con il budget, così ogni dispositivo vede gli
  /// stessi. `null` = ancora nessuno.
  TextColumn get saldi => text().nullable()();

  /// Id dei conti dell'app che sulla banca stanno dentro questo conto
  /// (JSON, lista di testi): viaggia con il budget. `null` = mai scelto sul
  /// budget, si ripiega sul vecchio elenco del portachiavi.
  TextColumn get accantonati => text().nullable()();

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
