// SPDX-License-Identifier: GPL-3.0-or-later
/// Più budget sullo stesso dispositivo.
///
/// Ogni budget è un database SQLite a sé, in un proprio file nella cartella
/// dei dati dell'app; un piccolo indice in JSON (`duckysaving_budget.json`)
/// ne tiene il nome e ricorda l'ultimo aperto. Così i dati dei budget restano
/// separati, eliminarne uno è togliere un file e, quando arriverà la
/// sincronizzazione, ogni budget avrà il suo id stabile con cui allinearsi.
///
/// L'indice è piccolo e si legge e scrive in modo sincrono: un'operazione
/// non resta mai a metà mentre l'interfaccia ne avvia un'altra.
///
/// Il budget che esisteva prima di questa funzione è il file
/// `duckysaving.sqlite`: diventa "Il mio budget" senza essere spostato né
/// copiato.
library;

import 'dart:convert';
import 'dart:io';

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:drift/drift.dart'
    show TableUpdate, Variable, driftRuntimeOptions;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:uuid/uuid.dart';

import '../core/formato_data.dart';
import '../l10n/contesto.dart';
import 'database.dart';
import 'giorno.dart';
import 'registro_errori.dart';
import 'protezione.dart';
import 'sincronizzazione.dart';

/// Da chiamare appena aperta la connessione al database di un budget
/// protetto, prima di ogni altra istruzione: imposta cifrario e chiave
/// (testo esadecimale da [chiaveDatabase]). Senza [chiave] non fa niente.
void impostaChiave(CommonDatabase db, String? chiave) {
  if (chiave == null) return;
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(chiave)) {
    throw ArgumentError('Chiave del database non valida.');
  }
  db.execute("PRAGMA cipher = 'chacha20'");
  db.execute("PRAGMA key = '$chiave'");
}

/// Un budget dell'indice.
class VoceBudget {
  const VoceBudget({required this.id, required this.nome, required this.file});

  /// Identificativo stabile, che non cambia rinominando il budget.
  final String id;
  final String nome;

  /// Nome del file del database, senza `.sqlite`.
  final String file;

  VoceBudget conNome(String nome) => VoceBudget(id: id, nome: nome, file: file);

  Map<String, Object?> _json() => {'id': id, 'nome': nome, 'file': file};

  @override
  bool operator ==(Object other) =>
      other is VoceBudget &&
      other.id == id &&
      other.nome == nome &&
      other.file == file;

  @override
  int get hashCode => Object.hash(id, nome, file);

  @override
  String toString() => 'VoceBudget($nome, $file)';
}

/// Nome dato al budget che esisteva già, e al primo budget di chi parte da
/// zero.
String get nomePrimoBudget => lCorrente.nomePrimoBudget;

/// File del database usato prima che i budget fossero più d'uno.
const filePrimoBudget = 'duckysaving';

class NomeBudgetNonValido implements Exception {
  const NomeBudgetNonValido(this.messaggio);
  final String messaggio;

  @override
  String toString() => messaggio;
}

class ArchivioBudget {
  ArchivioBudget(this.cartella, {required this.apriDatabase});

  /// Archivio nella cartella dei dati dell'app. Fino al 25 novembre 2026
  /// i budget stavano nella cartella dei documenti (su Windows spesso
  /// sincronizzata da OneDrive, che può rovinare un database aperto): al
  /// primo avvio vengono spostati.
  static Future<ArchivioBudget> predefinito() async {
    final cartella = await getApplicationSupportDirectory();
    try {
      await spostaBudget(
        da: await getApplicationDocumentsDirectory(),
        a: cartella,
      );
    } catch (_) {
      // Se lo spostamento non riesce i file restano dove sono: l'app parte
      // comunque, con un budget nuovo, e al prossimo avvio si riprova.
    }
    return ArchivioBudget(
      cartella,
      apriDatabase: (file, chiave) => DatabaseDuckySaving(
        driftDatabase(
          name: file,
          native: DriftNativeOptions(
            databaseDirectory: () async => cartella,
            setup: (db) => impostaChiave(db, chiave),
          ),
        ),
      ),
    );
  }

