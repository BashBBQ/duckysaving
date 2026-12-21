// SPDX-License-Identifier: GPL-3.0-or-later
/// Lettura dei file esportati da YNAB 4 ("YNAB classic", File > Export):
/// il registro delle transazioni (`Register.csv`) e il budget mese per mese
/// (`Budget.csv`).
///
/// Il risultato è un [PianoYnab4], cioè tutto quello che serve per ricreare
/// in DuckySaving conti, gruppi, categorie, transazioni e assegnazioni. Il
/// file non dice quali conti sono fuori budget, quindi lo si ricava: in YNAB 4
/// solo le righe dei conti nel budget hanno una categoria (anche il saldo
/// iniziale, che va in "Income"), per cui un conto senza nessuna riga con
/// categoria è fuori budget.
///
/// Tutto il codice di questo file è indipendente dal database e lavora in
/// centesimi interi.
library;

import 'dart:convert';

import '../core/budget.dart';
import '../core/importo.dart';
import '../core/mese.dart';
import '../core/ricorrenza.dart';
import '../l10n/contesto.dart';

/// Errore sollevato quando un file non sembra un'esportazione di YNAB 4.
class FileYnabNonValido implements Exception {
  FileYnabNonValido(this.testo);

  final Messaggio testo;

  /// Il messaggio in italiano, per i registri e i test.
  String get messaggio => testo(lProvvisoria);

  @override
  String toString() => messaggio;
}

// ---------------------------------------------------------------------------
// Risultato

class ContoYnab {
  ContoYnab({required this.nome, required this.fuoriBudget});

  final String nome;

  /// Vero per i conti "Off-Budget" di YNAB: i loro movimenti non toccano il
  /// budget.
  final bool fuoriBudget;

  /// Saldo alla fine del registro, in centesimi.
  int saldo = 0;

  /// Vero se il conto ha soltanto il saldo iniziale (o righe a zero) e il
  /// saldo è zero: di solito è un conto chiuso in YNAB.
  bool vuoto = true;
}

class CategoriaYnab {
  CategoriaYnab({
    required this.chiave,
    required this.nome,
    required this.nascosta,
  });

  /// Nome completo usato da YNAB, "Gruppo:Categoria": collega transazioni e
  /// assegnazioni alla categoria.
  final String chiave;
  final String nome;
  final bool nascosta;

  /// Come YNAB trattava lo sforamento, ricavato dai saldi del budget: con la
  /// freccia rossa lo sforamento restava nella categoria.
  GestioneSforamento sforamento = GestioneSforamento.daAssegnare;
}

class GruppoYnab {
  GruppoYnab(this.nome);

  final String nome;
  final List<CategoriaYnab> categorie = [];
}

/// Entrata o uscita su un conto. [categoria] è la chiave di una
/// [CategoriaYnab], oppure `null` per le entrate da assegnare.
class MovimentoYnab {
  const MovimentoYnab({
    required this.conto,
    required this.data,
    required this.importo,
    this.beneficiario,
    this.categoria,
    this.nota,
    this.riconciliato = false,
    this.saldoIniziale = false,
    this.meseSuccessivo = false,
  });

  final String conto;
  final DateTime data;

  /// Centesimi, negativi per le uscite.
  final int importo;
  final String? beneficiario;
  final String? categoria;
  final String? nota;
  final bool riconciliato;
  final bool saldoIniziale;

  /// Entrata "Income: Available next month": da assegnare nel mese dopo.
  final bool meseSuccessivo;
}

/// Trasferimento tra due conti, ricostruito dalle sue due metà.
class TrasferimentoYnab {
  const TrasferimentoYnab({
    required this.da,
    required this.a,
    required this.data,
    required this.importo,
    this.nota,
    this.categoriaDa,
    this.categoriaA,
    this.riconciliatoDa = false,
    this.riconciliatoA = false,
    this.meseSuccessivoDa = false,
    this.meseSuccessivoA = false,
  });

  final String da;
  final String a;
  final DateTime data;

  /// Centesimi, sempre positivi.
  final int importo;
  final String? nota;

  /// Categoria della metà in uscita: c'è solo quando il denaro esce dal
  /// budget verso un conto fuori budget (in YNAB è una spesa).
  final String? categoriaDa;

