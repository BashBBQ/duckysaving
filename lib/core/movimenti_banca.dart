// SPDX-License-Identifier: GPL-3.0-or-later
/// Movimenti scaricati dalla banca (Enable Banking): conversione in
/// centesimi, id per riconoscere i doppioni, regole beneficiario → categoria.
///
/// Logica pura, senza rete né database (BANCHE.md, punti 3, 5 e 6).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../importa/foglio.dart' show Corrispondenza;
import '../l10n/app_localizations.dart';
import 'importo.dart';

/// Un movimento della banca, già in centesimi.
class MovimentoBanca {
  const MovimentoBanca({
    required this.idEsterno,
    required this.data,
    required this.importo,
    required this.beneficiario,
    required this.causale,
    required this.contabilizzato,
    this.idTransazione,
  });

  /// Id stabile del movimento: `entry_reference` o, se manca, un hash.
  final String idEsterno;

  /// `transaction_id` della banca: può cambiare tra uno scarico e l'altro.
  /// Serve solo a riconoscere i movimenti salvati con questo id dalle
  /// versioni fino alla 0.1.30.
  final String? idTransazione;

  /// Giorno di contabilizzazione (senza ora).
  final DateTime data;

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  final int importo;

  /// Controparte o, se manca, la prima riga della causale.
  final String? beneficiario;

  /// Righe della causale unite da " · ".
  final String? causale;

  /// Vero per i movimenti contabilizzati (`BOOK`).
  final bool contabilizzato;
}

/// Centesimi da un importo della banca: `amount` è un testo decimale con il
/// punto ("12.34"); il segno lo dà `credit_debit_indicator` (`DBIT` uscita,
/// `CRDT` entrata). Senza indicatore vale il segno del testo. `null` se il
/// testo non è un numero.
int? centesimiBanca(String importo, String? indicatore) {
  final valore = centesimiDaNumero(importo);
  if (valore == null) return null;
  return switch (indicatore?.toUpperCase()) {
    'DBIT' => -valore.abs(),
    'CRDT' => valore.abs(),
    _ => valore,
  };
}