  /// Sposta i file dei budget (database e indice) dalla cartella [da] alla
  /// cartella [a]. Non fa niente se [a] ha già l'indice, cioè se lo
  /// spostamento è già avvenuto o se i budget sono già lì. L'indice si
  /// sposta per ultimo: se lo spostamento si interrompe, si riprende al
  /// prossimo avvio. Un file già presente in [a] non viene sovrascritto.
  static Future<void> spostaBudget({
    required Directory da,
    required Directory a,
  }) async {
    if (da.absolute.path == a.absolute.path) return;
    final indice = File('${a.path}/$_nomeIndice');
    if (indice.existsSync() || !da.existsSync()) return;
    final database = RegExp(
      r'^duckysaving(-[0-9a-f-]{36})?\.sqlite(-wal|-shm|-journal)?$',
    );
    final daSpostare = [
      for (final f in da.listSync())
        if (f is File && database.hasMatch(f.uri.pathSegments.last)) f,
    ];
    final vecchioIndice = File('${da.path}/$_nomeIndice');
    if (vecchioIndice.existsSync()) daSpostare.add(vecchioIndice);
    if (daSpostare.isEmpty) return;
    a.createSync(recursive: true);
    for (final f in daSpostare) {
      final destinazione = File('${a.path}/${f.uri.pathSegments.last}');
      if (destinazione.existsSync()) continue;
      try {
        f.renameSync(destinazione.path);
      } on FileSystemException {
        // Su dischi diversi rinominare non basta: si copia e si cancella.
        f.copySync(destinazione.path);
        f.deleteSync();
      }
    }
  }

  static const _nomeIndice = 'duckysaving_budget.json';

  final Directory cartella;

  /// Apre il database del file indicato (senza `.sqlite`), con la chiave
  /// del database se il budget è protetto.
  final DatabaseDuckySaving Function(String file, String? chiave) apriDatabase;

  static const _uuid = Uuid();

  File get _indice => File('${cartella.path}/$_nomeIndice');

  List<VoceBudget>? _voci;
  String? _ultimo;

  /// I budget, in ordine alfabetico.
  Future<List<VoceBudget>> elenco() async {
    _carica();
    return List.unmodifiable(_voci!);
  }

  /// Il budget da aprire all'avvio: l'ultimo aperto, altrimenti il primo.
  Future<VoceBudget> daAprire() async {
    _carica();
    final voci = _voci!;
    return voci.firstWhere((v) => v.id == _ultimo, orElse: () => voci.first);
  }

  /// Apre il database di [voce]. Per un budget protetto serve
  /// [chiaveDb], ricavata con [chiaveDatabase] dalla chiave dei dati.
  DatabaseDuckySaving apri(VoceBudget voce, {String? chiaveDb}) {
    // Mentre si passa da un budget all'altro due database restano aperti per
    // un momento: sono file diversi, quindi l'avviso di Drift non serve.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    _riprendiCopiaCifrata(voce);
    return apriDatabase(voce.file, chiaveDb);
  }

  /// Apre [voce] con la chiave dei dati [chiave] (`null` se non è protetto).
  ///
  /// Il database si apre davvero qui (Drift di norma aspetta la prima
  /// lettura), così un budget che non si può aprire dà subito l'errore, prima
  /// di cambiare schermata: [BudgetDaVersionePiuNuova] se il file è di una
  /// versione dell'app più recente. In tal caso il file non viene toccato.
  Future<DatabaseDuckySaving> apriConChiave(
    VoceBudget voce,
    List<int>? chiave,
  ) async {
    final db = apri(
      voce,
      chiaveDb: chiave == null ? null : await chiaveDatabase(chiave),
    );
    try {
      await db.customSelect('SELECT 1').get();
    } catch (_) {
      await db.close();
      rethrow;
    }
    return db;
  }

  // -------------------------------------------------------------------
  // Password

  File _fileProtezione(VoceBudget voce, [String suffisso = '']) =>
      File('${cartella.path}/${voce.file}.chiave$suffisso');

  /// Rimette in ordine i file della protezione dopo un'interruzione a metà
  /// di [proteggi] o [togliPassword]: conta come è davvero il database.
  void _sistemaProtezione(VoceBudget voce) {
    final file = File('${cartella.path}/${voce.file}.sqlite');
    // Un journal non vuoto vuol dire che SQLite deve ancora annullare un
    // rekey interrotto: la prima pagina può essere già cambiata, le altre no.
    // Finché non l'ha fatto non si sa come sarà il database, quindi i file
    // della chiave non si toccano.
    // Lo stesso se la copia cifrata sta tornando al suo posto.
    if (_journalAttivo(file) || _ripristinoCifrato(voce).existsSync()) return;
    final inChiaro = _inChiaro(file);
    if (inChiaro == null) return;
    final nuova = _fileProtezione(voce, '.nuova');
    final attuale = _fileProtezione(voce);
    if (nuova.existsSync()) {
      if (inChiaro) {
        nuova.deleteSync();
      } else {
        nuova.renameSync(attuale.path);
      }
    }
    if (inChiaro && attuale.existsSync()) attuale.deleteSync();
  }

  static bool _journalAttivo(File database) {
    final journal = File('${database.path}-journal');
    return journal.existsSync() && journal.lengthSync() > 0;
  }

  /// Copia cifrata del database, tenuta solo durante [togliPassword].
  File _copiaCifrata(VoceBudget voce) =>
      File('${cartella.path}/${voce.file}.sqlite-cifrato');

  /// La copia di [_copiaCifrata] scelta per tornare al posto del database.
  File _ripristinoCifrato(VoceBudget voce) =>
      File('${cartella.path}/${voce.file}.sqlite-ripristino');