  /// Categoria della metà in entrata, per il caso opposto (un rimborso).
  final String? categoriaA;
  final bool riconciliatoDa;
  final bool riconciliatoA;

  /// Metà con la categoria "Income: Available next month" (tra un conto
  /// nel budget e uno fuori).
  final bool meseSuccessivoDa;
  final bool meseSuccessivoA;
}

class AssegnazioneYnab {
  const AssegnazioneYnab({
    required this.categoria,
    required this.mese,
    required this.importo,
  });

  final String categoria;
  final Mese mese;
  final int importo;
}

/// Transazione programmata di YNAB, da importare come ricorrente.
class RicorrenzaYnab {
  const RicorrenzaYnab({
    required this.tipo,
    required this.conto,
    required this.importo,
    required this.frequenza,
    required this.prossima,
    this.versoConto,
    this.beneficiario,
    this.categoria,
    this.nota,
    this.automatica = true,
    this.meseSuccessivo = false,
  });

  final TipoMovimento tipo;
  final String conto;

  /// Conto di arrivo, per i trasferimenti.
  final String? versoConto;

  /// Centesimi, positivi; zero per l'importo variabile.
  final int importo;
  final Frequenza frequenza;

  /// Prossima volta, come in YNAB.
  final DateTime prossima;
  final String? beneficiario;

  /// Chiave di una [CategoriaYnab]. In un trasferimento c'è solo verso un
  /// conto fuori budget.
  final String? categoria;
  final String? nota;

  /// Falso per quelle senza importo, che vanno confermate scrivendolo.
  final bool automatica;

  /// Entrata con la categoria "Income: Available next month".
  final bool meseSuccessivo;
}

class PianoYnab4 {
  PianoYnab4({
    required this.conti,
    required this.gruppi,
    required this.movimenti,
    required this.trasferimenti,
    required this.assegnazioni,
    required this.trasferimentiAZero,
    required this.trasferimentiSpaiati,
  });

  final List<ContoYnab> conti;
  final List<GruppoYnab> gruppi;
  final List<MovimentoYnab> movimenti;
  final List<TrasferimentoYnab> trasferimenti;
  final List<AssegnazioneYnab> assegnazioni;

  /// Righe di trasferimenti di importo zero (una per metà), che non si
  /// importano.
  final int trasferimentiAZero;

  /// Metà di trasferimento senza la metà corrispondente sull'altro conto:
  /// si importano come movimenti normali, senza categoria.
  final int trasferimentiSpaiati;

  /// Transazioni programmate di YNAB, lette da `Budget.yfull`.
  final List<RicorrenzaYnab> ricorrenze = [];

  /// Transazioni programmate che non si possono importare, con il motivo.
  final List<Messaggio> ricorrenzeScartate = [];

  Iterable<CategoriaYnab> get categorie => gruppi.expand((g) => g.categorie);

  /// Primo e ultimo mese con assegnazioni o transazioni.
  Mese? get primoMese => _estremo(true);
  Mese? get ultimoMese => _estremo(false);

  Mese? _estremo(bool primo) {
    Mese? risultato;
    void considera(Mese m) {
      if (risultato == null || (primo ? m < risultato! : m > risultato!)) {
        risultato = m;
      }
    }

    for (final a in assegnazioni) {
      considera(a.mese);
    }
    for (final m in movimenti) {
      considera(Mese.di(m.data));
    }
    for (final t in trasferimenti) {
      considera(Mese.di(t.data));
    }
    return risultato;
  }
}

// ---------------------------------------------------------------------------
// CSV

