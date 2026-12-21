// SPDX-License-Identifier: GPL-3.0-or-later
/// Calendario delle transazioni ricorrenti: quando cade ogni scadenza.
///
/// Ogni scadenza si calcola dalla data di inizio e dal suo numero d'ordine,
/// non dalla scadenza precedente: così una ricorrenza mensile che parte il
/// 31 gennaio cade il 28 febbraio e poi di nuovo il 31 marzo.
library;

/// Frequenze di una ricorrenza, le stesse di YNAB 4. I nomi sono salvati nel
/// database: si possono aggiungere valori, non rinominarli.
enum Frequenza {
  unaVolta,
  giornaliera,
  settimanale,
  ogniDueSettimane,
  dueVolteAlMese,
  ogniQuattroSettimane,
  mensile,
  ogniDueMesi,
  trimestrale,
  ogniQuattroMesi,
  semestrale,
  annuale,
  ogniDueAnni,
}

/// Uscita, entrata o trasferimento tra due conti.
enum TipoMovimento { uscita, entrata, trasferimento }

/// Oltre questo numero di scadenze arretrate in una volta la generazione si
/// ferma: protegge da date di inizio sbagliate di molti anni.
const massimoScadenzeArretrate = 1000;

/// Data della scadenza numero [n] (da zero) a partire da [inizio].
///
/// "Due volte al mese" cade nel giorno di [inizio] e 15 giorni prima o dopo
/// (prima se [inizio] è oltre il 15): per esempio il 10 e il 25, oppure il
/// 20 e il 5. Per [Frequenza.unaVolta] conta solo la scadenza zero.
DateTime scadenza(DateTime inizio, Frequenza frequenza, int n) {
  final giorni = switch (frequenza) {
    Frequenza.giornaliera => 1,
    Frequenza.settimanale => 7,
    Frequenza.ogniDueSettimane => 14,
    Frequenza.ogniQuattroSettimane => 28,
    _ => 0,
  };
  if (giorni > 0) {
    return DateTime(inizio.year, inizio.month, inizio.day + giorni * n);
  }
  if (frequenza == Frequenza.unaVolta) return inizio;
  if (frequenza == Frequenza.dueVolteAlMese) {
    final primo = inizio.day;
    final secondo = primo <= 15 ? primo + 15 : primo - 15;
    if (primo <= 15) {
      // 10, 25, 10 del mese dopo, ...
      return _giornoDelMese(inizio, n ~/ 2, n.isEven ? primo : secondo);
    }
    // 20, 5 del mese dopo, 20 del mese dopo, ...
    return _giornoDelMese(inizio, (n + 1) ~/ 2, n.isEven ? primo : secondo);
  }
  final mesi = switch (frequenza) {
    Frequenza.mensile => 1,
    Frequenza.ogniDueMesi => 2,
    Frequenza.trimestrale => 3,
    Frequenza.ogniQuattroMesi => 4,
    Frequenza.semestrale => 6,
    Frequenza.ogniDueAnni => 24,
    _ => 12,
  };
  return _giornoDelMese(inizio, mesi * n, inizio.day);
}

/// Il [giorno] del mese che viene [mesi] dopo quello di [inizio]; se quel
/// mese è più corto, l'ultimo giorno.
DateTime _giornoDelMese(DateTime inizio, int mesi, int giorno) {
  final indice = inizio.month - 1 + mesi;
  final anno = inizio.year + indice ~/ 12;
  final mese = indice % 12 + 1;
  // Il giorno 0 del mese dopo è l'ultimo giorno di questo mese.
  final ultimo = DateTime(anno, mese + 1, 0).day;
  return DateTime(anno, mese, giorno > ultimo ? ultimo : giorno);
}

/// Vero se la serie non ha una scadenza numero [n].
bool _oltreLaFine(Frequenza frequenza, int n) =>
    frequenza == Frequenza.unaVolta && n > 0;

/// Scadenze da inserire fino a [oggi] compreso, a partire dalla numero
/// [generate] (quelle prima sono già state inserite). Con [fine] la serie si
/// ferma a quella data, compresa.
List<({int numero, DateTime data})> scadenzeDovute({
  required DateTime inizio,
  required Frequenza frequenza,
  required int generate,
  required DateTime oggi,
  DateTime? fine,
}) {
  final limite = _giorno(fine != null && fine.isBefore(oggi) ? fine : oggi);
  final dovute = <({int numero, DateTime data})>[];
  for (var n = generate; dovute.length < massimoScadenzeArretrate; n++) {
    if (_oltreLaFine(frequenza, n)) break;
    final data = scadenza(inizio, frequenza, n);
    if (data.isAfter(limite)) break;
    dovute.add((numero: n, data: data));
  }
  return dovute;
}

