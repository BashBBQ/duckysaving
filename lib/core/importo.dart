// SPDX-License-Identifier: GPL-3.0-or-later
/// Importi di denaro espressi in centesimi interi.
///
/// L'app non usa mai la virgola mobile per il denaro: ogni importo è un `int`
/// che conta i centesimi (2.806,37 € diventa 280637). Le uscite sono negative,
/// le entrate positive.
library;

import 'lingua.dart';

/// Segno meno tipografico usato nei mockup (U+2212).
const String segnoMeno = '−';

/// Formatta [centesimi] nella lingua corrente. In italiano punto per le
/// migliaia, virgola per i decimali e «€» dopo la cifra; in inglese virgola
/// per le migliaia, punto per i decimali e «€» prima. Il segno meno è
/// tipografico per i negativi. Esempio: -31240 diventa "−312,40" (in inglese
/// "−312.40").
String formattaImporto(int centesimi, {bool conValuta = false}) {
  final negativo = centesimi < 0;
  // Si lavora sul valore assoluto come stringa per non andare in overflow con
  // il minimo intero.
  final cifre = centesimi.toString().replaceFirst('-', '').padLeft(3, '0');
  final interi = cifre.substring(0, cifre.length - 2);
  final decimali = cifre.substring(cifre.length - 2);

  final inglese = Lingua.inglese;
  final buffer = StringBuffer();
  for (var i = 0; i < interi.length; i++) {
    if (i > 0 && (interi.length - i) % 3 == 0) {
      buffer.write(inglese ? ',' : '.');
    }
    buffer.write(interi[i]);
  }

  final segno = negativo ? segnoMeno : '';
  final numero = '$buffer${inglese ? '.' : ','}$decimali';
  if (!conValuta) return '$segno$numero';
  return inglese ? '$segno€$numero' : '$segno$numero €';
}

/// Come [formattaImporto], ma senza i decimali quando sono zero: "6.200",
/// "1.350,50". Serve nei testi brevi, come gli obiettivi.
String formattaImportoBreve(int centesimi, {bool conValuta = false}) {
  // Con la valuta solo in inglese, dove il simbolo sta davanti.
  final testo = formattaImporto(centesimi, conValuta: conValuta);
  final zeri = Lingua.inglese ? '.00' : ',00';
  return testo.endsWith(zeri) ? testo.substring(0, testo.length - 3) : testo;
}

/// Euro interi arrotondati (a metà lontano da zero), per gli spazi stretti:
/// "35", "1.200", "−13".
String formattaEuroInteri(int centesimi) {
  final euro = (centesimi.abs() + 50) ~/ 100 * 100;
  return formattaImportoBreve(centesimi < 0 ? -euro : euro);
}

/// Errore sollevato quando un testo non è un importo valido.
class ImportoNonValido implements Exception {
  ImportoNonValido(this.testo);

  final String testo;

  @override
  String toString() => 'Importo non valido: "$testo"';
}