/// Legge un file CSV di YNAB: separatore tabulazione o virgola (si capisce
/// dalla prima riga), campi tra virgolette con `""` per le virgolette
/// interne, eventuale BOM iniziale. Restituisce una mappa per riga con i
/// nomi delle colonne.
List<Map<String, String>> leggiCsv(String testo) {
  if (testo.startsWith('﻿')) testo = testo.substring(1);
  final finePrimaRiga = testo.indexOf('\n');
  final primaRiga = finePrimaRiga < 0
      ? testo
      : testo.substring(0, finePrimaRiga);
  final separatore = primaRiga.contains('\t')
      ? '\t'
      : (primaRiga.contains(';') && !primaRiga.contains(',') ? ';' : ',');

  final righe = <List<String>>[];
  var riga = <String>[];
  final campo = StringBuffer();
  var traVirgolette = false;
  var rigaIniziata = false;

  void chiudiCampo() {
    riga.add(campo.toString());
    campo.clear();
  }

  void chiudiRiga() {
    chiudiCampo();
    if (riga.length > 1 || riga.first.isNotEmpty) righe.add(riga);
    riga = <String>[];
    rigaIniziata = false;
  }

  for (var i = 0; i < testo.length; i++) {
    final c = testo[i];
    if (traVirgolette) {
      if (c == '"') {
        if (i + 1 < testo.length && testo[i + 1] == '"') {
          campo.write('"');
          i++;
        } else {
          traVirgolette = false;
        }
      } else {
        campo.write(c);
      }
      continue;
    }
    if (c == '"') {
      traVirgolette = true;
      rigaIniziata = true;
    } else if (c == separatore) {
      chiudiCampo();
      rigaIniziata = true;
    } else if (c == '\n') {
      chiudiRiga();
    } else if (c == '\r') {
      // Le righe di Windows finiscono con \r\n: si ignora \r.
    } else {
      campo.write(c);
      rigaIniziata = true;
    }
  }
  if (rigaIniziata || campo.isNotEmpty) chiudiRiga();

  if (righe.isEmpty) return const [];
  final intestazione = [for (final h in righe.first) h.trim()];
  return [
    for (final r in righe.skip(1))
      {
        for (var i = 0; i < intestazione.length; i++)
          intestazione[i]: i < r.length ? r[i].trim() : '',
      },
  ];
}

/// Importo come lo scrive YNAB ("€2150,00", "-€10,47", "$1,234.56") in
/// centesimi; il simbolo della valuta, qualunque sia, si ignora.
int importoYnab(String testo) {
  final t = testo.trim();
  if (t.isEmpty) return 0;
  try {
    return centesimiDaTesto(t.replaceAll(RegExp(r'[^0-9.,()+\-−]'), ''));
  } on ImportoNonValido {
    throw FileYnabNonValido((l) => l.impYnabImporto(testo));
  }
}

/// Ordine di giorno e mese nelle date del registro.
enum _OrdineData { giornoMese, meseGiorno }

/// Capisce se le date sono "gg/mm/aaaa" o "mm/gg/aaaa" guardando quale delle
/// due parti supera 12; in caso di dubbio si sceglie il formato italiano.
_OrdineData _ordineDate(Iterable<String> date) {
  for (final d in date) {
    final parti = d.split(RegExp(r'[/.\-]'));
    if (parti.length != 3 || parti[0].length == 4) continue;
    final a = int.tryParse(parti[0]) ?? 0;
    final b = int.tryParse(parti[1]) ?? 0;
    if (a > 12) return _OrdineData.giornoMese;
    if (b > 12) return _OrdineData.meseGiorno;
  }
  return _OrdineData.giornoMese;
}

DateTime _data(String testo, _OrdineData ordine) {
  final parti = testo.trim().split(RegExp(r'[/.\-]'));
  final numeri = [for (final p in parti) int.tryParse(p)];
  if (numeri.length != 3 || numeri.contains(null)) {
    throw FileYnabNonValido((l) => l.impYnabData(testo));
  }
  int anno, mese, giorno;
  if (parti[0].length == 4) {
    (anno, mese, giorno) = (numeri[0]!, numeri[1]!, numeri[2]!);
  } else if (ordine == _OrdineData.giornoMese) {
    (giorno, mese, anno) = (numeri[0]!, numeri[1]!, numeri[2]!);
  } else {
    (mese, giorno, anno) = (numeri[0]!, numeri[1]!, numeri[2]!);
  }
  if (anno < 100) anno += 2000;
  if (mese < 1 || mese > 12 || giorno < 1 || giorno > 31) {
    throw FileYnabNonValido((l) => l.impYnabData(testo));
  }
  return DateTime(anno, mese, giorno);
}

const _nomiMesi = {
  'gennaio': 1, 'febbraio': 2, 'marzo': 3, 'aprile': 4, 'maggio': 5, //
  'giugno': 6, 'luglio': 7, 'agosto': 8, 'settembre': 9, 'ottobre': 10,
  'novembre': 11, 'dicembre': 12,
  'january': 1, 'february': 2, 'march': 3, 'april': 4, 'may': 5,
  'june': 6, 'july': 7, 'august': 8, 'september': 9, 'october': 10,
  'november': 11, 'december': 12,
};

