// SPDX-License-Identifier: GPL-3.0-or-later
/// Semaforo della spesa: per i mesi (calendario dei mesi) e per i giorni
/// (calendario del mese nel Report). Importi in centesimi interi.
library;

import 'mese.dart';

enum Semaforo { verde, giallo, rosso }

/// Semaforo di un mese: verde se lo speso nelle categorie è sotto il 90%
/// dell'assegnato, giallo dal 90% al 100%, rosso se lo supera. `null` per un
/// mese senza assegnato né spesa.
Semaforo? semaforoMese({required int assegnato, required int speso}) {
  if (assegnato <= 0 && speso <= 0) return null;
  if (speso > assegnato) return Semaforo.rosso;
  // speso >= 90% di assegnato, senza virgola mobile.
  if (speso * 10 >= assegnato * 9) return Semaforo.giallo;
  return Semaforo.verde;
}

/// Quota dello speso sull'assegnato in punti percentuali arrotondati; `null`
/// se non c'è assegnato.
int? percentualeSpeso({required int assegnato, required int speso}) =>
    assegnato <= 0 ? null : (speso * 100 + assegnato ~/ 2) ~/ assegnato;

/// Spesa di un giorno, per il calendario del mese.
class GiornoSpesa {
  const GiornoSpesa({
    required this.giorno,
    required this.variabile,
    required this.fissa,
  });

  final int giorno;

  /// Uscite nette del giorno nelle categorie non fisse e senza categoria.
  final int variabile;

  /// Uscite nette del giorno nelle categorie segnate come spesa fissa.
  final int fissa;
}

/// Spesa giorno per giorno di un mese e il semaforo di ogni giorno.
///
/// Regola: si confronta la spesa variabile del giorno con la media
/// giornaliera del mese (spesa variabile del mese diviso i giorni contati).
/// Verde fino alla media, giallo fino al doppio, rosso oltre; nessun colore
/// nei giorni senza spesa variabile. Le spese fisse restano fuori, altrimenti
/// colorerebbero sempre di rosso gli stessi giorni.
class CalendarioSpesa {
  CalendarioSpesa({
    required this.mese,
    required this.giorni,
    required this.giorniContati,
  });

  final Mese mese;

  /// Un elemento per ogni giorno del mese, dal primo.
  final List<GiornoSpesa> giorni;

  /// Giorni su cui si fa la media: tutti per un mese passato, fino a oggi
  /// per il mese in corso.
  final int giorniContati;

  late final int totaleVariabile = giorni.fold(0, (s, g) => s + g.variabile);

  /// Media giornaliera della spesa variabile, arrotondata al centesimo.
  int get media => giorniContati <= 0
      ? 0
      : (totaleVariabile + giorniContati ~/ 2) ~/ giorniContati;

  Semaforo? semaforo(GiornoSpesa g) {
    if (g.variabile <= 0 || giorniContati <= 0) return null;
    // Confronto con la media esatta (totale / giorni), senza arrotondare.
    final scala = g.variabile * giorniContati;
    if (scala <= totaleVariabile) return Semaforo.verde;
    if (scala <= 2 * totaleVariabile) return Semaforo.giallo;
    return Semaforo.rosso;
  }
}

/// Un movimento ridotto a ciò che serve al calendario.
class MovimentoGiorno {
  const MovimentoGiorno({
    required this.data,
    required this.importo,
    this.fissa = false,
    this.trasferimento = false,
    this.saldoIniziale = false,
  });

  final DateTime data;

  /// Centesimi, negativi per le uscite.
  final int importo;
  final bool fissa;
  final bool trasferimento;
  final bool saldoIniziale;
}

/// Costruisce il calendario di [mese] da uscite e rimborsi (chi chiama non
/// passa le entrate senza categoria). Trasferimenti e saldi iniziali non
/// contano; un rimborso riduce la spesa del suo giorno. [oggi] decide i
/// giorni contati.
CalendarioSpesa calcolaCalendario({
  required Mese mese,
  required Iterable<MovimentoGiorno> movimenti,
  required DateTime oggi,
}) {
  final ultimo = mese.fine.subtract(const Duration(days: 1)).day;
  final variabile = List.filled(ultimo, 0);
  final fissa = List.filled(ultimo, 0);
  for (final m in movimenti) {
    if (!mese.contiene(m.data) || m.trasferimento || m.saldoIniziale) {
      continue;
    }
    final i = m.data.day - 1;
    if (m.fissa) {
      fissa[i] -= m.importo;
    } else {
      variabile[i] -= m.importo;
    }
  }
  final meseOggi = Mese.di(oggi);
  final giorniContati = meseOggi == mese
      ? oggi.day
      : (mese < meseOggi ? ultimo : 0);
  return CalendarioSpesa(
    mese: mese,
    giorni: [
      for (var g = 1; g <= ultimo; g++)
        GiornoSpesa(
          giorno: g,
          variabile: variabile[g - 1] < 0 ? 0 : variabile[g - 1],
          fissa: fissa[g - 1] < 0 ? 0 : fissa[g - 1],
        ),
    ],
    giorniContati: giorniContati,
  );
}
