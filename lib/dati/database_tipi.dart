// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Una scadenza da confermare con la sua ricorrenza.
class RigaDaConfermare {
  const RigaDaConfermare({required this.scadenza, required this.ricorrenza});

  final ScadenzaInAttesa scadenza;
  final RigaRicorrenza ricorrenza;
}

/// Una spesa ricorrente prevista entro la fine del mese.
class SpesaPrevista {
  const SpesaPrevista({
    required this.data,
    required this.importo,
    required this.conto,
    this.beneficiario,
    this.categoria,
  });

  final DateTime data;

  /// Centesimi, positivi; zero se l'importo è variabile.
  final int importo;
  final String conto;
  final String? beneficiario;
  final String? categoria;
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