/// Mese del file Budget: "dicembre 2025", "December 2025", "dic 2025",
/// "12/2025" o "2025-12".
Mese meseYnab(String testo) {
  final t = testo.trim().toLowerCase();
  final numerico = RegExp(r'^(\d{1,2})[/.\-](\d{4})$').firstMatch(t);
  if (numerico != null) {
    return Mese(int.parse(numerico.group(2)!), int.parse(numerico.group(1)!));
  }
  final iso = RegExp(r'^(\d{4})[/.\-](\d{1,2})').firstMatch(t);
  if (iso != null) {
    return Mese(int.parse(iso.group(1)!), int.parse(iso.group(2)!));
  }
  final parole = RegExp(r'^([^\d\s]+)\.?\s+(\d{4})$').firstMatch(t);
  if (parole != null) {
    final nome = parole.group(1)!.replaceAll('.', '');
    for (final MapEntry(key: k, value: v) in _nomiMesi.entries) {
      if (k == nome || (nome.length >= 3 && k.startsWith(nome))) {
        return Mese(int.parse(parole.group(2)!), v);
      }
    }
  }
  throw FileYnabNonValido((l) => l.impYnabMese(testo));
}

// ---------------------------------------------------------------------------
// Analisi

const _colonneRegistro = ['Account', 'Date', 'Payee', 'Category'];
const _colonneBudget = ['Month', 'Category', 'Budgeted'];

/// Nome del gruppo che YNAB usa per le categorie nascoste.
const _gruppoNascoste = 'Hidden Categories';

/// Gruppo in cui finiscono le categorie nascoste il cui gruppo non c'è più.
const gruppoCategorieNascoste = 'Categorie nascoste';

void _controllaColonne(
  List<Map<String, String>> righe,
  List<String> colonne, {
  required bool registro,
}) {
  if (righe.isEmpty) {
    throw FileYnabNonValido(
      (l) => registro ? l.impYnabRegistroVuoto : l.impYnabBudgetVuoto,
    );
  }
  final mancanti = colonne.where((c) => !righe.first.containsKey(c));
  if (mancanti.isNotEmpty) {
    final elenco = mancanti.join(', ');
    throw FileYnabNonValido(
      (l) => registro
          ? l.impYnabRegistroColonne(elenco)
          : l.impYnabBudgetColonne(elenco),
    );
  }
}

/// Vero se il registro di YNAB è quello delle transazioni e non quello del
/// budget (utile per avvisare chi scambia i due file).
bool sembraRegistroYnab(String testo) {
  final righe = leggiCsv(testo);
  return righe.isNotEmpty &&
      _colonneRegistro.every((c) => righe.first.containsKey(c));
}

bool sembraBudgetYnab(String testo) {
  final righe = leggiCsv(testo);
  return righe.isNotEmpty &&
      _colonneBudget.every((c) => righe.first.containsKey(c));
}

/// Prefisso con cui YNAB scrive i trasferimenti nel beneficiario.
final _trasferimento = RegExp(r'^Transfer\s*:\s*(.+)$');

/// Prefisso delle righe di una transazione divisa: "(Split 1/3) nota".
final _divisa = RegExp(r'^\(Split \d+/\d+\)\s*');

bool _entrata(String categoria) =>
    categoria.startsWith('Income:') || categoria == 'Income';

/// "Income: Available next month": l'entrata si assegna nel mese dopo.
bool _entrataMeseProssimo(String categoria) {
  if (!_entrata(categoria)) return false;
  final c = categoria.toLowerCase();
  return c.contains('next month') ||
      c.contains('mese prossimo') ||
      c.contains('mese successivo');
}

/// Id della categoria "Income: Available next month" in `Budget.yfull`.
const _idEntrataMeseProssimo = 'Category/__DeferredIncome__';

