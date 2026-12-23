// SPDX-License-Identifier: GPL-3.0-or-later
/// Importazione da un foglio di calcolo qualsiasi (`.xlsx`, CSV, foglio
/// Google scaricato): abbinamento delle colonne, lettura delle righe e
/// riconoscimento dei doppioni.
///
/// Un foglio può contenere due cose diverse:
///
/// - **transazioni**: una riga per movimento, con data, importo (oppure
///   uscite ed entrate in due colonne), beneficiario, categoria, nota e
///   conto. Vale anche per gli estratti conto delle banche;
/// - **piano del budget**: una riga per categoria con l'importo previsto
///   ogni mese, e facoltativamente il gruppo.
///
/// Tutto il codice di questo file è indipendente dal database e lavora in
/// centesimi interi.
library;

import 'dart:typed_data';

import '../core/importo.dart';
import '../core/movimenti_banca.dart' show giorniTra;
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'tabella.dart';

/// Che cosa contiene il foglio.
enum TipoFoglio { transazioni, budget }

/// Le informazioni che si possono leggere da una colonna.
enum Campo {
  data,
  importo,
  uscita,
  entrata,
  beneficiario,
  categoria,
  nota,
  conto,
  gruppo;

  /// Nome del campo nella lingua dell'app.
  String etichetta(AppLocalizations l) => switch (this) {
    data => l.data,
    importo => l.importo,
    uscita => l.impCampoUscita,
    entrata => l.impCampoEntrata,
    beneficiario => l.beneficiario,
    categoria => l.categoria,
    nota => l.nota,
    conto => l.conto,
    gruppo => l.gruppo,
  };

  /// I campi che servono per ogni tipo di foglio, nell'ordine in cui si
  /// mostrano.
  static List<Campo> per(TipoFoglio tipo) => switch (tipo) {
    TipoFoglio.transazioni => const [
      data,
      importo,
      uscita,
      entrata,
      beneficiario,
      categoria,
      nota,
      conto,
    ],
    TipoFoglio.budget => const [gruppo, categoria, importo],
  };
}

/// Come leggere un foglio: tipo, riga delle intestazioni e colonna di ogni
/// campo.
class Mappatura {
  const Mappatura({
    required this.tipo,
    this.intestazione = -1,
    this.colonne = const {},
    this.usciteInPositivo = false,
  });

  final TipoFoglio tipo;

  /// Indice della riga con i nomi delle colonne (0 è la prima), oppure -1 se
  /// il foglio non ne ha: allora si legge dalla prima riga.
  final int intestazione;

  /// Colonna (0 è la A) di ogni campo usato.
  final Map<Campo, int> colonne;

  /// Con una sola colonna "Importo": vero se le uscite sono scritte come
  /// numeri positivi e le entrate come negativi (succede negli estratti
  /// delle carte di credito).
  final bool usciteInPositivo;

  Mappatura copiaCon({
    TipoFoglio? tipo,
    int? intestazione,
    Map<Campo, int>? colonne,
    bool? usciteInPositivo,
  }) => Mappatura(
    tipo: tipo ?? this.tipo,
    intestazione: intestazione ?? this.intestazione,
    colonne: colonne ?? this.colonne,
    usciteInPositivo: usciteInPositivo ?? this.usciteInPositivo,
  );

  /// Stessa mappatura con [campo] sulla colonna [colonna], oppure senza
  /// [campo] se [colonna] è `null`. Una colonna serve a un solo campo.
  Mappatura conColonna(Campo campo, int? colonna) {
    final nuove = Map.of(colonne)..remove(campo);
    if (colonna != null) {
      nuove.removeWhere((_, c) => c == colonna);
      nuove[campo] = colonna;
    }
    return copiaCon(colonne: nuove);
  }

