// SPDX-License-Identifier: GPL-3.0-or-later
/// Giorni di calendario salvati come testo `AAAA-MM-GG`, senza ora né fuso:
/// lo stesso giorno in ogni fuso del dispositivo che li legge.
library;

import 'package:drift/drift.dart';

/// Testo `AAAA-MM-GG` del giorno di [g], com'è nel suo fuso.
String testoGiorno(DateTime g) =>
    '${g.year.toString().padLeft(4, '0')}-'
    '${g.month.toString().padLeft(2, '0')}-'
    '${g.day.toString().padLeft(2, '0')}';

/// Scrive `AAAA-MM-GG` e legge le prime 10 lettere, quindi accetta anche il
/// formato vecchio (`2027-01-01T00:00:00.000+01:00`), che comincia già con il
/// giorno scelto da chi l'ha scritto.
class ConvertitoreGiorno extends TypeConverter<DateTime, String> {
  const ConvertitoreGiorno();

  @override
  DateTime fromSql(String testo) => DateTime(
    int.parse(testo.substring(0, 4)),
    int.parse(testo.substring(5, 7)),
    int.parse(testo.substring(8, 10)),
  );

  @override
  String toSql(DateTime g) => testoGiorno(g);
}

/// Confronti di una colonna-giorno con un giorno. Sono confronti di testo:
/// con limiti a inizio giorno (`>=` dal primo, `<` dal giorno dopo l'ultimo)
/// valgono anche per le righe nel formato vecchio, che hanno l'ora dopo il
/// giorno.
extension ColonnaGiorno on GeneratedColumnWithTypeConverter<DateTime, String> {
  Expression<bool> dalGiorno(DateTime g) =>
      isBiggerOrEqualValue(testoGiorno(g));
  Expression<bool> primaDelGiorno(DateTime g) =>
      isSmallerThanValue(testoGiorno(g));
}