/// Analizza i due file di YNAB 4 ([registro] obbligatorio, [budget]
/// facoltativo) e prepara il piano d'importazione. Con [budgetCompleto], il
/// file `Budget.yfull` della cartella del budget, aggiunge le transazioni
/// programmate, che i due CSV non contengono.
PianoYnab4 analizzaYnab4({
  required String registro,
  String? budget,
  String? budgetCompleto,
}) {
  final righeRegistro = leggiCsv(registro);
  _controllaColonne(righeRegistro, _colonneRegistro, registro: true);
  final righeBudget = budget == null
      ? <Map<String, String>>[]
      : leggiCsv(budget);
  if (budget != null) {
    _controllaColonne(righeBudget, _colonneBudget, registro: false);
  }

  final ordine = _ordineDate(righeRegistro.map((r) => r['Date'] ?? ''));

  // Righe del registro già lette.
  final righe = [
    for (final r in righeRegistro)
      (
        conto: r['Account']!,
        data: _data(r['Date']!, ordine),
        beneficiario: r['Payee'] ?? '',
        categoria: r['Category'] ?? '',
        gruppo: r['Master Category'] ?? '',
        sotto: r['Sub Category'] ?? '',
        nota: (r['Memo'] ?? '').replaceFirst(_divisa, '').trim(),
        importo:
            importoYnab(r['Inflow'] ?? '') - importoYnab(r['Outflow'] ?? ''),
        riconciliato:
            (r['Cleared'] ?? '') == 'C' || (r['Cleared'] ?? '') == 'R',
      ),
  ];

  // Conti, nell'ordine in cui compaiono.
  final conti = <String, ContoYnab>{};
  final nelBudget = <String>{
    for (final r in righe)
      if (r.categoria.isNotEmpty) r.conto,
  };
  for (final r in righe) {
    final conto = conti.putIfAbsent(
      r.conto,
      () => ContoYnab(nome: r.conto, fuoriBudget: !nelBudget.contains(r.conto)),
    );
    conto.saldo += r.importo;
    if (r.beneficiario != 'Starting Balance' && r.importo != 0) {
      conto.vuoto = false;
    }
  }
  for (final c in conti.values) {
    if (c.saldo != 0) c.vuoto = false;
  }

  // Gruppi e categorie: prima nell'ordine del budget, poi quelle che
  // compaiono solo nel registro.
  final gruppi = <String, GruppoYnab>{};
  final categorie = <String, CategoriaYnab>{};
  void aggiungiCategoria(String chiave, String gruppo, String sotto) {
    if (chiave.isEmpty || _entrata(chiave) || categorie.containsKey(chiave)) {
      return;
    }
    if (gruppo == 'Uncategorized Transactions') return;
    final nascosta = gruppo == _gruppoNascoste;
    final dueParti = chiave.indexOf(':');
    var nomeGruppo = gruppo;
    var nome = sotto;
    if (nascosta || nome.isEmpty) {
      nomeGruppo = dueParti < 0 ? '' : chiave.substring(0, dueParti);
      nome = dueParti < 0 ? chiave : chiave.substring(dueParti + 1);
      // Le categorie nascoste restano nel loro gruppo se c'è ancora,
      // altrimenti vanno in un gruppo a parte.
      if (nascosta && !gruppi.containsKey(nomeGruppo)) {
        nomeGruppo = gruppoCategorieNascoste;
      }
    }
    if (nomeGruppo.isEmpty) nomeGruppo = 'Altre categorie';
    final categoria = CategoriaYnab(
      chiave: chiave,
      nome: nome.trim().isEmpty ? chiave : nome.trim(),
      nascosta: nascosta,
    );
    categorie[chiave] = categoria;
    gruppi
        .putIfAbsent(nomeGruppo, () => GruppoYnab(nomeGruppo))
        .categorie
        .add(categoria);
  }

  // Le categorie visibili prima di quelle nascoste, così le nascoste
  // trovano già il loro gruppo.
  for (final soloVisibili in [true, false]) {
    for (final r in righeBudget) {
      final nascosta = r['Master Category'] == _gruppoNascoste;
      if (nascosta == soloVisibili) continue;
      aggiungiCategoria(
        r['Category'] ?? '',
        r['Master Category'] ?? '',
        r['Sub Category'] ?? '',
      );
    }
    for (final r in righe) {
      final nascosta = r.gruppo == _gruppoNascoste;
      if (nascosta == soloVisibili) continue;
      aggiungiCategoria(r.categoria, r.gruppo, r.sotto);
    }
  }
  // Il gruppo delle categorie nascoste va in fondo.
  final nascoste = gruppi.remove(gruppoCategorieNascoste);
  if (nascoste != null) gruppi[gruppoCategorieNascoste] = nascoste;

  String? categoriaDi(String chiave) =>
      categorie.containsKey(chiave) ? chiave : null;

  // Movimenti e trasferimenti. Ogni trasferimento compare due volte, una
  // per conto: le due metà si accoppiano per data, conti e importo.
  final movimenti = <MovimentoYnab>[];
  final trasferimenti = <TrasferimentoYnab>[];
  var aZero = 0;
  var spaiati = 0;
  final metaInAttesa =
      <
        String,
        List<({String conto, String categoria, String nota, bool riconciliato})>
      >{};

  for (final r in righe) {
    final trasf = _trasferimento.firstMatch(r.beneficiario);
    final altroConto = trasf?.group(1)?.trim();
    if (altroConto != null && conti.containsKey(altroConto)) {
      if (r.importo == 0) {
        aZero++;
        continue;
      }
      // Si tiene in attesa la metà in uscita; quella in entrata la chiude.
      final chiaveUscita = r.importo < 0
          ? '${r.data}|${r.conto}|$altroConto|${-r.importo}'
          : '${r.data}|$altroConto|${r.conto}|${r.importo}';
      final attesa = metaInAttesa.putIfAbsent(chiaveUscita, () => []);
      final meta = (
        conto: r.conto,
        categoria: r.categoria,
        nota: r.nota,
        riconciliato: r.riconciliato,
      );
      final indice = attesa.indexWhere((m) => m.conto != r.conto);
      if (indice < 0) {
        attesa.add(meta);
        continue;
      }
      final altra = attesa.removeAt(indice);
      final (uscita, entrata) = r.importo < 0 ? (meta, altra) : (altra, meta);
      trasferimenti.add(
        TrasferimentoYnab(
          da: uscita.conto,
          a: entrata.conto,
          data: r.data,
          importo: r.importo.abs(),
          nota: _vuotoANull(
            uscita.nota.isNotEmpty ? uscita.nota : entrata.nota,
          ),
          categoriaDa: categoriaDi(uscita.categoria),
          categoriaA: categoriaDi(entrata.categoria),
          riconciliatoDa: uscita.riconciliato,
          riconciliatoA: entrata.riconciliato,
          meseSuccessivoDa: _entrataMeseProssimo(uscita.categoria),
          meseSuccessivoA: _entrataMeseProssimo(entrata.categoria),
        ),
      );
      continue;
    }

    final saldoIniziale = r.beneficiario == 'Starting Balance';
    if (saldoIniziale && r.importo == 0) continue;
    movimenti.add(
      MovimentoYnab(
        conto: r.conto,
        data: r.data,
        importo: r.importo,
        beneficiario: saldoIniziale
            ? 'Saldo iniziale'
            : _vuotoANull(r.beneficiario),
        categoria: categoriaDi(r.categoria),
        nota: _vuotoANull(r.nota),
        riconciliato: r.riconciliato,
        saldoIniziale: saldoIniziale,
        meseSuccessivo: !saldoIniziale && _entrataMeseProssimo(r.categoria),
      ),
    );
  }

  // Metà rimaste senza compagna: movimenti normali.
  for (final MapEntry(key: chiave, value: attesa) in metaInAttesa.entries) {
    for (final m in attesa) {
      final parti = chiave.split('|');
      final data = DateTime.parse(parti[0]);
      final importo = int.parse(parti[3]);
      final inUscita = parti[1] == m.conto;
      spaiati++;
      movimenti.add(
        MovimentoYnab(
          conto: m.conto,
          data: data,
          importo: inUscita ? -importo : importo,
          beneficiario: 'Trasferimento: ${inUscita ? parti[2] : parti[1]}',
          categoria: categoriaDi(m.categoria),
          nota: _vuotoANull(m.nota),
          riconciliato: m.riconciliato,
          meseSuccessivo: _entrataMeseProssimo(m.categoria),
        ),
      );
    }
  }

  // Assegnazioni e regola dello sforamento, dai saldi del budget.
  final assegnazioni = <AssegnazioneYnab>[];
  final perCategoria =
      <String, List<({Mese mese, int assegnato, int attivita, int saldo})>>{};
  for (final r in righeBudget) {
    final chiave = r['Category'] ?? '';
    if (!categorie.containsKey(chiave)) continue;
    final mese = meseYnab(r['Month']!);
    final assegnato = importoYnab(r['Budgeted'] ?? '');
    if (assegnato != 0) {
      assegnazioni.add(
        AssegnazioneYnab(categoria: chiave, mese: mese, importo: assegnato),
      );
    }
    if (r.containsKey('Outflows') && r.containsKey('Category Balance')) {
      perCategoria.putIfAbsent(chiave, () => []).add((
        mese: mese,
        assegnato: assegnato,
        // "Outflows" è la spesa netta del mese, positiva.
        attivita: -importoYnab(r['Outflows']!),
        saldo: importoYnab(r['Category Balance']!),
      ));
    }
  }
  for (final MapEntry(key: chiave, value: mesi) in perCategoria.entries) {
    mesi.sort((a, b) => a.mese.compareTo(b.mese));
    // Vale l'ultimo mese in cui la categoria è arrivata sforata: se il
    // saldo seguente porta con sé lo sforamento, la freccia era attiva.
    for (var i = 1; i < mesi.length; i++) {
      final prima = mesi[i - 1].saldo;
      if (prima >= 0) continue;
      final m = mesi[i];
      final conRiporto = prima + m.assegnato + m.attivita;
      final senzaRiporto = m.assegnato + m.attivita;
      if (m.saldo == conRiporto && m.saldo != senzaRiporto) {
        categorie[chiave]!.sforamento = GestioneSforamento.categoria;
      } else if (m.saldo == senzaRiporto && m.saldo != conRiporto) {
        categorie[chiave]!.sforamento = GestioneSforamento.daAssegnare;
      }
    }
  }

  final piano = PianoYnab4(
    conti: conti.values.toList(),
    gruppi: gruppi.values.toList(),
    movimenti: movimenti,
    trasferimenti: trasferimenti,
    assegnazioni: assegnazioni,
    trasferimentiAZero: aZero,
    trasferimentiSpaiati: spaiati,
  );
  if (budgetCompleto != null) _aggiungiPianificate(piano, budgetCompleto);
  return piano;
}