/// Legge un importo scritto all'italiana o all'inglese e restituisce i
/// centesimi.
///
/// Accetta "2.806,37", "2806,37", "2,806.37", "−312,40", "-312.40 €",
/// "€12.50", "85", "0,5". Se compaiono sia punti sia virgole, l'ultimo
/// separatore è quello dei decimali. Se compare un solo separatore seguito da
/// una o due cifre viene preso come separatore decimale, sia esso punto o
/// virgola; altrimenti i punti sono separatori delle migliaia (e, scrivendo in
/// inglese, anche una sola virgola seguita da tre cifre). I punti delle
/// migliaia devono dividere gruppi di tre cifre, senza zeri iniziali: "0.125",
/// "1.2345" e "1.2,50" sono errori, non altri importi. Non passa mai per un
/// `double`.
int analizzaImporto(String testo) {
  var t = testo
      .replaceAll('€', '')
      .replaceAll(RegExp(r'\s'), '')
      .replaceAll(segnoMeno, '-');
  if (t.isEmpty) throw ImportoNonValido(testo);

  var negativo = false;
  if (t.startsWith('-')) {
    negativo = true;
    t = t.substring(1);
  } else if (t.startsWith('+')) {
    t = t.substring(1);
  }
  if (!t.contains(RegExp(r'\d'))) throw ImportoNonValido(testo);

  String interi;
  var decimali = '';
  final virgola = t.lastIndexOf(',');
  final puntoUltimo = t.lastIndexOf('.');
  final migliaia = RegExp(r'^\d{1,3}(,\d{3})+$');
  String senzaPunti(String t) {
    if (t.contains('.') && !RegExp(r'^[1-9]\d{0,2}(\.\d{3})+$').hasMatch(t)) {
      throw ImportoNonValido(testo);
    }
    return t.replaceAll('.', '');
  }

  if (virgola >= 0 && puntoUltimo > virgola) {
    // "2,806.37": virgole per le migliaia, punto per i decimali.
    interi = t.substring(0, puntoUltimo);
    if (!RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(interi)) {
      throw ImportoNonValido(testo);
    }
    interi = interi.replaceAll(',', '');
    decimali = t.substring(puntoUltimo + 1);
  } else if (virgola >= 0 &&
      migliaia.hasMatch(t) &&
      (t.indexOf(',') != virgola || Lingua.inglese)) {
    // "1,234,567", oppure in inglese una sola virgola seguita da tre cifre
    // ("1,234"): sono le migliaia.
    interi = t.replaceAll(',', '');
  } else if (virgola >= 0) {
    interi = senzaPunti(t.substring(0, virgola));
    decimali = t.substring(virgola + 1);
  } else {
    final punto = t.lastIndexOf('.');
    final ultimaParte = punto >= 0 ? t.substring(punto + 1) : '';
    final unSoloPunto = punto >= 0 && t.indexOf('.') == punto;
    if (unSoloPunto && ultimaParte.isNotEmpty && ultimaParte.length <= 2) {
      interi = t.substring(0, punto);
      decimali = ultimaParte;
    } else {
      interi = senzaPunti(t);
    }
  }

  if (interi.isEmpty) interi = '0';
  final soloCifre = RegExp(r'^\d+$');
  if (!soloCifre.hasMatch(interi) ||
      decimali.length > 2 ||
      (decimali.isNotEmpty && !soloCifre.hasMatch(decimali))) {
    throw ImportoNonValido(testo);
  }

  // Oltre 15 cifre di euro i centesimi non stanno più in un intero.
  interi = interi.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (interi.length > 15) throw ImportoNonValido(testo);
  final valore = int.parse(interi) * 100 + int.parse(decimali.padRight(2, '0'));
  return negativo ? -valore : valore;
}

/// Calcola un'espressione scritta in un campo importo e restituisce i
/// centesimi.
///
/// Operazioni: `+`, `-` (anche `−`), moltiplicazione (`*`, `×`, `x`),
/// divisione (`/`, `÷`, `:`) e parentesi. La moltiplicazione e la divisione
/// precedono somma e sottrazione. I numeri si scrivono come in
/// [analizzaImporto]: "200+50", "12,50*3", "(100-20)/3".
///
/// Il calcolo è esatto, con frazioni di interi, senza `double`; solo il
/// risultato finale si arrotonda al centesimo (a metà si va via dallo zero).
///
/// Se [base] è indicato e il testo comincia con un operatore (vedi
/// [parteDalValore]), il calcolo parte da [base]: con base 20000 (200,00) il
/// testo "+50" dà 25000 e "-50" dà 15000.
int calcolaImporto(String testo, {int? base}) {
  final t = testo
      .replaceAll('€', '')
      .replaceAll(RegExp(r'\s'), '')
      .replaceAll(segnoMeno, '-');
  if (t.isEmpty) throw ImportoNonValido(testo);
  return _Espressione(t, testo, parteDalValore(testo) ? base : null).calcola();
}