/// Date delle scadenze che cadono dopo [oggi] ed entro [finoA] (comprese),
/// a partire dalla numero [generate]. Quelle di [oggi] e dei giorni prima
/// sono già dovute e le prepara la generazione, non sono "previste".
List<DateTime> scadenzePreviste({
  required DateTime inizio,
  required Frequenza frequenza,
  required int generate,
  required DateTime oggi,
  required DateTime finoA,
  DateTime? fine,
}) {
  final da = _giorno(oggi);
  final limite = _giorno(fine != null && fine.isBefore(finoA) ? fine : finoA);
  final previste = <DateTime>[];
  for (var n = generate; previste.length < massimoScadenzeArretrate; n++) {
    if (_oltreLaFine(frequenza, n)) break;
    final data = scadenza(inizio, frequenza, n);
    if (data.isAfter(limite)) break;
    if (data.isAfter(da)) previste.add(data);
  }
  return previste;
}

/// Date delle scadenze che cadono tra [da] e [a] (comprese), contando dalla
/// prima della serie, comprese quelle già inserite. Serve a sapere quanto è
/// programmato in un mese.
List<DateTime> scadenzeNelPeriodo({
  required DateTime inizio,
  required Frequenza frequenza,
  required DateTime da,
  required DateTime a,
  DateTime? fine,
}) {
  final primo = _giorno(da);
  final limite = _giorno(fine != null && fine.isBefore(a) ? fine : a);
  final nel = <DateTime>[];
  for (var n = 0; n < 100000; n++) {
    if (_oltreLaFine(frequenza, n)) break;
    final data = scadenza(inizio, frequenza, n);
    if (data.isAfter(limite)) break;
    if (!data.isBefore(primo)) nel.add(data);
  }
  return nel;
}

/// La prossima scadenza ancora da inserire, oppure `null` se la serie è
/// finita.
DateTime? prossimaScadenza({
  required DateTime inizio,
  required Frequenza frequenza,
  required int generate,
  DateTime? fine,
}) {
  if (_oltreLaFine(frequenza, generate)) return null;
  final data = scadenza(inizio, frequenza, generate);
  if (fine != null && data.isAfter(_giorno(fine))) return null;
  return data;
}

DateTime _giorno(DateTime d) => DateTime(d.year, d.month, d.day);

/// Volte in due anni, per riportare un importo al mese (in due anni per
/// contare anche «ogni due anni» senza frazioni).
///
/// Approssimazione voluta: due anni contano 730 giorni (senza il 29
/// febbraio; la media vera è 730,5), cioè 104 settimane intere. L'errore
/// sul valore mensile è sotto lo 0,1% per «giornaliera» (730 su 730,5) e
/// sotto lo 0,4% per le frequenze a settimane (104 su 104,36). Le
/// frequenze a mesi sono esatte.
int _volteInDueAnni(Frequenza f) => switch (f) {
  Frequenza.unaVolta => 0,
  Frequenza.giornaliera => 730,
  Frequenza.settimanale => 104,
  Frequenza.ogniDueSettimane => 52,
  Frequenza.dueVolteAlMese => 48,
  Frequenza.ogniQuattroSettimane => 26,
  Frequenza.mensile => 24,
  Frequenza.ogniDueMesi => 12,
  Frequenza.trimestrale => 8,
  Frequenza.ogniQuattroMesi => 6,
  Frequenza.semestrale => 4,
  Frequenza.annuale => 2,
  Frequenza.ogniDueAnni => 1,
};

/// [importo] (in centesimi) riportato a un mese: un annuale di 120,00 €
/// vale 10,00 € al mese, un settimanale di 10,00 € ne vale 43,33. Una
/// ricorrenza «una volta» vale zero. Arrotonda al centesimo, a metà lontano
/// da zero.
int centesimiAlMese(int importo, Frequenza frequenza) {
  final totale = importo * _volteInDueAnni(frequenza);
  final resto = totale.abs() % 24;
  final quoziente = totale.abs() ~/ 24;
  final arrotondato = resto * 2 >= 24 ? quoziente + 1 : quoziente;
  return totale < 0 ? -arrotondato : arrotondato;
}