String? _vuotoANull(String testo) => testo.trim().isEmpty ? null : testo.trim();

// ---------------------------------------------------------------------------
// Transazioni programmate (Budget.yfull)

/// Vero se [testo] sembra il file `Budget.yfull` di YNAB 4.
bool sembraBudgetCompletoYnab(String testo) {
  final inizio = testo.trimLeft().replaceFirst('﻿', '');
  return inizio.startsWith('{') && testo.contains('"scheduledTransactions"');
}

/// Importi del file: JSON con numeri decimali ("amount": -49.9). Per non
/// passare mai dalla virgola mobile, prima di leggere il JSON i numeri degli
/// importi diventano testo.
final _importoJson = RegExp(
  r'("amount"\s*:\s*)(-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)',
);

/// Le frequenze di YNAB 4, tutte presenti anche in DuckySaving.
const _frequenze = {
  'Once': Frequenza.unaVolta,
  'Never': Frequenza.unaVolta,
  'Daily': Frequenza.giornaliera,
  'Weekly': Frequenza.settimanale,
  'EveryOtherWeek': Frequenza.ogniDueSettimane,
  'TwiceAMonth': Frequenza.dueVolteAlMese,
  'Every4Weeks': Frequenza.ogniQuattroSettimane,
  'Monthly': Frequenza.mensile,
  'EveryOtherMonth': Frequenza.ogniDueMesi,
  'Every3Months': Frequenza.trimestrale,
  'Every4Months': Frequenza.ogniQuattroMesi,
  'TwiceAYear': Frequenza.semestrale,
  'Yearly': Frequenza.annuale,
  'EveryOtherYear': Frequenza.ogniDueAnni,
};