DateTime? _giorno(Object? testo) {
  if (testo is! String || testo.length < 10) return null;
  final d = DateTime.tryParse(testo.substring(0, 10));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

String? _testo(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

String? _nome(Object? parte) => parte is Map ? _testo(parte['name']) : null;

/// Importo con segno di una riga della risposta, `null` se illeggibile.
int? _importoRiga(Map<Object?, Object?> riga) {
  final valore = riga['transaction_amount'];
  return valore is Map && !_estera(riga)
      ? centesimiBanca(
          '${valore['amount'] ?? ''}',
          riga['credit_debit_indicator'] as String?,
        )
      : null;
}

bool _estera(Map<Object?, Object?> riga) {
  final valore = riga['transaction_amount'];
  final valuta = valore is Map ? valore['currency'] : null;
  return valuta != null && valuta != 'EUR';
}

/// Quante righe sono in una valuta diversa dall'euro: non si importano,
/// perché i conti dell'app sono in euro.
int nonInEuro(List<Object?> righe) =>
    righe.whereType<Map<Object?, Object?>>().where(_estera).length;

List<String> _righeCausale(Map<Object?, Object?> riga) =>
    switch (riga['remittance_information']) {
      final List<Object?> l => [for (final r in l) ?_testo(r)],
      final String s => [?_testo(s)],
      _ => const <String>[],
    };

/// La controparte o, se la banca non la dà, la prima riga della causale.
String? _beneficiarioRiga(Map<Object?, Object?> riga, int importo) {
  final controparte = importo < 0
      ? _nome(riga['creditor']) ?? _nome(riga['debtor'])
      : _nome(riga['debtor']) ?? _nome(riga['creditor']);
  final grezzo = controparte ?? _righeCausale(riga).firstOrNull;
  return grezzo == null ? null : pulisciBeneficiario(grezzo);
}

/// Movimento che la banca segna ancora in sospeso: si mostra, non si importa,
/// perché importo e identificativo possono cambiare alla contabilizzazione.
class MovimentoSospeso {
  const MovimentoSospeso({required this.importo, required this.nome});

  /// Centesimi: negativi per le uscite.
  final int importo;

  /// Vuoto se la banca non dà né nome né causale.
  final String nome;
}

/// I movimenti in sospeso (`PDNG`, `HOLD`) di una risposta dei movimenti.
/// HYPE li manda senza data, quindi la data non serve.
List<MovimentoSospeso> inSospesoDaJson(List<Object?> righe) => [
  for (final riga in righe.whereType<Map<Object?, Object?>>())
    if (riga['status'] == 'PDNG' || riga['status'] == 'HOLD')
      if (_importoRiga(riga) case final importo?)
        MovimentoSospeso(
          importo: importo,
          nome: _beneficiarioRiga(riga, importo) ?? '',
        ),
];

/// Le righe da mostrare sotto il conto collegato.
List<String> testoInSospeso(
  AppLocalizations l,
  List<MovimentoSospeso> sospesi,
) => [
  for (final m in sospesi)
    l.bnInSospesoRiga(
      l.bnInSospesoBanca,
      formattaImporto(m.importo, conValuta: true),
      m.nome.isEmpty ? l.bnVoceSenzaNome : m.nome,
    ),
];

/// Legge i movimenti di una risposta di `/accounts/{uid}/transactions`.
/// Restano fuori le righe senza data o importo leggibili. Se la banca non dà
/// `entry_reference`, l'id è un hash di data, importo e causale, con un
/// contatore per i movimenti identici.
List<MovimentoBanca> movimentiDaJson(List<Object?> righe) {
  final elenco = <MovimentoBanca>[];
  final ripetuti = <String, int>{};
  for (final riga in righe) {
    if (riga is! Map) continue;
    final data =
        _giorno(riga['booking_date']) ??
        _giorno(riga['value_date']) ??
        _giorno(riga['transaction_date']);
    final importo = _importoRiga(riga);
    if (data == null || importo == null) continue;
    final righeCausale = _righeCausale(riga);
    final causale = righeCausale.isEmpty ? null : righeCausale.join(' · ');
    final beneficiario = _beneficiarioRiga(riga, importo);
    final contabilizzata = (riga['status'] as String? ?? 'BOOK') == 'BOOK';
    var id = _testo(riga['entry_reference']);
    if (id == null) {
      final base =
          '${data.toIso8601String().substring(0, 10)}|$importo|${causale ?? ''}';
      // Solo le righe contabilizzate fanno avanzare il contatore: una riga
      // in sospeso sparisce o si contabilizza allo scarico dopo, e non deve
      // spostare l'id di quella identica.
      final n = (ripetuti[base] ?? 0) + 1;
      if (contabilizzata) ripetuti[base] = n;
      id =
          'h:${sha256.convert(utf8.encode('$base|$n')).toString().substring(0, 32)}';
    }
    elenco.add(
      MovimentoBanca(
        idEsterno: id,
        data: data,
        importo: importo,
        beneficiario: beneficiario,
        causale: causale,
        contabilizzato: contabilizzata,
        idTransazione: _testo(riga['transaction_id']),
      ),
    );
  }
  return elenco;
}

// ---------------------------------------------------------------------------
// Beneficiario

String _ripulito(String s) => s
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceFirst(RegExp(r'^www\.', caseSensitive: false), '')
    .replaceAll(RegExp(r'[\s.*\-/,;:]+$'), '')
    .trim();

/// In maiuscolo tutto il nome: solo l'iniziale di ogni parola.
String _iniziali(String s) {
  if (s != s.toUpperCase() || !RegExp('[A-Z]').hasMatch(s)) return s;
  return s.toLowerCase().replaceAllMapped(
    RegExp(r"(^|[\s'(])([a-zà-ù])"),
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );
}

/// Nome breve del beneficiario dalle descrizioni lunghe della banca (ING,
/// Webank e simili):
/// - carta: il nome dopo «presso», «C/O» o «Esercente», senza
///   «- Transazione …», «Carta …», «ore …» e codici finali;
/// - addebito SDD: il creditore dopo «Creditor id.» e il suo codice, fino a
///   «Id Mandato», oppure dopo «Creditore»;
/// - bonifico: il nome dopo «a favore di», «Ordinante», «Beneficiario»,
///   «Benef.» o «Ord.»;
/// - giroconto: «Giroconto automatico» senza il numero.
/// Se nessuna regola vale, il testo resta com'è. Il testo intero resta nella
/// nota della transazione.
String pulisciBeneficiario(String testo) {
  final t = testo.replaceAll(RegExp(r'\s+'), ' ').trim();
  String? nome;
  final presso = RegExp(
    r'(?:\bpresso|(?:^|\s)c/o|\besercente\s*:?)\s+(.+)$',
    caseSensitive: false,
  ).firstMatch(t);
  final creditore = RegExp(
    r'\bCreditor id\.?\s*\S+\s+(.+?)(?:\s+Id Mandato\b|\s+Debitore\b|$)',
    caseSensitive: false,
  ).firstMatch(t);
  final favore = RegExp(
    r'(?:\b(?:a favore di|ordinante|beneficiario|creditore)\b|\b(?:benef|ord)\.)\s*:?\s*(.+?)(?:\s+(?:Causale|Caus|Note|IBAN|Rif|CRO|TRN|Id Mandato|Data|Div)\b|$)',
    caseSensitive: false,
  ).firstMatch(t);
  if (presso != null) {
    nome = presso[1]!.replaceFirst(
      RegExp(
        r'\s+(?:-\s+Transazione\b|(?:Carta|Card)\s+(?:n\.?\s*)?[\dX*x]|ore\s+\d|del\s+\d).*$',
        caseSensitive: false,
      ),
      '',
    );
    // Codici finali con cifre, come "690UO60P5".
    nome = nome.replaceFirst(RegExp(r'(\s+\S*\d\S*)+$'), '');
  } else if (creditore != null) {
    nome = creditore[1];
  } else if (favore != null) {
    nome = favore[1];
  } else if (RegExp(
    r'^Giroconto automatico\b',
    caseSensitive: false,
  ).hasMatch(t)) {
    return 'Giroconto automatico';
  }
  if (nome == null) return t;
  final pulito = _ripulito(nome);
  return pulito.isEmpty ? t : _iniziali(pulito);
}

// ---------------------------------------------------------------------------
// Doppioni

/// Transazione già presente sul conto, per il confronto con la banca.
typedef TransazionePresente = ({
  String id,
  DateTime data,
  int importo,
  String? idEsterno,
});

/// Cosa fare di un movimento scaricato.
sealed class Esito {
  const Esito(this.movimento);
  final MovimentoBanca movimento;
}

/// Già scaricato prima (stesso id della banca): si salta.
class GiaScaricato extends Esito {
  const GiaScaricato(super.movimento);
}

/// Corrisponde a una transazione inserita a mano o da foglio: le si dà
/// l'id della banca, senza duplicarla. La transazione tiene categoria e note
/// dell'utente e risulta confermata dalla banca.
class Abbinato extends Esito {
  const Abbinato(super.movimento, this.transazioneId, this.tipo);
  final String transazioneId;
  final Corrispondenza tipo;
}

/// Più transazioni presenti potrebbero essere questo movimento (o una stessa
/// transazione potrebbe esserlo di più movimenti): decide l'utente, nella
/// lista "Da abbinare".
class Dubbio extends Esito {
  const Dubbio(super.movimento, this.candidati);

  /// Id delle transazioni presenti che potrebbero corrispondere, dalla più
  /// vicina per data.
  final List<String> candidati;
}

/// Nuovo: si aggiunge.
class Nuovo extends Esito {
  const Nuovo(super.movimento);
}

/// Giorni di distanza entro cui un movimento della banca e una transazione
/// inserita a mano con lo stesso importo si considerano lo stesso movimento.
const giorniAbbinamento = 5;

/// Decide per ogni movimento contabilizzato se è nuovo, già scaricato,
/// abbinabile a una transazione presente o dubbio. Si abbina solo a
/// transazioni non ancora legate alla banca, con lo stesso importo in
/// centesimi:
///
/// 1. stessa data: abbinata (due movimenti uguali nello stesso giorno e una
///    sola transazione: uno abbinato, l'altro nuovo);
/// 2. data entro [giorni] giorni: abbinata se è l'unica candidata e non è
///    candidata di nessun altro movimento; con più candidate è un [Dubbio].
///
/// [noti] sono id della banca già visti altrove (per esempio movimenti in
/// attesa nella lista "Da abbinare"). I movimenti non contabilizzati restano
/// fuori.
List<Esito> confrontaMovimenti({
  required List<MovimentoBanca> movimenti,
  required List<TransazionePresente> presenti,
  Set<String> noti = const {},
  int giorni = giorniAbbinamento,
}) {
  final giaVisti = {...noti, for (final p in presenti) ?p.idEsterno};
  final esiti = <Esito>[];
  final daConfrontare = <MovimentoBanca>[];
  final visti = <String>{};
  for (final m in movimenti) {
    if (!m.contabilizzato) continue;
    if (giaVisti.contains(m.idEsterno) ||
        giaVisti.contains(m.idTransazione) ||
        !visti.add(m.idEsterno)) {
      esiti.add(GiaScaricato(m));
    } else {
      daConfrontare.add(m);
    }
  }
  // Solo le transazioni non ancora legate a un movimento della banca.
  final libere = [
    for (final p in presenti)
      if (p.idEsterno == null) p,
  ];
  final usate = <String>{};
  final decisi = <int, Esito>{};
  // 1. Stessa data e stesso importo.
  for (final (i, m) in daConfrontare.indexed) {
    if (m.importo == 0) continue;
    for (final p in libere) {
      if (!usate.contains(p.id) &&
          p.importo == m.importo &&
          giorniDiDistanza(p.data, m.data) == 0) {
        usate.add(p.id);
        decisi[i] = Abbinato(m, p.id, Corrispondenza.uguale);
        break;
      }
    }
  }
  // 2. Date vicine: candidate di ogni movimento rimasto.
  final candidate = <int, List<TransazionePresente>>{};
  final quanti = <String, int>{};
  for (final (i, m) in daConfrontare.indexed) {
    if (decisi.containsKey(i) || m.importo == 0) continue;
    final c =
        [
          for (final p in libere)
            if (!usate.contains(p.id) &&
                p.importo == m.importo &&
                giorniDiDistanza(p.data, m.data) <= giorni)
              p,
        ]..sort(
          (a, b) => giorniDiDistanza(
            a.data,
            m.data,
          ).compareTo(giorniDiDistanza(b.data, m.data)),
        );
    candidate[i] = c;
    for (final p in c) {
      quanti[p.id] = (quanti[p.id] ?? 0) + 1;
    }
  }
  for (final (i, m) in daConfrontare.indexed) {
    final c = candidate[i] ?? const <TransazionePresente>[];
    esiti.add(
      decisi[i] ??
          switch (c) {
            [] => Nuovo(m),
            [final p] when quanti[p.id] == 1 => Abbinato(
              m,
              p.id,
              Corrispondenza.simile,
            ),
            _ => Dubbio(m, [for (final p in c) p.id]),
          },
    );
  }
  return esiti;
}

/// La transazione già scaricata dalla banca che corrisponde a una voce di
/// ricorrenza (stessa regola di [confrontaMovimenti]: stesso importo in
/// centesimi, data entro [giorni] giorni, la più vicina per data), o `null`.
/// [scaricate] sono le transazioni con id della banca non ancora legate a una
/// ricorrenza.
String? scaricataPerRicorrenza({
  required DateTime data,
  required int importo,
  required List<TransazionePresente> scaricate,
  int giorni = giorniAbbinamento,
}) {
  if (importo == 0) return null;
  TransazionePresente? migliore;
  for (final p in scaricate) {
    if (p.idEsterno == null ||
        p.importo != importo ||
        giorniDiDistanza(p.data, data) > giorni) {
      continue;
    }
    if (migliore == null ||
        giorniDiDistanza(p.data, data) <
            giorniDiDistanza(migliore.data, data)) {
      migliore = p;
    }
  }
  return migliore?.id;
}

/// Giorni (sempre positivi) tra due date, senza l'ora.
int giorniDiDistanza(DateTime a, DateTime b) => giorniTra(a, b).abs();

/// Come [scaricataPerRicorrenza] per una ricorrente con importo preso dalla
/// banca: conta solo il segno ([entrata] vero per un importo positivo), non
/// la cifra. Vince la più vicina per data entro [giorni] giorni.
String? scaricataPerRicorrenzaVariabile({
  required DateTime data,
  required bool entrata,
  required List<TransazionePresente> scaricate,
  int giorni = giorniAbbinamento,
}) {
  TransazionePresente? migliore;
  for (final p in scaricate) {
    if (p.idEsterno == null ||
        p.importo == 0 ||
        (p.importo > 0) != entrata ||
        giorniDiDistanza(p.data, data) > giorni) {
      continue;
    }
    if (migliore == null ||
        giorniDiDistanza(p.data, data) <
            giorniDiDistanza(migliore.data, data)) {
      migliore = p;
    }
  }
  return migliore?.id;
}

/// Giorni dalla data [movimento] della banca alla data [transazione] scritta
/// a mano: negativo se la transazione è prima del movimento.
int giorniTra(DateTime movimento, DateTime transazione) =>
    DateTime.utc(transazione.year, transazione.month, transazione.day)
        .difference(
          DateTime.utc(movimento.year, movimento.month, movimento.day),
        )
        .inDays;

/// Parole di almeno 3 lettere, senza cifre, per confrontare i testi.
Set<String> _parole(String s) => {
  for (final p in chiaveTesto(s).split(RegExp(r'[^a-zà-ù]+')))
    if (p.length >= 3) p,
};

/// Candidata da proporre per prima nella lista "Da abbinare": quella con una
/// parola in comune tra il testo della banca ([testo]: beneficiario e
/// causale) e il beneficiario o la nota scritti a mano; a parità, la più
/// vicina per data; a parità ancora, la prima. `null` se non ce ne sono.
int? candidataPiuProbabile({
  required DateTime data,
  required String testo,
  required List<({DateTime data, String testo})> candidate,
}) {
  if (candidate.isEmpty) return null;
  final banca = _parole(testo);
  int? migliore;
  (int, int)? punteggio;
  for (final (i, c) in candidate.indexed) {
    final comune = _parole(c.testo).intersection(banca).isNotEmpty ? 0 : 1;
    final p = (comune, giorniDiDistanza(data, c.data));
    if (punteggio == null ||
        p.$1 < punteggio.$1 ||
        (p.$1 == punteggio.$1 && p.$2 < punteggio.$2)) {
      migliore = i;
      punteggio = p;
    }
  }
  return migliore;
}

// ---------------------------------------------------------------------------
// Doppioni già importati

/// Transazione del registro per la ricerca dei doppioni già importati.
typedef TransazioneRegistro = ({
  String id,
  String contoId,
  DateTime data,
  int importo,
  String? idEsterno,
});

/// Coppia di doppioni: [banca] arriva dalla banca, [manuale] è stata
/// inserita a mano con lo stesso importo e una data vicina.
typedef CoppiaDoppione = ({String banca, String manuale, int giorni});

/// Doppioni già presenti, nati prima dell'abbinamento automatico: per ogni
/// transazione arrivata dalla banca, la transazione inserita a mano sullo
/// stesso conto, con lo stesso importo e una data entro [giorni] giorni,
/// ancora senza movimento della banca. Le coppie più vicine per data hanno
/// la precedenza; ogni transazione compare in una sola coppia. Trasferimenti
/// e saldi iniziali vanno esclusi prima.
List<CoppiaDoppione> trovaDoppioniImportati(
  List<TransazioneRegistro> transazioni, {
  int giorni = giorniAbbinamento,
}) {
  final possibili = <CoppiaDoppione>[];
  final manuali = <String, List<TransazioneRegistro>>{};
  for (final t in transazioni) {
    if (t.idEsterno == null && t.importo != 0) {
      manuali.putIfAbsent('${t.contoId}|${t.importo}', () => []).add(t);
    }
  }
  for (final b in transazioni) {
    if (b.idEsterno == null) continue;
    for (final m in manuali['${b.contoId}|${b.importo}'] ?? const []) {
      final d = giorniDiDistanza(b.data, m.data);
      if (d <= giorni) possibili.add((banca: b.id, manuale: m.id, giorni: d));
    }
  }
  possibili.sort((a, b) => a.giorni.compareTo(b.giorni));
  final usate = <String>{};
  final coppie = <CoppiaDoppione>[];
  for (final c in possibili) {
    if (usate.contains(c.banca) || usate.contains(c.manuale)) continue;
    usate.addAll([c.banca, c.manuale]);
    coppie.add(c);
  }
  return coppie;
}

// ---------------------------------------------------------------------------
// Trasferimenti tra conti propri

/// Giorni di distanza entro cui un'uscita da un conto collegato e
/// un'entrata uguale su un altro conto collegato sono lo stesso bonifico
/// (un bonifico tra banche diverse può arrivare un giorno lavorativo dopo).
const giorniTrasferimento = 3;

/// Uscita e entrata dello stesso bonifico tra conti propri.
typedef CoppiaTrasferimento = ({String uscita, String entrata});

/// Bonifici tra conti propri scaricati da banche diverse (per esempio da ING
/// a Webank): un'uscita su un conto e un'entrata dello stesso importo su un
/// altro conto, entro [giorni] giorni, con almeno una delle due appena
/// scaricata ([nuove]). Si uniscono solo le coppie senza alternative: se
/// l'uscita ha più entrate possibili, o l'entrata più uscite, restano come
/// sono. [transazioni] sono le transazioni arrivate dalla banca, non ancora
/// trasferimenti, sui conti collegati.
List<CoppiaTrasferimento> trovaTrasferimentiPropri(
  List<TransazioneRegistro> transazioni, {
  required Set<String> nuove,
  int giorni = giorniTrasferimento,
}) {
  final entrate = <int, List<TransazioneRegistro>>{};
  for (final t in transazioni) {
    if (t.importo > 0) entrate.putIfAbsent(t.importo, () => []).add(t);
  }
  final perUscita = <String, List<String>>{};
  final perEntrata = <String, List<String>>{};
  for (final u in transazioni) {
    if (u.importo >= 0) continue;
    for (final e in entrate[-u.importo] ?? const <TransazioneRegistro>[]) {
      if (e.contoId == u.contoId || giorniDiDistanza(e.data, u.data) > giorni) {
        continue;
      }
      if (!nuove.contains(u.id) && !nuove.contains(e.id)) continue;
      perUscita.putIfAbsent(u.id, () => []).add(e.id);
      perEntrata.putIfAbsent(e.id, () => []).add(u.id);
    }
  }
  return [
    for (final MapEntry(key: u, value: e) in perUscita.entries)
      if (e.length == 1 && perEntrata[e.single]!.length == 1)
        (uscita: u, entrata: e.single),
  ];
}

/// Suggerimenti di trasferimento per movimenti della banca rimasti entrate o
/// uscite normali: per ogni transazione di [nuove] cerca in [altre] una
/// transazione di segno opposto, stesso importo, conto diverso e data entro
/// [giorni] giorni. Si suggerisce solo se la scelta è chiara: una sola
/// candidata, o una strettamente più vicina per data delle altre, e che non
/// sia la scelta di un'altra transazione. Restituisce id della transazione
/// → id dell'altra metà.
Map<String, String> trovaSuggerimentiTrasferimento({
  required List<TransazioneRegistro> nuove,
  required List<TransazioneRegistro> altre,
  int giorni = giorniTrasferimento,
}) {
  final scelte = <String, String>{};
  for (final n in nuove) {
    if (n.importo == 0) continue;
    final c =
        [
          for (final a in altre)
            if (a.id != n.id &&
                a.importo == -n.importo &&
                a.contoId != n.contoId &&
                giorniDiDistanza(a.data, n.data) <= giorni)
              a,
        ]..sort(
          (x, y) => giorniDiDistanza(
            x.data,
            n.data,
          ).compareTo(giorniDiDistanza(y.data, n.data)),
        );
    if (c.isEmpty) continue;
    if (c.length > 1 &&
        giorniDiDistanza(c[0].data, n.data) ==
            giorniDiDistanza(c[1].data, n.data)) {
      continue;
    }
    scelte[n.id] = c.first.id;
  }
  // Un'altra metà scelta da più transazioni diverse è ambigua.
  final conteggio = <String, int>{};
  for (final a in scelte.values) {
    conteggio[a] = (conteggio[a] ?? 0) + 1;
  }
  return {
    for (final MapEntry(:key, :value) in scelte.entries)
      if (conteggio[value] == 1) key: value,
  };
}

// ---------------------------------------------------------------------------
// Categorie

/// Regola: se il beneficiario o la causale contengono [testo] (senza badare
/// a maiuscole e spazi), la categoria è [categoriaId].
typedef RegolaBeneficiario = ({String testo, String categoriaId});

String chiaveTesto(String s) =>
    s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Categoria per un movimento: prima la regola il cui testo compare nel
/// beneficiario o nella causale (vince il testo più lungo, il più preciso),
/// poi l'ultima categoria data allo stesso beneficiario ([ultime], per
/// chiave del beneficiario minuscola). `null` se nessuna delle due: il
/// movimento resta da categorizzare.
String? categoriaPer(
  MovimentoBanca m, {
  required List<RegolaBeneficiario> regole,
  required Map<String, String> ultime,
}) {
  final dove = chiaveTesto('${m.beneficiario ?? ''} ${m.causale ?? ''}');
  RegolaBeneficiario? scelta;
  for (final r in regole) {
    final t = chiaveTesto(r.testo);
    if (t.isEmpty || !dove.contains(t)) continue;
    if (scelta == null || t.length > chiaveTesto(scelta.testo).length) {
      scelta = r;
    }
  }
  if (scelta != null) return scelta.categoriaId;
  if (m.beneficiario case final b?) return ultime[chiaveTesto(b)];
  return null;
}

/// Nota di una transazione abbinata a un movimento della banca: la nota
/// scritta a mano resta e in coda si aggiunge la [dicitura] della banca
/// (causale, altrimenti beneficiario della banca), separata da " · ". Se la
/// dicitura è già nella nota o è uguale al [beneficiario] della transazione
/// non si aggiunge nulla.
String? notaConDicitura(
  String? nota,
  String? dicitura, {
  String? beneficiario,
}) {
  final d = dicitura?.trim() ?? '';
  final n = nota?.trim() ?? '';
  if (d.isEmpty) return nota;
  final chiaveD = d.toLowerCase();
  if (n.toLowerCase().contains(chiaveD) ||
      (beneficiario?.trim().toLowerCase() ?? '') == chiaveD) {
    return nota;
  }
  return n.isEmpty ? d : '$n · $d';
}