  /// Se [togliPassword] si è interrotto con la prima pagina già in chiaro,
  /// SQLite non sa più annullare: il database torna quello della copia
  /// cifrata. Da chiamare solo a database chiuso.
  void _riprendiCopiaCifrata(VoceBudget voce) {
    final file = File('${cartella.path}/${voce.file}.sqlite');
    final copia = _copiaCifrata(voce);
    final ripristino = _ripristinoCifrato(voce);
    if (copia.existsSync()) {
      if (!_journalAttivo(file)) {
        // Decifratura mai cominciata o finita: il database è intero.
        copia.deleteSync();
      } else if (_inChiaro(file) == true && !_inUso(file)) {
        // Da qui il ripristino va finito, anche se si interrompe a sua volta.
        copia.renameSync(ripristino.path);
      }
    }
    if (!ripristino.existsSync()) return;
    // Prima il journal: SQLite lo applicherebbe al database rimesso a posto.
    final journal = File('${file.path}-journal');
    if (journal.existsSync()) journal.deleteSync();
    ripristino.renameSync(file.path);
  }

  /// Vero se un'altra finestra dell'app sta scrivendo nel database: prova il
  /// blocco che SQLite tiene su questi byte (`PENDING_BYTE` e seguenti).
  static bool _inUso(File database) {
    final f = database.openSync(mode: FileMode.append);
    try {
      f.lockSync(FileLock.exclusive, 0x40000000, 0x40000000 + 512);
      return false;
    } on FileSystemException {
      return true;
    } finally {
      f.closeSync();
    }
  }

  /// La protezione di [voce], `null` se il budget non ha password.
  ProtezioneBudget? protezione(VoceBudget voce) {
    _sistemaProtezione(voce);
    final f = _fileProtezione(voce);
    if (!f.existsSync()) return null;
    try {
      return ProtezioneBudget.daJson(jsonDecode(f.readAsStringSync()));
    } catch (_) {
      return null;
    }
  }

  /// Vero se [voce] è protetto da password.
  bool protetto(VoceBudget voce) {
    _sistemaProtezione(voce);
    return _fileProtezione(voce).existsSync();
  }

  /// Ricava la chiave dei dati di [voce] dalla password; lancia
  /// [PasswordErrata]. Se il file della protezione è illeggibile lancia
  /// [StateError].
  Future<Uint8List> sblocca(VoceBudget voce, String password) async {
    final p = protezione(voce);
    if (p == null) {
      throw StateError('Il file con la chiave del budget è illeggibile.');
    }
    return p.sblocca(password);
  }

  /// Salva la protezione di [voce] (file temporaneo e poi rinominato).
  void salvaProtezione(
    VoceBudget voce,
    ProtezioneBudget p, {
    String suffisso = '',
  }) {
    final f = _fileProtezione(voce, suffisso);
    final temporaneo = File('${f.path}.tmp');
    temporaneo.writeAsStringSync(jsonEncode(p.json()), flush: true);
    temporaneo.renameSync(f.path);
  }

  /// Protegge con [password] il budget [voce], aperto in [db]: il database
  /// si cifra sul posto. I backup fatti prima, in chiaro, si eliminano.
  /// Restituisce la chiave dei dati.
  Future<Uint8List> proteggi(
    VoceBudget voce,
    DatabaseDuckySaving db,
    String password,
  ) async {
    if (protetto(voce)) throw StateError('Il budget ha già una password.');
    final (p, chiave) = await ProtezioneBudget.nuova(password);
    // Prima la protezione in un file a parte, poi il database: se l'app si
    // ferma a metà, all'apertura si tiene quella giusta.
    salvaProtezione(voce, p, suffisso: '.nuova');
    await db.customStatement('PRAGMA journal_mode = DELETE');
    await db.customStatement("PRAGMA cipher = 'chacha20'");
    await db.customStatement(
      "PRAGMA rekey = '${await chiaveDatabase(chiave)}'",
    );
    // Mentre il database era ancora in chiaro, un'altra chiamata di
    // [protetto] o [protezione] può aver cancellato il file `.nuova`: si
    // scrive di nuovo la protezione, ora che il database è cifrato.
    salvaProtezione(voce, p);
    _sistemaProtezione(voce);
    _eliminaBackup(voce);
    return chiave;
  }

  /// Cambia la password di [voce]: si cifra di nuovo solo la chiave dei
  /// dati, database e backup restano come sono.
  Future<void> cambiaPassword(
    VoceBudget voce,
    String vecchia,
    String nuova,
  ) async {
    final p = protezione(voce);
    if (p == null) throw StateError('Il budget non ha una password.');
    final chiave = await p.sblocca(vecchia);
    salvaProtezione(voce, await p.conPassword(chiave, nuova));
  }

