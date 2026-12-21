// SPDX-License-Identifier: GPL-3.0-or-later
/// Registro degli errori, nella cartella dei dati dell'app: serve a capire
/// dopo che cosa è andato storto.
library;

import 'dart:io';

/// Oltre questa dimensione `errori.log` diventa `errori.log.1`, che
/// sostituisce quello di prima.
const maxRegistroErrori = 100 * 1024;

/// Aggiunge una riga con ora, [contesto] ed [errore]. Non lancia mai: un
/// registro non scrivibile (disco pieno) non deve aggiungere un altro guasto.
void annotaErrore(Directory cartella, String contesto, Object errore) {
  try {
    final file = File('${cartella.path}/errori.log');
    if (file.existsSync() && file.lengthSync() > maxRegistroErrori) {
      file.renameSync('${file.path}.1');
    }
    file.writeAsStringSync(
      '${DateTime.now().toIso8601String()} $contesto: $errore\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {
    // Niente da fare.
  }
}

/// La prima riga di [errore], accorciata, per un messaggio a schermo.
String erroreInBreve(Object errore) {
  final riga = '$errore'.split('\n').first;
  return riga.length <= 160 ? riga : '${riga.substring(0, 160)}…';
}

/// Vero se [errore] viene da un disco pieno: SQLite (`SQLITE_FULL`) o il
/// sistema operativo (`ENOSPC`; su Windows i due errori di disco pieno).
bool spazioEsaurito(Object errore, {bool? windows}) {
  if (errore is FileSystemException) {
    final codice = errore.osError?.errorCode;
    return (windows ?? Platform.isWindows)
        ? codice == 112 || codice == 39
        : codice == 28;
  }
  final testo = '$errore';
  return testo.contains('database or disk is full') ||
      testo.contains('No space left on device');
}

/// Messaggio per il backup del giorno non riuscito.
String messaggioBackupFallito(Object errore) => spazioEsaurito(errore)
    ? 'Il backup di oggi non è riuscito: lo spazio su disco è esaurito. '
          'Libera spazio; si riproverà alla prossima apertura.'
    : 'Il backup di oggi non è riuscito. Il budget funziona normalmente: '
          'si riproverà alla prossima apertura.\n'
          'Errore: ${erroreInBreve(errore)}';