/// Se [testo] comincia con un operatore, e quindi parte dal valore già
/// presente nel campo. Vale il `-` della tastiera; il meno tipografico `−` è
/// invece il segno degli importi scritti dall'app ([formattaImporto]).
bool parteDalValore(String testo) =>
    RegExp(r'^[+\-*/×÷x:]')
        .hasMatch(testo.replaceAll('€', '').replaceAll(RegExp(r'\s'), ''));

/// Frazione esatta con [BigInt].
class _Frazione {
  _Frazione(BigInt n, BigInt d) {
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final g = n.gcd(d);
    num = g == BigInt.zero ? n : n ~/ g;
    den = g == BigInt.zero ? d : d ~/ g;
  }

  late final BigInt num;
  late final BigInt den;

  _Frazione operator +(_Frazione o) =>
      _Frazione(num * o.den + o.num * den, den * o.den);
  _Frazione operator -(_Frazione o) =>
      _Frazione(num * o.den - o.num * den, den * o.den);
  _Frazione operator *(_Frazione o) => _Frazione(num * o.num, den * o.den);
  _Frazione operator /(_Frazione o) => _Frazione(num * o.den, den * o.num);
  _Frazione operator -() => _Frazione(-num, den);
}

class _Espressione {
  _Espressione(this._t, this._originale, this._base);

  final String _t;
  final String _originale;
  final int? _base;
  var _i = 0;

  Never _errore() => throw ImportoNonValido(_originale);

  /// Restituisce i centesimi arrotondati.
  int calcola() {
    final v = _somma();
    if (_i != _t.length) _errore();
    // Valore in euro → centesimi, arrotondato a metà via dallo zero.
    final n = v.num * BigInt.from(100);
    final negativo = n.isNegative;
    final assoluto = n.abs();
    var q = assoluto ~/ v.den;
    if ((assoluto % v.den) * BigInt.two >= v.den) q += BigInt.one;
    final r = negativo ? -q : q;
    if (!r.isValidInt) _errore();
    return r.toInt();
  }

  String? get _c => _i < _t.length ? _t[_i] : null;

  _Frazione _somma() {
    var v = _prodotto();
    while (_c == '+' || _c == '-') {
      final op = _c;
      _i++;
      final w = _prodotto();
      v = op == '+' ? v + w : v - w;
    }
    return v;
  }

  _Frazione _prodotto() {
    var v = _fattore();
    while (const ['*', '×', 'x', '/', '÷', ':'].contains(_c)) {
      final moltiplica = const ['*', '×', 'x'].contains(_c);
      _i++;
      final w = _fattore();
      if (!moltiplica && w.num == BigInt.zero) _errore();
      v = moltiplica ? v * w : v / w;
    }
    return v;
  }

  _Frazione _fattore() {
    final c = _c;
    // Un operatore all'inizio parte dal valore attuale, se c'è.
    if (_i == 0 && _base != null && c != null && '+-*×x/÷:'.contains(c)) {
      return _Frazione(BigInt.from(_base), BigInt.from(100));
    }
    if (c == '-') {
      _i++;
      return -_fattore();
    }
    if (c == '+') {
      _i++;
      return _fattore();
    }
    if (c == '(') {
      _i++;
      final v = _somma();
      if (_c != ')') _errore();
      _i++;
      return v;
    }
    final inizio = _i;
    while (_i < _t.length && RegExp(r'[\d.,]').hasMatch(_t[_i])) {
      _i++;
    }
    if (_i == inizio) _errore();
    final cent = analizzaImporto(_t.substring(inizio, _i));
    return _Frazione(BigInt.from(cent), BigInt.from(100));
  }
}