  /// Toglie la password a [voce], aperto in [db]: il database torna in
  /// chiaro. I backup cifrati si eliminano (senza la chiave non si
  /// aprirebbero più). Finché non è finito resta una copia cifrata, da cui
  /// [apri] riparte se l'app si chiude a metà.
  Future<void> togliPassword(
    VoceBudget voce,
    DatabaseDuckySaving db,
    String password,
  ) async {
    await sblocca(voce, password);
    final copia = _copiaCifrata(voce);
    // Nessuna modifica deve entrare tra la copia e la decifratura.
    await db.exclusively(() async {
      await db.customStatement('PRAGMA journal_mode = DELETE');
      final temporaneo = File('${copia.path}.tmp');
      if (temporaneo.existsSync()) temporaneo.deleteSync();
      await _vacuumInto(db, temporaneo, copia);
      // Sul disco prima di toccare il database, anche se manca la corrente.
      copia.openSync(mode: FileMode.append)
        ..flushSync()
        ..closeSync();
      await db.customStatement("PRAGMA rekey = ''");
    });
    copia.deleteSync();
    _sistemaProtezione(voce);
    _eliminaBackup(voce);
  }

  void _eliminaBackup(VoceBudget voce) {
    final backup = _cartellaBackup(voce);
    if (backup.existsSync()) backup.deleteSync(recursive: true);
  }

  /// Ricorda [voce] come l'ultimo budget aperto.
  Future<void> segnaAperto(VoceBudget voce) async {
    _carica();
    if (_ultimo == voce.id) return;
    _ultimo = voce.id;
    _salva();
  }

  /// Aggiunge un budget vuoto; il suo file si crea alla prima apertura.
  Future<VoceBudget> crea(String nome) async {
    _carica();
    nome = _controllaNome(nome);
    final id = _uuid.v4();
    final voce = VoceBudget(id: id, nome: nome, file: 'duckysaving-$id');
    _voci!.add(voce);
    _ordina();
    _salva();
    return voce;
  }

  Future<VoceBudget> rinomina(VoceBudget voce, String nome) async {
    _carica();
    nome = _controllaNome(nome, tranne: voce.id);
    final i = _voci!.indexWhere((v) => v.id == voce.id);
    if (i < 0) throw StateError('Budget sconosciuto: ${voce.nome}');
    final nuova = _voci![i].conNome(nome);
    _voci![i] = nuova;
    _ordina();
    _salva();
    return nuova;
  }

  /// Come è condiviso [voce], che non deve essere aperto: apre il suo
  /// database il tempo di leggerlo. Per un budget protetto serve la chiave
  /// dei dati [chiave].
  Future<InfoSinc> condivisione(VoceBudget voce, {List<int>? chiave}) async {
    // Un budget mai aperto non ha ancora un file, e non va creato qui.
    if (!File('${cartella.path}/${voce.file}.sqlite').existsSync()) {
      return const InfoSinc(attiva: false);
    }
    final db = await apriConChiave(voce, chiave);
    try {
      return await RegistroSinc(db).info();
    } finally {
      await db.close();
    }
  }

  /// Nomi degli altri budget di questo dispositivo, senza password, che
  /// usano il budget condiviso [budgetId]: eliminandolo dalla cartella lo
  /// perderebbero anche loro. Del budget aperto [aperto] si legge
  /// [dbAperto].
  Future<List<String>> altriSulCondiviso(
    VoceBudget voce,
    String budgetId, {
    VoceBudget? aperto,
    DatabaseDuckySaving? dbAperto,
  }) async {
    final nomi = <String>[];
    for (final v in await elenco()) {
      if (v.id == voce.id || protetto(v)) continue;
      try {
        final info = v.id == aperto?.id && dbAperto != null
            ? await RegistroSinc(dbAperto).info()
            : await condivisione(v);
        if (info.attiva && info.budgetId == budgetId) nomi.add(v.nome);
      } catch (e) {
        debugPrint('Condivisione di "${v.nome}" non leggibile: $e');
      }
    }
    return nomi;
  }

  /// Cerca su questo dispositivo il budget condiviso [budgetId] e, se c'è,
  /// lo ricollega alla cartella [percorso]; `null` se non c'è. Tra più copie
  /// vince quella aperta ([aperto], col suo database [dbAperto]). Per un
  /// budget protetto serve la chiave dei dati [chiave].
  Future<VoceBudget?> riprendiCondiviso(
    String budgetId,
    String percorso, {
    List<int>? chiave,
    VoceBudget? aperto,
    DatabaseDuckySaving? dbAperto,
  }) async {
    final voci = [
      ?aperto,
      for (final v in await elenco())
        if (v.id != aperto?.id) v,
    ];
    for (final voce in voci) {
      if (protetto(voce) != (chiave != null)) continue;
      final giaAperto = voce.id == aperto?.id ? dbAperto : null;
      // Un budget mai aperto non ha ancora un file, e non va creato qui.
      if (giaAperto == null &&
          !File('${cartella.path}/${voce.file}.sqlite').existsSync()) {
        continue;
      }
      DatabaseDuckySaving? db;
      try {
        db = giaAperto ?? await apriConChiave(voce, chiave);
        final registro = RegistroSinc(db);
        if ((await registro.info()).budgetId != budgetId) continue;
        await registro.attiva(percorso, budgetId: budgetId);
        return voce;
      } catch (_) {
        // Un'altra password o un database rovinato: non è questo.
        continue;
      } finally {
        if (giaAperto == null) await db?.close();
      }
    }
    return null;
  }

