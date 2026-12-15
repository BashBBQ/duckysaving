/// Formati di date e testi per l'interfaccia.
library;

import '../core/mese.dart';

String dueCifre(int n) => n.toString().padLeft(2, '0');

/// "14/11"
String dataBreve(DateTime d) => '${dueCifre(d.day)}/${dueCifre(d.month)}';

/// "14/11/2026"
String dataCompleta(DateTime d) => '${dataBreve(d)}/${d.year}';

/// "Novembre 2026"
String titoloMese(Mese m) => '${m.nome[0].toUpperCase()}${m.nome.substring(1)}';

/// "Novembre 2026", "Settembre – Novembre 2026",
/// "Dicembre 2026 – Febbraio 2027".
String titoloPeriodo(Mese inizio, Mese fine) {
  if (inizio == fine) return titoloMese(fine);
  final nomeFine = titoloMese(fine);
  if (inizio.anno == fine.anno) {
    final soloMese = titoloMese(inizio).split(' ').first;
    return '$soloMese – $nomeFine';
  }
  return '${titoloMese(inizio)} – $nomeFine';
}

/// Nome del mese di scadenza di un obiettivo: "giugno", oppure
/// "giugno 2028" se è a più di un anno da [oggi].
String scadenzaBreve(Mese scadenza, Mese oggi) {
  final nome = scadenza.nome.split(' ').first;
  return oggi.mesiFinoA(scadenza) <= 12 ? nome : '$nome ${scadenza.anno}';
}

const _abbreviazioni = [
  'gen', 'feb', 'mar', 'apr', 'mag', 'giu', //
  'lug', 'ago', 'set', 'ott', 'nov', 'dic',
];

/// "nov"
String meseAbbreviato(Mese m) => _abbreviazioni[m.numero - 1];

/// "nov 2026"
String meseBreve(Mese m) => '${meseAbbreviato(m)} ${m.anno}';