/// Centesimi da un numero decimale scritto con il punto, anche in notazione
/// scientifica come lo salva Excel ("12.300000000000001", "1.5E-2"). Oltre i
/// centesimi si arrotonda, a metà strada lontano da zero.
int? centesimiDaNumero(String testo) {
  final m = RegExp(r'^([-+]?)(\d*)(?:\.(\d*))?(?:[eE]([-+]?\d+))?$')
      .firstMatch(testo.trim());
  if (m == null) return null;
  var interi = m.group(2)!;
  var decimali = m.group(3) ?? '';
  if (interi.isEmpty && decimali.isEmpty) return null;
  final esponente = int.parse(m.group(4) ?? '0');
  // Si sposta la virgola sulle cifre, senza calcoli.
  var cifre = interi + decimali;
  var posizione = interi.length + esponente;
  if (posizione < 0) {
    cifre = '0' * -posizione + cifre;
    posizione = 0;
  }
  if (posizione > cifre.length) cifre = cifre.padRight(posizione, '0');
  interi = cifre.substring(0, posizione);
  decimali = cifre.substring(posizione).padRight(3, '0');
  if (interi.length > 15) return null;
  var valore =
      int.parse(interi.isEmpty ? '0' : interi) * 100 +
      int.parse(decimali.substring(0, 2));
  if (decimali.codeUnitAt(2) >= 0x35) valore++; // '5'
  return m.group(1) == '-' ? -valore : valore;
}

/// Centesimi da un importo scritto come testo, all'italiana o all'inglese:
/// "1.234,56", "-1,234.56", "€ 12,5", "(12,00)", "12,00-", "12.345" (punto
/// delle migliaia). Con punti e virgole insieme, l'ultimo separatore è quello
/// dei decimali; con un solo separatore seguito da tre cifre sono migliaia.
///
/// Non si fonde con [analizzaImporto], per scelta: questa legge i file (YNAB,
/// fogli) senza sapere la lingua e accetta di tutto (parentesi, meno in
/// coda, "EUR", più di due decimali arrotondati, "0.123" come 12 centesimi);
/// l'altra legge ciò che si digita, segue la lingua scelta ("1,234" in
/// italiano è un errore) e rifiuta ciò che è ambiguo. I test in
/// `importo_test.dart` fissano le differenze.
int centesimiDaTesto(String testo) {
  var t = testo
      .replaceAll(RegExp(r"[\s\u00A0\u202F€$£']|EUR|eur"), '')
      .replaceAll('−', '-');
  var negativo = false;
  if (t.startsWith('(') && t.endsWith(')')) {
    negativo = true;
    t = t.substring(1, t.length - 1);
  }
  if (t.startsWith('-')) {
    negativo = !negativo;
    t = t.substring(1);
  } else if (t.startsWith('+')) {
    t = t.substring(1);
  } else if (t.endsWith('-')) {
    negativo = !negativo;
    t = t.substring(0, t.length - 1);
  }
  if (!RegExp(r'^[\d.,]*\d[\d.,]*$').hasMatch(t)) {
    throw ImportoNonValido(testo);
  }
  final ultimoPunto = t.lastIndexOf('.');
  final ultimaVirgola = t.lastIndexOf(',');
  String interi;
  var decimali = '';
  if (ultimoPunto >= 0 && ultimaVirgola >= 0) {
    final sep = ultimoPunto > ultimaVirgola ? ultimoPunto : ultimaVirgola;
    interi = t.substring(0, sep).replaceAll(RegExp(r'[.,]'), '');
    decimali = t.substring(sep + 1);
  } else if (ultimoPunto >= 0 || ultimaVirgola >= 0) {
    final car = ultimoPunto >= 0 ? '.' : ',';
    final sep = ultimoPunto >= 0 ? ultimoPunto : ultimaVirgola;
    final volte = car.allMatches(t).length;
    final dopo = t.substring(sep + 1);
    // Tre cifre dopo il segno sono migliaia, ma non se davanti c'è solo zero.
    final zero = RegExp(r'^0*$').hasMatch(t.substring(0, sep));
    if (volte == 1 && (dopo.length != 3 || zero)) {
      interi = t.substring(0, sep);
      decimali = dopo;
    } else {
      interi = t.replaceAll(car, '');
    }
  } else {
    interi = t;
  }
  if (decimali.contains(RegExp(r'[.,]'))) {
    throw ImportoNonValido(testo);
  }
  final valore = centesimiDaNumero(
    '${interi.isEmpty ? '0' : interi}.${decimali.isEmpty ? '0' : decimali}',
  );
  if (valore == null) throw ImportoNonValido(testo);
  return negativo ? -valore : valore;
}