  /// Toglie [voce] dall'indice e ne elimina il file. Il database deve essere
  /// già chiuso; l'ultimo budget rimasto non si può eliminare.
  Future<void> elimina(VoceBudget voce) async {
    _carica();
    if (_voci!.length <= 1) {
      throw StateError('Non si può eliminare l\'unico budget.');
    }
    _voci!.removeWhere((v) => v.id == voce.id);
    if (_ultimo == voce.id) _ultimo = _voci!.first.id;
    _salva();
    // Oltre al database, i file che SQLite tiene accanto.
    for (final suffisso in [
      '',
      '-wal',
      '-shm',
      '-journal',
      '-cifrato',
      '-cifrato.tmp',
      '-ripristino',
    ]) {
      final f = File('${cartella.path}/${voce.file}.sqlite$suffisso');
      if (f.existsSync()) f.deleteSync();
    }
    for (final suffisso in ['', '.nuova', '.tmp', '.nuova.tmp']) {
      final f = _fileProtezione(voce, suffisso);
      if (f.existsSync()) f.deleteSync();
    }
    final promemoria = _filePromemoria(voce);
    if (promemoria.existsSync()) promemoria.deleteSync();
    _eliminaBackup(voce);
  }

  File _filePromemoria(VoceBudget voce) =>
      File('${cartella.path}/${voce.file}.promemoria');

  /// Mese (`aaaamm`) per cui il promemoria di fine mese di [voce] è chiuso.
  int? promemoriaChiuso(VoceBudget voce) {
    try {
      return int.tryParse(_filePromemoria(voce).readAsStringSync());
    } on FileSystemException {
      return null;
    }
  }

  void chiudiPromemoria(VoceBudget voce, int mese) {
    try {
      _filePromemoria(voce).writeAsStringSync('$mese');
    } on FileSystemException catch (e) {
      // Resta chiuso fino alla chiusura dell'app.
      annotaErrore(cartella, 'Promemoria non salvato', e);
    }
  }

  // -------------------------------------------------------------------
  // Backup

  /// Quanti backup giornalieri si tengono per budget.
  static const backupDaTenere = 14;

  Directory _cartellaBackup(VoceBudget voce) =>
      Directory('${cartella.path}/backup/${voce.file}');

  static String _nomeBackup(DateTime giorno) => '${testoGiorno(giorno)}.sqlite';

  /// I backup in corso, per budget.
  final _backupInCorso = <String, Future<File?>>{};

  /// Copia [db] (il database di [voce]) nella cartella dei backup, se oggi
  /// non è già stato fatto, e toglie i backup oltre gli ultimi
  /// [backupDaTenere]. Restituisce il file creato, o `null`.
  ///
  /// Se per [voce] un backup è già in corso (all'avvio e al ritorno in primo
  /// piano possono partire insieme) restituisce quello: due insieme si
  /// pesterebbero il file temporaneo. Un errore finisce in `errori.log`.
  Future<File?> backup(
    VoceBudget voce,
    DatabaseDuckySaving db, {
    DateTime? oggi,
  }) => _backupInCorso[voce.id] ??= _copia(voce, db, oggi)
      .onError<Object>((e, s) {
        annotaErrore(cartella, 'Backup di "${voce.nome}" non riuscito', e);
        Error.throwWithStackTrace(e, s);
      })
      .whenComplete(() {
        _backupInCorso.remove(voce.id);
      });

  Future<File?> _copia(
    VoceBudget voce,
    DatabaseDuckySaving db,
    DateTime? oggi,
  ) async {
    final giorno = oggi ?? DateTime.now();
    final cartellaBackup = _cartellaBackup(voce);
    final file = File('${cartellaBackup.path}/${_nomeBackup(giorno)}');
    if (file.existsSync()) return null;
    cartellaBackup.createSync(recursive: true);
    // Copia coerente del database aperto, scritta prima in un file a parte.
    final temporaneo = File('${file.path}.tmp');
    if (temporaneo.existsSync()) temporaneo.deleteSync();
    await _vacuumInto(db, temporaneo, file);
    final vecchi = _fileBackup(voce);
    for (final f in vecchi.skip(backupDaTenere)) {
      f.deleteSync();
    }
    return file;
  }