void _aggiungiPianificate(PianoYnab4 piano, String testo) {
  if (testo.startsWith('﻿')) testo = testo.substring(1);
  final Map<String, dynamic> dati;
  try {
    dati = jsonDecode(
      testo.replaceAllMapped(_importoJson, (m) => '${m[1]}"${m[2]}"'),
    ) as Map<String, dynamic>;
  } on FormatException {
    throw FileYnabNonValido((l) => l.impYnabYfull);
  }

  List<Map<String, dynamic>> elenco(Object? valore) => [
    if (valore is List)
      for (final v in valore)
        if (v is Map<String, dynamic> && v['isTombstone'] != true) v,
  ];

  final nomiConti = {
    for (final a in elenco(dati['accounts']))
      a['entityId'] as String: a['accountName'] as String? ?? '',
  };
  final nomiBeneficiari = {
    for (final p in elenco(dati['payees']))
      p['entityId'] as String: p['name'] as String? ?? '',
  };
  // Chiave "Gruppo:Categoria" come nei CSV; le nascoste hanno il nome
  // "Gruppo ` Categoria ` codice".
  final chiaviCategorie = <String, String>{};
  for (final g in elenco(dati['masterCategories'])) {
    for (final c in elenco(g['subCategories'])) {
      final nome = c['name'] as String? ?? '';
      final parti = nome.split(' ` ');
      chiaviCategorie[c['entityId'] as String] =
          g['entityId'] == 'MasterCategory/__Hidden__' && parti.length >= 2
          ? '${parti[0]}:${parti[1]}'
          : '${g['name']}:$nome';
    }
  }
  final contiImportati = {for (final c in piano.conti) c.nome};
  final chiaviImportate = {for (final c in piano.categorie) c.chiave};

  for (final s in elenco(dati['scheduledTransactions'])) {
    final conto = nomiConti[s['accountId']];
    final verso = s['targetAccountId'] == null
        ? null
        : nomiConti[s['targetAccountId']];
    final beneficiario = nomiBeneficiari[s['payeeId']];
    final nota = _vuotoANull(s['memo'] as String? ?? '');
    final principale = nota ?? beneficiario;
    void scarta(Messaggio motivo) => piano.ricorrenzeScartate.add(
      (l) => l.impScartataRicorrente(
        [?principale, if (conto != null) l.impSuConto(conto)].join(' '),
        motivo(l),
      ),
    );

    if (conto == null || !contiImportati.contains(conto)) {
      scarta((l) => l.impMotivoContoNonImportato);
      continue;
    }
    if (s['targetAccountId'] != null &&
        (verso == null || !contiImportati.contains(verso))) {
      scarta((l) => l.impMotivoContoArrivoNonImportato);
      continue;
    }
    final codice = s['frequency'] as String? ?? '';
    final prossima = DateTime.tryParse(s['date'] as String? ?? '');
    if (prossima == null) {
      scarta((l) => l.impMotivoMancaData);
      continue;
    }
    final frequenza = _frequenze[codice];
    if (frequenza == null) {
      scarta((l) => l.impMotivoFrequenza(codice));
      continue;
    }

    // Una divisa diventa una ricorrente per parte.
    final parti = elenco(s['subTransactions']);
    for (final p in parti.isEmpty ? [s] : parti) {
      final idCategoria = p['categoryId'] as String?;
      final chiave = chiaviCategorie[idCategoria];
      final categoria = chiave != null && chiaviImportate.contains(chiave)
          ? chiave
          : null;
      final importoYnab = centesimiDaNumero('${p['amount'] ?? '0'}');
      if (importoYnab == null) {
        scarta((l) => l.impMotivoImportoIllegibile);
        continue;
      }
      final trasferimento = verso != null;
      final inEntrata = trasferimento && importoYnab > 0;
      final da = inEntrata ? verso : conto;
      final a = inEntrata ? conto : verso;
      final tipo = trasferimento
          ? TipoMovimento.trasferimento
          : (importoYnab < 0 ? TipoMovimento.uscita : TipoMovimento.entrata);

      // Zero: in YNAB l'importo si scrive a ogni volta (stipendio,
      // bollette). Diventa una ricorrente con importo variabile.
      final importo = importoYnab.abs();
      piano.ricorrenze.add(
        RicorrenzaYnab(
          tipo: tipo,
          conto: da,
          versoConto: a,
          importo: importo,
          frequenza: frequenza,
          prossima: prossima,
          beneficiario: trasferimento ? null : beneficiario,
          categoria: categoria,
          nota: nota,
          automatica: importo != 0,
          meseSuccessivo:
              tipo != TipoMovimento.uscita &&
              idCategoria == _idEntrataMeseProssimo,
        ),
      );
    }
  }
}