  /// Che cosa manca per poter leggere il foglio, oppure `null`.
  Messaggio? get mancante {
    bool ha(Campo c) => colonne.containsKey(c);
    switch (tipo) {
      case TipoFoglio.transazioni:
        if (!ha(Campo.data)) return (l) => l.impMancaData;
        if (!ha(Campo.importo) && !ha(Campo.uscita) && !ha(Campo.entrata)) {
          return (l) => l.impMancaImporto;
        }
      case TipoFoglio.budget:
        if (!ha(Campo.categoria)) return (l) => l.impMancaCategorie;
        if (!ha(Campo.importo)) return (l) => l.impMancaImportoPrevisto;
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// Proposta automatica delle colonne

/// Nome di colonna semplificato: minuscolo, senza accenti né simboli.
String _semplice(String testo) {
  const accenti = {
    'à': 'a', 'á': 'a', 'è': 'e', 'é': 'e', 'ì': 'i', 'í': 'i', //
    'ò': 'o', 'ó': 'o', 'ù': 'u', 'ú': 'u',
  };
  final buffer = StringBuffer();
  for (final c in testo.toLowerCase().split('')) {
    buffer.write(accenti[c] ?? c);
  }
  return buffer.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Nomi di colonna riconosciuti per ogni campo, dal più preciso al più
/// generico. Ogni voce è l'inizio del nome semplificato.
const Map<Campo, List<String>> _sinonimi = {
  Campo.data: [
    'data contabile',
    'data operazione',
    'data movimento',
    'data',
    'date',
    'giorno',
    'booking date',
    'transaction date',
    'posting date',
    'value date',
    'day',
  ],
  Campo.uscita: [
    'uscite',
    'uscita',
    'addebiti',
    'addebito',
    'dare',
    'outflow',
    'importo uscita',
    'prelievi',
    'expense',
    'expenses',
    'debit',
    'debits',
    'withdrawal',
    'withdrawals',
    'money out',
    'paid out',
    'spent',
  ],
  Campo.entrata: [
    'entrate',
    'entrata',
    'accrediti',
    'accredito',
    'avere',
    'inflow',
    'importo entrata',
    'versamenti',
    'income',
    'credit',
    'credits',
    'deposit',
    'deposits',
    'money in',
    'paid in',
    'received',
  ],
  Campo.importo: [
    'importo mensile',
    'budget previsto',
    'previsto',
    'assegnato',
    'importo',
    'amount',
    'ammontare',
    'valore',
    'budget',
    'monthly amount',
    'planned',
    'planned amount',
    'budgeted',
    'assigned',
    'value',
    'sum',
  ],
  Campo.beneficiario: [
    'beneficiario',
    'payee',
    'esercente',
    'controparte',
    'merchant',
    'descrizione',
    'description',
    'nome',
    'name',
    'vendor',
    'counterparty',
    'recipient',
  ],
  Campo.categoria: ['categoria', 'category', 'voce', 'categories', 'item'],
  Campo.nota: [
    'nota',
    'note',
    'memo',
    'causale',
    'descrizione',
    'description',
    'dettagli',
    'notes',
    'details',
    'reference',
    'remittance information',
  ],
  Campo.conto: ['conto', 'account', 'carta', 'card', 'account name'],
  Campo.gruppo: [
    'gruppo',
    'group',
    'macrocategoria',
    'category group',
    'master category',
  ],
};

/// Quanto bene [nome] corrisponde a [campo]: 0 è il sinonimo migliore,
/// `null` nessuna corrispondenza.
int? _punteggio(Campo campo, String nome) {
  final s = _semplice(nome);
  if (s.isEmpty) return null;
  final sinonimi = _sinonimi[campo]!;
  for (final (i, sin) in sinonimi.indexed) {
    if (s == sin || s.startsWith('$sin ')) return i;
  }
  return null;
}

/// Prova a capire tipo di foglio, riga delle intestazioni e colonne.
Mappatura proponiMappatura(Foglio foglio) {
  // La riga delle intestazioni è, tra le prime 20, quella con più nomi
  // riconosciuti: negli estratti conto le colonne arrivano dopo qualche riga
  // di presentazione.
  var migliore = -1;
  var riconosciuti = 0;
  for (var r = 0; r < foglio.righe.length && r < 20; r++) {
    var n = 0;
    for (final c in foglio.righe[r]) {
      if (c.numero || c.isEmpty) continue;
      if (Campo.values.any((campo) => _punteggio(campo, c.testo) != null)) n++;
    }
    if (n > riconosciuti) (migliore, riconosciuti) = (r, n);
  }
  if (migliore < 0 || riconosciuti < 2) {
    return const Mappatura(tipo: TipoFoglio.transazioni);
  }
  final intestazione = foglio.righe[migliore];

  Map<Campo, int> colonnePer(List<Campo> campi) {
    final colonne = <Campo, int>{};
    for (final campo in campi) {
      int? scelta;
      int? punti;
      for (final (i, c) in intestazione.indexed) {
        if (colonne.containsValue(i) || c.numero) continue;
        final p = _punteggio(campo, c.testo);
        if (p != null && (punti == null || p < punti)) (scelta, punti) = (i, p);
      }
      if (scelta != null) colonne[campo] = scelta;
    }
    return colonne;
  }

  final transazioni = colonnePer(const [
    Campo.data,
    Campo.uscita,
    Campo.entrata,
    Campo.categoria,
    Campo.conto,
    Campo.beneficiario,
    Campo.nota,
    Campo.importo,
  ]);
  // Con uscite ed entrate separate l'importo unico non serve.
  if (transazioni.containsKey(Campo.uscita) ||
      transazioni.containsKey(Campo.entrata)) {
    transazioni.remove(Campo.importo);
  }
  if (transazioni.containsKey(Campo.data)) {
    return Mappatura(
      tipo: TipoFoglio.transazioni,
      intestazione: migliore,
      colonne: transazioni,
    );
  }
  return Mappatura(
    tipo: TipoFoglio.budget,
    intestazione: migliore,
    colonne: colonnePer(const [Campo.categoria, Campo.gruppo, Campo.importo]),
  );
}

/// Nome da mostrare per una colonna: la lettera e, se c'è, l'intestazione.
String nomeColonna(
  AppLocalizations l,
  Foglio foglio,
  Mappatura m,
  int colonna,
) {
  final titolo = foglio.cella(m.intestazione, colonna).testo.trim();
  final lettera = letteraColonna(colonna);
  return titolo.isEmpty ? l.impColonnaLettera(lettera) : '$lettera · $titolo';
}

// ---------------------------------------------------------------------------
// Importi e date

/// Errore di una singola cella; il messaggio va nell'elenco delle righe
/// scartate.
class CellaNonValida implements Exception {
  CellaNonValida(this.testo);

  final Messaggio testo;

  /// Il messaggio in italiano, per i registri e i test.
  String get messaggio => testo(lProvvisoria);

  @override
  String toString() => messaggio;
}

/// Importo di una cella in centesimi; `null` se la cella è vuota.
int? importoCella(Cella cella) {
  if (cella.isEmpty) return null;
  if (cella.numero) {
    final v = centesimiDaNumero(cella.testo);
    if (v == null) throw CellaNonValida((l) => l.impCellaImporto('$cella'));
    return v;
  }
  try {
    return centesimiDaTesto(cella.testo);
  } on ImportoNonValido {
    throw CellaNonValida((l) => l.impCellaImporto(cella.testo));
  }
}

/// Ordine di giorno e mese nelle date scritte con le barre.
enum OrdineData { giornoMese, meseGiorno }

/// Capisce se le date sono "gg/mm/aaaa" o "mm/gg/aaaa" guardando quale delle
/// due parti supera 12; in caso di dubbio si sceglie il formato italiano.
OrdineData ordineDate(Iterable<Cella> celle) {
  for (final c in celle) {
    if (c.numero) continue;
    final parti = c.testo
        .trim()
        .split(RegExp(r'[\sT]'))
        .first
        .split(RegExp(r'[/.\-]'));
    if (parti.length != 3 || parti[0].length == 4) continue;
    final a = int.tryParse(parti[0]) ?? 0;
    final b = int.tryParse(parti[1]) ?? 0;
    if (a > 12 && b <= 12) return OrdineData.giornoMese;
    if (b > 12 && a <= 12) return OrdineData.meseGiorno;
  }
  return OrdineData.giornoMese;
}

const _mesiScritti = {
  'gen': 1, 'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'mag': 5, 'may': 5, //
  'giu': 6, 'jun': 6, 'lug': 7, 'jul': 7, 'ago': 8, 'aug': 8, 'set': 9,
  'sep': 9, 'ott': 10, 'oct': 10, 'nov': 11, 'dic': 12, 'dec': 12,
};

/// Data di una cella: numero di giorni di Excel, "gg/mm/aaaa" (o con
/// trattini e punti, anno anche a due cifre), "aaaa-mm-gg", "3 nov 2026",
/// con o senza l'ora. `null` se la cella è vuota.
DateTime? dataCella(Cella cella, OrdineData ordine) {
  if (cella.isEmpty) return null;
  final testo = cella.testo.trim();
  if (cella.numero) {
    var giorni = int.tryParse(testo.split('.').first);
    // Nel calendario 1904 il giorno 0 è 1462 giorni più avanti.
    if (giorni != null && cella.data1904) giorni += 1462;
    if (giorni == null || giorni < 1 || giorni > 2958465) {
      throw CellaNonValida((l) => l.impCellaData(testo));
    }
    // Excel conta i giorni dal 30 dicembre 1899 (con il finto 29 febbraio
    // 1900, che per le date reali non conta).
    final d = DateTime.utc(1899, 12, 30).add(Duration(days: giorni));
    return DateTime(d.year, d.month, d.day);
  }
  final soloData = testo.split(RegExp(r'T|\s+\d{1,2}:')).first.trim();
  final parti = soloData.split(RegExp(r'[/.\-\s]+'));
  if (parti.length != 3) throw CellaNonValida((l) => l.impCellaData(testo));
  int? numero(String p) => int.tryParse(p);
  int anno, mese, giorno;
  final meseScritto =
      _mesiScritti[parti[1].toLowerCase().padRight(3).substring(0, 3)];
  if (parti[0].length == 4) {
    (anno, mese, giorno) = (
      numero(parti[0]) ?? -1,
      numero(parti[1]) ?? -1,
      numero(parti[2]) ?? -1,
    );
  } else if (meseScritto != null) {
    (giorno, mese, anno) = (
      numero(parti[0]) ?? -1,
      meseScritto,
      numero(parti[2]) ?? -1,
    );
  } else if (ordine == OrdineData.giornoMese) {
    (giorno, mese, anno) = (
      numero(parti[0]) ?? -1,
      numero(parti[1]) ?? -1,
      numero(parti[2]) ?? -1,
    );
  } else {
    (mese, giorno, anno) = (
      numero(parti[0]) ?? -1,
      numero(parti[1]) ?? -1,
      numero(parti[2]) ?? -1,
    );
  }
  if (anno >= 0 && anno < 100) anno += 2000;
  final data = DateTime(anno, mese, giorno);
  if (anno < 1900 ||
      mese < 1 ||
      mese > 12 ||
      giorno < 1 ||
      data.month != mese) {
    throw CellaNonValida((l) => l.impCellaData(testo));
  }
  return data;
}

// ---------------------------------------------------------------------------
// Lettura delle righe

/// Una transazione letta dal foglio.
class MovimentoFoglio {
  const MovimentoFoglio({
    required this.riga,
    required this.data,
    required this.importo,
    this.beneficiario,
    this.categoria,
    this.nota,
    this.conto,
  });

  /// Numero della riga nel foglio (1 è la prima).
  final int riga;
  final DateTime data;

  /// Centesimi, negativi per le uscite; zero se la riga non ha importo (un
  /// promemoria, come in DuckySaving).
  final int importo;
  final String? beneficiario;
  final String? categoria;
  final String? nota;
  final String? conto;
}

/// Una categoria del piano del budget con l'importo previsto ogni mese.
class VocePiano {
  const VocePiano({
    required this.riga,
    required this.categoria,
    required this.importo,
    this.gruppo,
  });

  final int riga;
  final String categoria;

  /// Centesimi.
  final int importo;
  final String? gruppo;
}

/// Una riga che non si importa, con il motivo.
typedef RigaScartata = ({int riga, Messaggio motivo});

/// Il contenuto del foglio secondo la mappatura.
class LetturaFoglio {
  LetturaFoglio(this.tipo);

  final TipoFoglio tipo;
  final List<MovimentoFoglio> movimenti = [];
  final List<VocePiano> voci = [];
  final List<RigaScartata> scartate = [];
}

String? _testo(Foglio f, int riga, int? colonna) {
  if (colonna == null) return null;
  final t = f.cella(riga, colonna).testo.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.isEmpty ? null : t;
}

/// Vero per le righe dei totali, che non sono categorie.
bool _rigaTotale(String testo) =>
    RegExp(r'^(totale|totali|total|totals|somma)\b').hasMatch(_semplice(testo));

/// Legge le righe di [foglio] secondo [m]. Le righe completamente vuote si
/// saltano senza dirlo; le altre che non si possono importare finiscono in
/// [LetturaFoglio.scartate] con il motivo.
LetturaFoglio leggiFoglio(Foglio foglio, Mappatura m) {
  final lettura = LetturaFoglio(m.tipo);
  if (m.mancante != null) return lettura;
  final inizio = m.intestazione + 1;
  final col = m.colonne;
  switch (m.tipo) {
    case TipoFoglio.transazioni:
      final ordine = ordineDate([
        for (var r = inizio; r < foglio.righe.length; r++)
          foglio.cella(r, col[Campo.data]!),
      ]);
      for (var r = inizio; r < foglio.righe.length; r++) {
        if (col.values.every((c) => foglio.cella(r, c).isEmpty)) continue;
        try {
          final data = dataCella(foglio.cella(r, col[Campo.data]!), ordine);
          if (data == null) throw CellaNonValida((l) => l.impCellaMancaData);
          var importo = 0;
          if (col[Campo.importo] case final c?) {
            final v = importoCella(foglio.cella(r, c)) ?? 0;
            importo = m.usciteInPositivo ? -v : v;
          } else {
            final uscita = col[Campo.uscita] == null
                ? null
                : importoCella(foglio.cella(r, col[Campo.uscita]!));
            final entrata = col[Campo.entrata] == null
                ? null
                : importoCella(foglio.cella(r, col[Campo.entrata]!));
            importo = (entrata?.abs() ?? 0) - (uscita?.abs() ?? 0);
          }
          lettura.movimenti.add(
            MovimentoFoglio(
              riga: r + 1,
              data: data,
              importo: importo,
              beneficiario: _testo(foglio, r, col[Campo.beneficiario]),
              categoria: _testo(foglio, r, col[Campo.categoria]),
              nota: _testo(foglio, r, col[Campo.nota]),
              conto: _testo(foglio, r, col[Campo.conto]),
            ),
          );
        } on CellaNonValida catch (e) {
          lettura.scartate.add((riga: r + 1, motivo: e.testo));
        }
      }
    case TipoFoglio.budget:
      // Il gruppo vale dalla riga in cui compare fino al gruppo successivo;
      // le categorie prima del primo gruppo vanno nel primo. Nella colonna
      // dei gruppi gli importi (subtotali) non contano.
      String? gruppoDi(int r) {
        final c = col[Campo.gruppo];
        if (c == null) return null;
        final cella = foglio.cella(r, c);
        if (cella.isEmpty || cella.numero) return null;
        try {
          centesimiDaTesto(cella.testo);
          return null;
        } on ImportoNonValido {
          return _testo(foglio, r, c);
        }
      }

      String? gruppo;
      for (var r = inizio; r < foglio.righe.length && gruppo == null; r++) {
        gruppo = gruppoDi(r);
      }
      for (var r = inizio; r < foglio.righe.length; r++) {
        gruppo = gruppoDi(r) ?? gruppo;
        final nome = _testo(foglio, r, col[Campo.categoria]);
        final cellaImporto = foglio.cella(r, col[Campo.importo]!);
        if (nome == null) {
          if (!cellaImporto.isEmpty) {
            lettura.scartate.add((
              riga: r + 1,
              motivo: (l) => l.impCellaMancaCategoria,
            ));
          }
          continue;
        }
        if (_rigaTotale(nome)) continue;
        // Una riga con la categoria ma senza importo è una nota o un
        // titolo, non una categoria.
        if (cellaImporto.isEmpty) continue;
        try {
          lettura.voci.add(
            VocePiano(
              riga: r + 1,
              categoria: nome,
              importo: importoCella(cellaImporto)!.abs(),
              gruppo: gruppo,
            ),
          );
        } on CellaNonValida catch (e) {
          lettura.scartate.add((riga: r + 1, motivo: e.testo));
        }
      }
  }
  return lettura;
}

// ---------------------------------------------------------------------------
// Doppioni

/// Come una riga nuova corrisponde a una transazione già presente.
enum Corrispondenza {
  /// Nessuna: è nuova.
  nessuna,

  /// Stesso conto, stessa data e stesso importo.
  uguale,

  /// Stesso conto e stesso importo, data a pochi giorni di distanza (per
  /// esempio scritta a mano il giorno della spesa e contabilizzata dalla
  /// banca il giorno dopo).
  simile,
}

/// Per ogni elemento di [nuove] trova una transazione di [esistenti] che
/// probabilmente è la stessa. Ogni transazione esistente si abbina a una
/// sola riga nuova, così due spese uguali nello stesso giorno contano
/// entrambe. Prima si abbinano le corrispondenze esatte, poi quelle con la
/// data entro [giorni] giorni (solo per importi diversi da zero). Le chiavi
/// sono di solito l'id del conto.
List<({Corrispondenza tipo, int? indice})> trovaDoppioni({
  required List<({String chiave, DateTime data, int importo})> esistenti,
  required List<({String chiave, DateTime data, int importo})> nuove,
  int giorni = 3,
}) {
  final esito = List<({Corrispondenza tipo, int? indice})>.filled(
    nuove.length,
    (tipo: Corrispondenza.nessuna, indice: null),
  );
  final usate = <int>{};
  final perChiave = <String, List<int>>{};
  for (final (i, e) in esistenti.indexed) {
    perChiave.putIfAbsent('${e.chiave}|${e.importo}', () => []).add(i);
  }
  for (final (i, n) in nuove.indexed) {
    for (final j in perChiave['${n.chiave}|${n.importo}'] ?? const <int>[]) {
      if (!usate.contains(j) && esistenti[j].data == n.data) {
        usate.add(j);
        esito[i] = (tipo: Corrispondenza.uguale, indice: j);
        break;
      }
    }
  }
  for (final (i, n) in nuove.indexed) {
    if (esito[i].tipo != Corrispondenza.nessuna || n.importo == 0) continue;
    int? migliore;
    var distanza = giorni + 1;
    for (final j in perChiave['${n.chiave}|${n.importo}'] ?? const <int>[]) {
      if (usate.contains(j)) continue;
      final d = giorniTra(n.data, esistenti[j].data).abs();
      if (d <= giorni && d < distanza) (migliore, distanza) = (j, d);
    }
    if (migliore != null) {
      usate.add(migliore);
      esito[i] = (tipo: Corrispondenza.simile, indice: migliore);
    }
  }
  return esito;
}

// ---------------------------------------------------------------------------
// Nomi

/// Nome confrontabile: minuscolo e con gli spazi in ordine.
String chiaveNome(String nome) =>
    nome.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Divide "Gruppo: Categoria" (o "Gruppo > Categoria") nelle due parti; una
/// categoria senza gruppo resta com'è.
({String? gruppo, String nome}) dividiCategoria(String testo) {
  final m = RegExp(r'^(.+?)\s*(?::|>)\s*(.+)$').firstMatch(testo.trim());
  if (m == null) return (gruppo: null, nome: testo.trim());
  return (gruppo: m.group(1)!.trim(), nome: m.group(2)!.trim());
}

// ---------------------------------------------------------------------------
// Modello da compilare

/// Nome del file del modello proposto al salvataggio.
String nomeModello(AppLocalizations l) => l.impNomeFileModello;

/// Il modello `.xlsx` da compilare e poi importare: un foglio "Budget" con
/// gruppi, categorie e importo mensile, e un foglio "Transazioni". Le
/// intestazioni sono quelle che l'importazione riconosce da sola, nella
/// lingua di [l].
Uint8List modelloDaCompilare(AppLocalizations l) {
  final en = l.localeName.startsWith('en');
  String t(String it, String inglese) => en ? inglese : it;
  return scriviXlsx([
    (
      nome: t('Budget', 'Budget'),
      larghezze: const [20, 28, 18],
      righe: [
        [
          t('Gruppo', 'Group'),
          t('Categoria', 'Category'),
          t('Importo mensile', 'Monthly amount'),
        ],
        [
          t('Spese fisse', 'Fixed costs'),
          t('Affitto', 'Rent'),
          t('750,00', '750.00'),
        ],
        [
          t('Spese fisse', 'Fixed costs'),
          t('Bollette', 'Utilities'),
          t('140,00', '140.00'),
        ],
        [
          t('Spese fisse', 'Fixed costs'),
          t('Internet e telefono', 'Internet and phone'),
          t('45,00', '45.00'),
        ],
        [
          t('Vita quotidiana', 'Daily life'),
          t('Spesa alimentare', 'Groceries'),
          t('400,00', '400.00'),
        ],
        [
          t('Vita quotidiana', 'Daily life'),
          t('Trasporti', 'Transport'),
          t('90,00', '90.00'),
        ],
        [
          t('Obiettivi', 'Goals'),
          t('Fondo emergenze', 'Emergency fund'),
          t('200,00', '200.00'),
        ],
      ],
    ),
    (
      nome: t('Transazioni', 'Transactions'),
      larghezze: const [12, 18, 22, 22, 26, 12, 12],
      righe: [
        [
          t('Data', 'Date'),
          t('Conto', 'Account'),
          t('Beneficiario', 'Payee'),
          t('Categoria', 'Category'),
          t('Nota', 'Note'),
          t('Uscita', 'Expense'),
          t('Entrata', 'Income'),
        ],
        [
          t('01/11/2026', '2026-11-01'),
          t('Conto corrente', 'Checking account'),
          t('Datore di lavoro', 'Employer'),
          '',
          t('Stipendio', 'Salary'),
          '',
          t('2.255,00', '2255.00'),
        ],
        [
          t('02/11/2026', '2026-11-02'),
          t('Conto corrente', 'Checking account'),
          t('Proprietario', 'Landlord'),
          t('Affitto', 'Rent'),
          '',
          t('750,00', '750.00'),
          '',
        ],
        [
          t('05/11/2026', '2026-11-05'),
          t('Carta di credito', 'Credit card'),
          t('Supermercato', 'Supermarket'),
          t('Spesa alimentare', 'Groceries'),
          '',
          t('62,40', '62.40'),
          '',
        ],
        [
          t('07/11/2026', '2026-11-07'),
          t('Contanti', 'Cash'),
          t('Bar', 'Cafe'),
          t('Ristoranti e bar', 'Restaurants and cafes'),
          t('Colazione', 'Breakfast'),
          t('4,50', '4.50'),
          '',
        ],
      ],
    ),
    (
      nome: t('Istruzioni', 'Instructions'),
      larghezze: const [100],
      righe: [
        [t('Come compilare', 'How to fill it in')],
        [
          t(
            'Foglio Budget: una riga per categoria. Il gruppo è facoltativo; l\'importo mensile diventa l\'assegnato del mese che scegli in DuckySaving.',
            'Budget sheet: one row per category. The group is optional; the monthly amount becomes the amount assigned in the month you choose in DuckySaving.',
          ),
        ],
        [
          t(
            'Foglio Transazioni: data come 03/11/2026; uscita ed entrata in due colonne, senza segno. Senza categoria un\'entrata va in "Da assegnare".',
            'Transactions sheet: date like 2026-11-03; expense and income in two columns, without a sign. An income without a category goes to "To be assigned".',
          ),
        ],
        [
          t(
            'Conto e categoria si abbinano per nome a quelli di DuckySaving; quelli che mancano si creano durante l\'importazione.',
            'Account and category are matched by name with those in DuckySaving; missing ones are created during the import.',
          ),
        ],
        [
          t(
            'Puoi cancellare le righe di esempio e questo foglio. In DuckySaving: Importa > Da foglio di calcolo, poi scegli il foglio.',
            'You can delete the sample rows and this sheet. In DuckySaving: Import > From a spreadsheet, then choose the file.',
          ),
        ],
      ],
    ),
  ]);
}