  /// Copia [db] in [file] passando da [temporaneo]. Se non riesce, la copia
  /// a metà si toglie: occupa spazio, magari proprio quello che manca.
  static Future<void> _vacuumInto(
    DatabaseDuckySaving db,
    File temporaneo,
    File file,
  ) async {
    try {
      await db.customStatement('VACUUM INTO ?', [temporaneo.path]);
      temporaneo.renameSync(file.path);
    } catch (_) {
      if (temporaneo.existsSync()) temporaneo.deleteSync();
      rethrow;
    }
  }

  /// File dei backup di [voce], dal più recente.
  List<File> _fileBackup(VoceBudget voce) {
    final d = _cartellaBackup(voce);
    if (!d.existsSync()) return [];
    final schema = RegExp(r'^\d{4}-\d{2}-\d{2}\.sqlite$');
    return [
      for (final f in d.listSync())
        if (f is File && schema.hasMatch(f.uri.pathSegments.last)) f,
    ]..sort(
      (a, b) => b.uri.pathSegments.last.compareTo(a.uri.pathSegments.last),
    );
  }

  /// Giorni dei backup di [voce], dal più recente.
  Future<List<DateTime>> backupDisponibili(VoceBudget voce) async => [
    for (final f in _fileBackup(voce))
      DateTime.parse(f.uri.pathSegments.last.substring(0, 10)),
  ];

  /// Apre il backup di [voce] del [giorno] come un budget nuovo, accanto
  /// agli altri: il budget di partenza non cambia. Il budget nuovo non è
  /// sincronizzato, così non si mescola con quello nella cartella condivisa.
  /// Per un budget protetto serve la chiave dei dati [chiave]: il backup
  /// resta cifrato e il budget nuovo ha la stessa password di [voce].
  Future<VoceBudget> ripristinaBackup(
    VoceBudget voce,
    DateTime giorno, {
    List<int>? chiave,
  }) async {
    final sorgente = File(
      '${_cartellaBackup(voce).path}/${_nomeBackup(giorno)}',
    );
    if (!sorgente.existsSync()) {
      throw StateError('Backup non trovato: ${sorgente.path}');
    }
    // Prima di creare la voce: un errore qui non lascia un budget orfano.
    final p = protezione(voce);
    final cifrato = p != null && _inChiaro(sorgente) == false;
    if (cifrato && chiave == null) {
      throw StateError('Serve la password per aprire questo backup.');
    }
    _carica();
    final data = dataCompleta(giorno);
    var nome = lCorrente.nomeBackupDel(voce.nome, data);
    for (
      var n = 2;
      _voci!.any((v) => v.nome.toLowerCase() == nome.toLowerCase());
      n++
    ) {
      nome = lCorrente.nomeBackupDelN(voce.nome, data, n);
    }
    final nuova = await crea(nome);
    try {
      sorgente.copySync('${cartella.path}/${nuova.file}.sqlite');
      String? chiaveDb;
      if (cifrato) {
        salvaProtezione(nuova, p);
        chiaveDb = await chiaveDatabase(chiave!);
      }
      final db = apriDatabase(nuova.file, chiaveDb);
      try {
        for (final tabella in ['sinc_info', 'sinc_registro', 'sinc_letti']) {
          final c = await db
              .customSelect(
                "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
                variables: [Variable.withString(tabella)],
              )
              .get();
          if (c.isNotEmpty) await db.customStatement('DELETE FROM $tabella');
        }
      } finally {
        await db.close();
      }
    } catch (_) {
      // Qualunque errore (anche una versione più recente, che col database
      // in un isolate può arrivare avvolta in un altro errore): non resta un
      // budget a metà. Il file del backup non è stato toccato.
      await elimina(nuova);
      rethrow;
    }
    return nuova;
  }

  // -------------------------------------------------------------------
  // Copie salvate a mano

  Directory _cartellaCopie(VoceBudget voce) =>
      Directory('${_cartellaBackup(voce).path}/copie');

  static String _nomeCopia(DateTime ora) =>
      '${ora.year.toString().padLeft(4, '0')}-'
      '${ora.month.toString().padLeft(2, '0')}-'
      '${ora.day.toString().padLeft(2, '0')}_'
      '${ora.hour.toString().padLeft(2, '0')}-'
      '${ora.minute.toString().padLeft(2, '0')}-'
      '${ora.second.toString().padLeft(2, '0')}.sqlite';

