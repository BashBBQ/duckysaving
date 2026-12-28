// SPDX-License-Identifier: GPL-3.0-or-later
/// Dove la sincronizzazione scrive e legge i suoi file: l'interfaccia
/// [CartellaSinc] e la cartella del disco [CartellaLocale].
library;

import 'dart:io';

import 'cartelle_budget.dart';

/// Dove si scrivono e leggono i file della sincronizzazione. Su desktop è
/// una cartella sincronizzata dal client di Dropbox ([CartellaLocale]).
abstract interface class CartellaSinc {
  /// Contenuto del file [nome] nella sottocartella [budget], `null` se non
  /// c'è.
  Future<String?> leggi(String budget, String nome);

  /// Scrive (sostituendolo) il file [nome] nella sottocartella [budget].
  Future<void> scrivi(String budget, String nome, String contenuto);

  /// Aggiunge [contenuto] in fondo al file [nome] della sottocartella
  /// [budget], creandolo se manca.
  Future<void> aggiungi(String budget, String nome, String contenuto);

  /// Dimensione in byte del file [nome], `null` se non c'è.
  Future<int?> dimensione(String budget, String nome);

  /// Elimina il file [nome], se c'è.
  Future<void> elimina(String budget, String nome);

  /// Nomi dei file nella sottocartella [budget].
  Future<List<String>> elenca(String budget);

  /// Sottocartelle presenti, cioè i budget condivisi.
  Future<List<String>> budget();

  /// Descrizione da mostrare (il percorso della cartella).
  String get descrizione;
}

/// Una cartella del disco, di norma dentro quella di Dropbox.
class CartellaLocale implements CartellaRinominabile {
  CartellaLocale(this.percorso);

  final String percorso;

  @override
  String get descrizione => percorso;

  File _file(String budget, String nome) => File(
    '$percorso${Platform.pathSeparator}$budget'
    '${Platform.pathSeparator}$nome',
  );

  @override
  Future<String?> leggi(String budget, String nome) async {
    final f = _file(budget, nome);
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  /// Scrive in un file temporaneo e poi lo rinomina: chi legge (o il client
  /// di Dropbox) non vede mai un file scritto a metà.
  @override
  Future<void> scrivi(String budget, String nome, String contenuto) async {
    final f = _file(budget, nome);
    await f.parent.create(recursive: true);
    final temporaneo = File('${f.path}.tmp');
    await temporaneo.writeAsString(contenuto, flush: true);
    await temporaneo.rename(f.path);
  }

  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) async {
    final f = _file(budget, nome);
    await f.parent.create(recursive: true);
    await f.writeAsString(contenuto, mode: FileMode.append, flush: true);
  }

  @override
  Future<int?> dimensione(String budget, String nome) async {
    final f = _file(budget, nome);
    return await f.exists() ? f.length() : null;
  }

  @override
  Future<void> elimina(String budget, String nome) async {
    final f = _file(budget, nome);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> elenca(String budget) async {
    final d = Directory('$percorso${Platform.pathSeparator}$budget');
    if (!await d.exists()) return [];
    return [
      await for (final e in d.list())
        if (e is File) e.uri.pathSegments.last,
    ];
  }

  @override
  Future<void> rinominaSottocartella(String da, String a) async {
    final sep = Platform.pathSeparator;
    final destinazione = Directory('$percorso$sep$a');
    if (await destinazione.exists()) {
      throw FileSystemException('Cartella già presente', destinazione.path);
    }
    await Directory('$percorso$sep$da').rename(destinazione.path);
  }

  @override
  Future<List<String>> budget() async {
    final d = Directory(percorso);
    if (!await d.exists()) return [];
    return [
      await for (final e in d.list())
        if (e is Directory) e.uri.pathSegments.where((s) => s.isNotEmpty).last,
    ];
  }
}
