// SPDX-License-Identifier: GPL-3.0-or-later
import 'lingua.dart';

/// Un mese di calendario, unità di base del budget.
class Mese implements Comparable<Mese> {
  const Mese(this.anno, this.numero)
    : assert(numero >= 1 && numero <= 12, 'Il mese va da 1 a 12');

  /// Il mese che contiene [data].
  Mese.di(DateTime data) : this(data.year, data.month);

  /// Ricostruisce un mese dalla chiave numerica `aaaamm` (es. 202611).
  factory Mese.daChiave(int chiave) => Mese(chiave ~/ 100, chiave % 100);

  final int anno;
  final int numero;

  /// Chiave numerica `aaaamm`, comoda per il database e ordinabile.
  int get chiave => anno * 100 + numero;

  /// Primo giorno del mese.
  DateTime get inizio => DateTime(anno, numero);

  /// Primo giorno del mese successivo (escluso dall'intervallo del mese).
  DateTime get fine => successivo.inizio;

  Mese get successivo =>
      numero == 12 ? Mese(anno + 1, 1) : Mese(anno, numero + 1);

  Mese get precedente =>
      numero == 1 ? Mese(anno - 1, 12) : Mese(anno, numero - 1);

  /// Il mese [mesi] mesi prima di questo.
  Mese indietro(int mesi) {
    final indice = anno * 12 + numero - 1 - mesi;
    return Mese(indice ~/ 12, indice % 12 + 1);
  }

  /// Numero di mesi da questo a [altro], contando entrambi gli estremi.
  /// Se [altro] è precedente restituisce 0.
  int mesiFinoA(Mese altro) {
    final differenza = (altro.anno - anno) * 12 + (altro.numero - numero);
    return differenza < 0 ? 0 : differenza + 1;
  }

  bool contiene(DateTime data) => data.year == anno && data.month == numero;

  @override
  int compareTo(Mese other) => chiave.compareTo(other.chiave);

  bool operator <(Mese other) => chiave < other.chiave;
  bool operator <=(Mese other) => chiave <= other.chiave;
  bool operator >(Mese other) => chiave > other.chiave;

  @override
  bool operator ==(Object other) => other is Mese && other.chiave == chiave;

  @override
  int get hashCode => chiave.hashCode;

  static const _nomi = [
    'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', //
    'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
  ];

  static const _nomiInglesi = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// Nome per l'interfaccia nella lingua corrente, es. "novembre 2026" o
  /// "November 2026".
  String get nome =>
      '${(Lingua.inglese ? _nomiInglesi : _nomi)[numero - 1]} $anno';

  @override
  String toString() => nome;
}