  static final _schemaCopia = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})_(\d{2})-(\d{2})-(\d{2})\.sqlite$',
  );

  /// Salva subito una copia di [db] (il database di [voce]). Le copie
  /// salvate a mano restano finché non si eliminano, a differenza dei
  /// backup giornalieri. Restituisce il momento della copia.
  Future<DateTime> salvaCopia(
    VoceBudget voce,
    DatabaseDuckySaving db, {
    DateTime? ora,
  }) async {
    var momento = ora ?? DateTime.now();
    momento = DateTime(
      momento.year,
      momento.month,
      momento.day,
      momento.hour,
      momento.minute,
      momento.second,
    );
    final cartellaCopie = _cartellaCopie(voce)..createSync(recursive: true);
    var file = File('${cartellaCopie.path}/${_nomeCopia(momento)}');
    // Due copie nello stesso secondo: la seconda va al secondo dopo.
    while (file.existsSync()) {
      momento = momento.add(const Duration(seconds: 1));
      file = File('${cartellaCopie.path}/${_nomeCopia(momento)}');
    }
    final temporaneo = File('${file.path}.tmp');
    if (temporaneo.existsSync()) temporaneo.deleteSync();
    await _vacuumInto(db, temporaneo, file);
    return momento;
  }

  /// Momenti delle copie salvate di [voce], dalla più recente.
  Future<List<DateTime>> copie(VoceBudget voce) async {
    final d = _cartellaCopie(voce);
    if (!d.existsSync()) return [];
    final risultato = <DateTime>[];
    for (final f in d.listSync()) {
      if (f is! File) continue;
      final m = _schemaCopia.firstMatch(f.uri.pathSegments.last);
      if (m == null) continue;
      final n = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
      risultato.add(DateTime(n[0], n[1], n[2], n[3], n[4], n[5]));
    }
    return risultato..sort((a, b) => b.compareTo(a));
  }

  /// Elimina la copia di [voce] salvata in quel [momento].
  Future<void> eliminaCopia(VoceBudget voce, DateTime momento) async {
    final f = File('${_cartellaCopie(voce).path}/${_nomeCopia(momento)}');
    if (f.existsSync()) f.deleteSync();
  }

  /// Riporta [db], il database aperto di [voce], com'era nella copia del
  /// [momento]. Prima salva una copia dello stato attuale, così anche il
  /// ripristino si può disfare; restituisce il momento di quella copia.
  ///
  /// Il database resta aperto: le righe cambiano tabella per tabella
  /// (eliminate quelle che nella copia non ci sono, scritte le altre).
  /// Se il budget è condiviso, i cambiamenti passano agli altri
  /// dispositivi come ogni modifica. Il ripristino non si annulla con
  /// Ctrl+Z: si torna indietro dalla copia fatta prima.
  /// Per un budget protetto serve la chiave dei dati [chiave].
  Future<DateTime> ripristinaCopia(
    VoceBudget voce,
    DatabaseDuckySaving db,
    DateTime momento, {
    List<int>? chiave,
  }) async {
    final sorgente = File(
      '${_cartellaCopie(voce).path}/${_nomeCopia(momento)}',
    );
    if (!sorgente.existsSync()) {
      throw StateError('Copia non trovata: ${sorgente.path}');
    }
    final prima = await salvaCopia(voce, db);
    // La copia si apre da un file a parte: aprendola, Drift la porta allo
    // schema di oggi, e la copia salvata deve restare com'è.
    final nomeLettura = '${voce.file}.ripristino';
    final lettura = File('${cartella.path}/$nomeLettura.sqlite');
    if (lettura.existsSync()) lettura.deleteSync();
    sorgente.copySync(lettura.path);
    String? chiaveDb;
    if (_inChiaro(lettura) == false) {
      if (chiave == null) {
        lettura.deleteSync();
        throw StateError('Serve la password per aprire questa copia.');
      }
      chiaveDb = await chiaveDatabase(chiave);
    }
    final copia = apriDatabase(nomeLettura, chiaveDb);
    final righe = <String, List<Map<String, Object?>>>{};
    try {
      for (final t in db.allTables) {
        final r = await copia
            .customSelect('SELECT * FROM ${t.actualTableName}')
            .get();
        righe[t.actualTableName] = [for (final x in r) x.data];
      }
    } on BudgetDaVersionePiuNuova {
      // Copia di una versione più recente: non si ripristina, e la copia di
      // sicurezza appena fatta non serve (il budget non è cambiato).
      await eliminaCopia(voce, prima);
      rethrow;
    } finally {
      await copia.close();
      for (final suffisso in ['', '-wal', '-shm', '-journal']) {
        final f = File('${lettura.path}$suffisso');
        if (f.existsSync()) f.deleteSync();
      }
      // Una copia di prima dello schema 20 migra all'apertura e lascia la
      // sua copia di sicurezza, che nessuno cancellerebbe più.
      final backup = Directory('${cartella.path}/backup/$nomeLettura');
      if (backup.existsSync()) backup.deleteSync(recursive: true);
    }
    await db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await db.annulla.senzaRegistrare(
        () => db.transaction(() async {
          for (final t in db.allTables) {
            final nome = t.actualTableName;
            final colonne = [for (final c in t.$columns) c.name];
            final chiavi = [for (final c in t.$primaryKey) c.name];
            final daCopia = righe[nome]!;
            if (chiavi.isEmpty) {
              await db.customStatement('DELETE FROM $nome');
            } else {
              String chiaveDi(Map<String, Object?> r) =>
                  [for (final c in chiavi) '${r[c]}'].join('\u0000');
              final tenute = {for (final r in daCopia) chiaveDi(r)};
              final attuali = await db
                  .customSelect('SELECT ${chiavi.join(', ')} FROM $nome')
                  .get();
              final dove = chiavi.map((c) => '$c = ?').join(' AND ');
              for (final r in attuali) {
                if (tenute.contains(chiaveDi(r.data))) continue;
                await db.customStatement('DELETE FROM $nome WHERE $dove', [
                  for (final c in chiavi) r.data[c],
                ]);
              }
            }
            final altre = [
              for (final c in colonne)
                if (!chiavi.contains(c)) c,
            ];
            final aggiorna = chiavi.isEmpty
                ? ''
                : altre.isEmpty
                ? ' ON CONFLICT (${chiavi.join(', ')}) DO NOTHING'
                : ' ON CONFLICT (${chiavi.join(', ')}) DO UPDATE SET '
                      '${altre.map((c) => '$c = excluded.$c').join(', ')}';
            final segnaposto = List.filled(colonne.length, '?').join(', ');
            for (final r in daCopia) {
              await db.customStatement(
                'INSERT INTO $nome (${colonne.join(', ')}) '
                'VALUES ($segnaposto)$aggiorna',
                [for (final c in colonne) r[c]],
              );
            }
          }
        }),
      );
    } finally {
      await db.customStatement('PRAGMA foreign_keys = ON');
    }
    await db.annulla.dimentica();
    db.notifyUpdates({for (final t in db.allTables) TableUpdate.onTable(t)});
    return prima;
  }

  /// Vero se il file del database comincia con l'intestazione di SQLite in
  /// chiaro, falso se è cifrato, `null` se non c'è ancora (budget nuovo).
  static bool? _inChiaro(File f) {
    if (!f.existsSync() || f.lengthSync() < 16) return null;
    final r = f.openSync();
    try {
      return String.fromCharCodes(r.readSync(15)) == 'SQLite format 3';
    } finally {
      r.closeSync();
    }
  }

  String _controllaNome(String nome, {String? tranne}) {
    nome = nome.trim();
    if (nome.isEmpty) {
      throw NomeBudgetNonValido('${lCorrente.scriviNome}.');
    }
    final doppio = _voci!.any(
      (v) => v.id != tranne && v.nome.toLowerCase() == nome.toLowerCase(),
    );
    if (doppio) {
      throw NomeBudgetNonValido(lCorrente.errNomeBudgetDoppio);
    }
    return nome;
  }

  void _ordina() => _voci!.sort(
    (a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()),
  );

  void _carica() {
    if (_voci != null) return;
    if (_indice.existsSync()) {
      try {
        final json =
            jsonDecode(_indice.readAsStringSync()) as Map<String, Object?>;
        final voci = [
          for (final v in json['budget'] as List<Object?>)
            if (v case {
              'id': final String id,
              'nome': final String nome,
              'file': final String file,
            })
              VoceBudget(id: id, nome: nome, file: file),
        ];
        if (voci.isNotEmpty) {
          _voci = voci;
          _ultimo = json['ultimo'] as String?;
          _ordina();
          return;
        }
      } catch (_) {
        // Indice illeggibile: si ricostruisce dai file presenti, così nessun
        // budget va perso (al più si perdono i nomi).
      }
    }
    _voci = _dalleCartella();
    _ultimo = _voci!.first.id;
    _ordina();
    _salva();
  }

  /// Budget trovati tra i file della cartella; c'è sempre almeno il primo,
  /// che esista già o no.
  List<VoceBudget> _dalleCartella() {
    final voci = [
      VoceBudget(
        id: filePrimoBudget,
        nome: nomePrimoBudget,
        file: filePrimoBudget,
      ),
    ];
    final schema = RegExp(r'^duckysaving-([0-9a-f-]{36})\.sqlite$');
    if (cartella.existsSync()) {
      for (final f in cartella.listSync()) {
        final nome = f.uri.pathSegments.last;
        final trovato = schema.firstMatch(nome);
        if (trovato == null) continue;
        voci.add(
          VoceBudget(
            id: trovato.group(1)!,
            nome: 'Budget ${voci.length + 1}',
            file: 'duckysaving-${trovato.group(1)}',
          ),
        );
      }
    }
    return voci;
  }

  /// Scrive l'indice in un file temporaneo e poi lo sostituisce, così
  /// un'interruzione a metà non lo lascia rovinato.
  void _salva() {
    cartella.createSync(recursive: true);
    final temporaneo = File('${_indice.path}.tmp');
    temporaneo.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'versione': 1,
        'ultimo': _ultimo,
        'budget': [for (final v in _voci!) v._json()],
      }),
      flush: true,
    );
    temporaneo.renameSync(_indice.path);
  }
}
