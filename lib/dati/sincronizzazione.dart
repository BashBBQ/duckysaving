// SPDX-License-Identifier: GPL-3.0-or-later
/// Sincronizzazione di un budget tra più dispositivi (DECISIONI.md, voce 3).
///
/// Non si copia il database: ogni dispositivo tiene un **registro delle
/// modifiche** e lo scrive in una cartella condivisa, un file per
/// dispositivo. Gli altri leggono quei file e applicano le modifiche che
/// non hanno ancora.
///
/// - **Registro locale.** I trigger di SQLite annotano in `sinc_registro`
///   ogni riga inserita, ogni campo cambiato e ogni riga eliminata, con l'ora
///   (millisecondi) e l'id del dispositivo. Così nessun metodo del database
///   deve ricordarsi di farlo.
/// - **Unione campo per campo.** Se lo stesso campo è cambiato su due
///   dispositivi vince la modifica più recente (a parità d'ora, l'id del
///   dispositivo più grande). Campi diversi della stessa riga si uniscono.
/// - **Eliminazioni.** Una riga eliminata resta eliminata: le modifiche
///   arrivate dopo da un altro dispositivo non la fanno ricomparire. Fanno
///   eccezione le assegnazioni, la cui chiave (categoria e mese) si riusa:
///   lì vale l'ordine di tempo.
/// - **Cartella.** In `<cartella>/<id budget>/` ci sono `budget.json` (nome
///   del budget), `<dispositivo>.jsonl` (il registro di quel dispositivo,
///   una modifica per riga) e `<dispositivo>.json` (nome del dispositivo e
///   ora dell'ultima scrittura). Ogni file è scritto da un solo dispositivo,
///   quindi Dropbox non crea mai copie in conflitto.
/// - **Segmenti.** Dropbox ricarica un file intero a ogni aggiunta: oltre
///   [RegistroSinc.sogliaSegmento] il registro continua in
///   `<dispositivo>.<n>.jsonl`, dove n è il numero dell'ultima modifica dei
///   file prima, che non cambiano più (DECISIONI.md, voce 78).
/// - **Primo collegamento.** Quando si attiva la sincronizzazione su un
///   budget che ha già dati, nel registro finisce una copia di tutte le righe:
///   un dispositivo nuovo ricostruisce il budget leggendo i registri.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart'
    show ChangeNotifier, debugPrint, visibleForTesting;
import 'package:uuid/uuid.dart';

import '../core/ricorrenza.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'cartelle_budget.dart';
import 'dropbox.dart' show ErroreDropbox;
import 'database.dart';
import 'protezione.dart';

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

/// Un budget trovato nella cartella condivisa.
class BudgetCondiviso {
  const BudgetCondiviso({
    required this.id,
    required this.nome,
    this.protezione,
    this.aggiornato,
  });

  /// Id di sincronizzazione (nome della sottocartella).
  final String id;

  /// Nome del budget; per un budget protetto è nascosto finché non si
  /// scrive la password.
  final String nome;

  /// Per un budget protetto da password, la chiave dei dati cifrata.
  final ProtezioneBudget? protezione;

  /// Ultima volta che un dispositivo ha scritto nella cartella del budget;
  /// `null` se non si sa (per esempio un budget protetto, i cui file sono
  /// cifrati).
  final DateTime? aggiornato;

  bool get protetto => protezione != null;
}

/// Il testo da mostrare per un guasto della sincronizzazione, nella lingua
/// corrente: niente `SocketException: …` grezzi nell'interfaccia.
String testoErroreSinc(Object e) {
  final l = lCorrente;
  return switch (e) {
    BudgetSostituito() => e.testo(l),
    BudgetNonTrovato() => e.testo(l),
    ErroreDropbox() => e.messaggio,
    SocketException() ||
    TimeoutException() ||
    HttpException() ||
    HandshakeException() ||
    TlsException() => l.sncErroreRete,
    FileSystemException() => l.sncErroreCartella,
    _ => l.sncErroreImprevisto('$e'),
  };
}

/// Il budget condiviso è stato sostituito da un altro (password aggiunta o
/// tolta su un altro dispositivo): questa cartella non va più usata.
class BudgetSostituito implements Exception {
  const BudgetSostituito({this.eliminato = false});

  /// Vero se il budget è stato eliminato dalla cartella, senza un
  /// sostituto da riaprire.
  final bool eliminato;

  /// Il testo per l'utente, nella lingua di [l].
  String testo(AppLocalizations l) =>
      eliminato ? l.sncBudgetEliminatoDaAltro : l.sncBudgetSostituito;

  @override
  String toString() => testo(lCorrente);
}

/// Il budget da eliminare non si trova nella cartella condivisa.
class BudgetNonTrovato implements Exception {
  const BudgetNonTrovato();

  /// Il testo per l'utente, nella lingua di [l].
  String testo(AppLocalizations l) => l.sncBudgetNonTrovato;

  @override
  String toString() => testo(lCorrente);
}

/// Un altro dispositivo che scrive nella cartella dello stesso budget.
class AltroDispositivo {
  const AltroDispositivo({
    required this.id,
    required this.nome,
    this.aggiornato,
  });

  final String id;
  final String nome;

  /// Ultima volta che ha scritto il suo registro.
  final DateTime? aggiornato;
}

/// Come stanno le cose per il budget aperto.
class InfoSinc {
  const InfoSinc({
    required this.attiva,
    this.cartella,
    this.budgetId,
    this.dispositivo,
  });

  final bool attiva;

  /// Percorso della cartella condivisa.
  final String? cartella;

  /// Id del budget nella cartella condivisa.
  final String? budgetId;

  /// Id di questo dispositivo per questo budget.
  final String? dispositivo;
}

/// Esito di un giro di sincronizzazione.
class EsitoSinc {
  const EsitoSinc({required this.ricevute, required this.inviate});

  /// Modifiche di altri dispositivi applicate.
  final int ricevute;

  /// Modifiche di questo dispositivo scritte nella cartella.
  final int inviate;
}

/// Nel campo `colonna` del registro segna una riga intera rimessa dopo la sua
/// eliminazione da un dispositivo che la conosceva («Annulla», ripristino di
/// una copia). Le versioni precedenti dell'app la ignorano.
const _rinata = '*rinata';

/// Condizione SQL: l'eliminazione `e` non è superata da una riga rimessa dopo.
const _nonSuperata =
    'e.colonna IS NULL AND e.valore IS NULL AND NOT EXISTS ('
    'SELECT 1 FROM sinc_registro AS r WHERE r.tabella = e.tabella '
    "AND r.chiave = e.chiave AND r.colonna = '$_rinata' AND (r.ora > e.ora "
    'OR (r.ora = e.ora AND r.dispositivo > e.dispositivo)))';

/// Una modifica del registro.
class _Modifica {
  _Modifica({
    required this.dispositivo,
    required this.numero,
    required this.ora,
    required this.tabella,
    required this.chiave,
    required this.colonna,
    required this.valore,
  });

  final String dispositivo;

  /// Numero progressivo nel registro del dispositivo che l'ha fatta.
  final int numero;
  final int ora;
  final String tabella;

  /// Chiave primaria della riga, come oggetto JSON (testo).
  final String chiave;

  /// Colonna cambiata; `null` per una riga intera o un'eliminazione.
  final String? colonna;

  /// JSON del valore: per una riga l'oggetto con tutte le colonne, per un
  /// campo il valore, per un'eliminazione `null`.
  final String? valore;

  bool get eliminazione => colonna == null && valore == null;
  bool get rinata => colonna == _rinata && valore != null;
  bool get riga => (colonna == null || rinata) && valore != null;

  Map<String, Object?> json() => {
    'n': numero,
    'ora': ora,
    't': tabella,
    'k': jsonDecode(chiave),
    if (colonna != null) 'c': colonna,
    if (valore != null) 'v': jsonDecode(valore!),
  };

  static _Modifica? daJson(String dispositivo, String riga) {
    try {
      final j = jsonDecode(riga);
      if (j case {
        'n': final int n,
        'ora': final int ora,
        't': final String t,
        'k': final Map<String, Object?> k,
      }) {
        return _Modifica(
          dispositivo: dispositivo,
          numero: n,
          ora: ora,
          tabella: t,
          chiave: jsonEncode(k),
          colonna: j['c'] as String?,
          valore: j.containsKey('v') ? jsonEncode(j['v']) : null,
        );
      }
    } catch (_) {
      // Riga scritta a metà (il client di Dropbox sta ancora scaricando):
      // si rilegge al giro dopo.
    }
    return null;
  }
}

/// Registro delle modifiche e unione con gli altri dispositivi per un
/// database.
class RegistroSinc {
  RegistroSinc(this.db);

  final DatabaseDuckySaving db;

  static const _uuid = Uuid();

  /// Tabelle la cui chiave si riusa dopo un'eliminazione.
  static const _chiaviRiusate = {'assegnazioni'};

  /// Ora della modifica, in millisecondi: quella del computer, ma sempre
  /// dopo ogni modifica già nel registro, anche di altri dispositivi
  /// (orologio logico). Così una modifica fatta dopo averne vista un'altra
  /// vince su quella anche se l'orologio di chi l'ha fatta è indietro.
  static const _oraSql =
      "max(CAST(round((julianday('now') - 2440587.5) * 86400000) AS INTEGER), "
      '(SELECT coalesce(max(ora), 0) + 1 FROM sinc_registro))';

  static const _dispositivoSql =
      "(SELECT valore FROM sinc_info WHERE chiave = 'dispositivo')";

  // -------------------------------------------------------------------
  // Tabelle e trigger

  Future<void> _creaTabelle() async {
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS sinc_info (
        chiave TEXT NOT NULL PRIMARY KEY,
        valore TEXT
      )''');
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS sinc_registro (
        n INTEGER PRIMARY KEY AUTOINCREMENT,
        dispositivo TEXT NOT NULL,
        numero INTEGER,
        ora INTEGER NOT NULL,
        tabella TEXT NOT NULL,
        chiave TEXT NOT NULL,
        colonna TEXT,
        valore TEXT
      )''');
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS sinc_registro_riga '
      'ON sinc_registro (tabella, chiave)',
    );
    await db.customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS sinc_registro_origine '
      'ON sinc_registro (dispositivo, numero)',
    );
    // Fino a quale numero è stato letto il registro di ogni altro
    // dispositivo.
    await db.customStatement('''
      CREATE TABLE IF NOT EXISTS sinc_letti (
        dispositivo TEXT NOT NULL PRIMARY KEY,
        ultimo INTEGER NOT NULL
      )''');
  }

  Future<bool> _esisteTabella(String nome) async {
    final r = await db
        .customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
          variables: [Variable.withString(nome)],
        )
        .get();
    return r.isNotEmpty;
  }

  /// Ricrea i trigger di tutte le tabelle del budget. Si chiama a ogni
  /// avvio della sincronizzazione, così seguono anche colonne aggiunte da
  /// una migrazione dello schema.
  Future<void> _creaTrigger() async {
    // Per trovare subito l'ora più recente (orologio logico).
    await db.customStatement(
      'CREATE INDEX IF NOT EXISTS sinc_registro_ora ON sinc_registro (ora)',
    );
    const attivo =
        "$_dispositivoSql IS NOT NULL AND "
        "(SELECT valore FROM sinc_info WHERE chiave = 'applica') IS NULL";
    for (final t in db.allTables) {
      final nome = t.actualTableName;
      final colonne = [for (final c in t.$columns) c.name];
      final chiavi = [for (final c in t.$primaryKey) c.name];
      String oggetto(String riga, List<String> nomi) =>
          'json_object(${nomi.map((c) => "'$c', $riga.$c").join(', ')})';
      String inserisci(String chiave, String colonna, String valore) =>
          'INSERT INTO sinc_registro '
          '(dispositivo, ora, tabella, chiave, colonna, valore) '
          "SELECT $_dispositivoSql, $_oraSql, '$nome', $chiave, $colonna, "
          '$valore';
      final stessaChiave = chiavi.map((c) => 'OLD.$c IS NEW.$c').join(' AND ');
      for (final tipo in ['ins', 'upd', 'del']) {
        await db.customStatement('DROP TRIGGER IF EXISTS sinc_${nome}_$tipo');
      }
      // Una riga inserita da chi ne ha già nel registro l'eliminazione è
      // rimessa di proposito. Le chiavi riusate seguono già l'ordine di tempo.
      final rinascita = _chiaviRiusate.contains(nome)
          ? 'NULL'
          : "CASE WHEN EXISTS (SELECT 1 FROM sinc_registro "
                "WHERE tabella = '$nome' "
                'AND chiave = ${oggetto('NEW', chiavi)} '
                "AND colonna IS NULL AND valore IS NULL) THEN '$_rinata' END";
      await db.customStatement('''
        CREATE TRIGGER sinc_${nome}_ins AFTER INSERT ON $nome WHEN $attivo
        BEGIN
          ${inserisci(oggetto('NEW', chiavi), rinascita, oggetto('NEW', colonne))};
        END''');
      await db.customStatement('''
        CREATE TRIGGER sinc_${nome}_del AFTER DELETE ON $nome WHEN $attivo
        BEGIN
          ${inserisci(oggetto('OLD', chiavi), 'NULL', 'NULL')};
        END''');
      final campi = [
        for (final c in colonne)
          if (!chiavi.contains(c))
            '${inserisci(oggetto('NEW', chiavi), "'$c'", 'json_quote(NEW.$c)')} '
                'WHERE ($stessaChiave) AND OLD.$c IS NOT NEW.$c;',
      ];
      await db.customStatement('''
        CREATE TRIGGER sinc_${nome}_upd AFTER UPDATE ON $nome WHEN $attivo
        BEGIN
          ${inserisci(oggetto('OLD', chiavi), 'NULL', 'NULL')}
            WHERE NOT ($stessaChiave);
          ${inserisci(oggetto('NEW', chiavi), 'NULL', oggetto('NEW', colonne))}
            WHERE NOT ($stessaChiave);
          ${campi.join('\n')}
        END''');
    }
  }

  // -------------------------------------------------------------------
  // Stato

  Future<String?> _info(String chiave) async {
    if (!await _esisteTabella('sinc_info')) return null;
    final r = await db
        .customSelect(
          'SELECT valore FROM sinc_info WHERE chiave = ?',
          variables: [Variable.withString(chiave)],
        )
        .getSingleOrNull();
    return r?.read<String?>('valore');
  }

  Future<void> _impostaInfo(String chiave, String? valore) =>
      db.customStatement(
        'INSERT INTO sinc_info (chiave, valore) VALUES (?, ?) '
        'ON CONFLICT (chiave) DO UPDATE SET valore = excluded.valore',
        [chiave, valore],
      );

  Future<InfoSinc> info() async {
    final dispositivo = await _info('dispositivo');
    return InfoSinc(
      attiva: dispositivo != null && await _info('cartella') != null,
      cartella: await _info('cartella'),
      budgetId: await _info('budget'),
      dispositivo: dispositivo,
    );
  }

  /// Attiva la sincronizzazione nella [cartella] (percorso). Senza
  /// [budgetId] il budget viene condiviso per la prima volta: riceve un id
  /// nuovo e tutte le sue righe entrano nel registro. Con [budgetId] ci si
  /// collega a un budget già nella cartella: il database deve essere vuoto.
  Future<InfoSinc> attiva(String cartella, {String? budgetId}) async {
    await _creaTabelle();
    final giaAttivo = await _info('dispositivo');
    final budget = budgetId ?? await _info('budget') ?? _uuid.v4();
    await db.transaction(() async {
      await _impostaInfo('cartella', cartella);
      await _impostaInfo('budget', budget);
      if (giaAttivo == null) {
        await _impostaInfo('dispositivo', _uuid.v4());
        if (budgetId == null) await _copiaIniziale();
      }
    });
    await _creaTrigger();
    return info();
  }

  /// Smette di sincronizzare: il registro resta, così riattivandola nella
  /// stessa cartella si riprende da dove si era.
  Future<void> disattiva() async {
    if (!await _esisteTabella('sinc_info')) return;
    await db.customStatement("DELETE FROM sinc_info WHERE chiave = 'cartella'");
  }

  /// Ricomincia a condividere il budget come se fosse la prima volta, nella
  /// stessa cartella ma con un id nuovo: registro svuotato e tutte le righe
  /// di nuovo nel registro. Serve quando il budget riceve o perde la
  /// password, perché i file già nella cartella sono di quella vecchia.
  /// Restituisce l'id di prima, `null` se il budget non era condiviso.
  Future<String?> ricomincia() async {
    final i = await info();
    if (!i.attiva) return null;
    await db.transaction(() async {
      await db.customStatement('DELETE FROM sinc_registro');
      await db.customStatement('DELETE FROM sinc_letti');
      await db.customStatement(
        "DELETE FROM sinc_info WHERE chiave <> 'cartella'",
      );
    });
    await attiva(i.cartella!);
    return i.budgetId;
  }

  /// Toglie dalla cartella condivisa i file del budget [budget] e lascia
  /// solo `budget.json` con il segno che è stato sostituito: gli altri
  /// dispositivi smettono di usarlo e chiedono di riaprirlo. Il segno si
  /// scrive per primo, come in [eliminaCondiviso].
  static Future<void> ritira(CartellaSinc cartella, String budget) async {
    if (cartella is CartellaCifrata) cartella = cartella.interna;
    await cartella.scrivi(
      budget,
      'budget.json',
      jsonEncode({'id': budget, 'sostituito': true}),
    );
    for (final f in await cartella.elenca(budget)) {
      if (f != 'budget.json') await cartella.elimina(budget, f);
    }
  }

  /// Elimina il budget [budget] dalla cartella condivisa, senza ritorno:
  /// cancella tutti i suoi file e lascia solo un `budget.json` senza dati,
  /// perché gli altri dispositivi non lo ricarichino dalla loro copia.
  ///
  /// Il segno si scrive per primo: se la rete cade a metà, gli altri si sono
  /// già fermati e ripetendo l'operazione si cancella il resto. Lancia
  /// [BudgetNonTrovato] se nella cartella il budget non c'è (cartella
  /// spostata o non raggiungibile).
  static Future<void> eliminaCondiviso(
    CartellaSinc cartella,
    String budget,
  ) async {
    if (cartella is CartellaCifrata) cartella = cartella.interna;
    // Per lo stesso id ci possono essere due sottocartelle, col nome e
    // senza: vanno via entrambe.
    if (cartella is CartellaPerId) cartella = cartella.interna;
    final sottocartelle = [
      for (final c in await cartella.budget())
        if (idDaCartella(c) == budget) c,
    ];
    if (sottocartelle.isEmpty) throw const BudgetNonTrovato();
    for (final c in sottocartelle) {
      await cartella.scrivi(
        c,
        'budget.json',
        jsonEncode({'id': budget, 'sostituito': true, 'eliminato': true}),
      );
      for (final f in await cartella.elenca(c)) {
        if (f != 'budget.json') await cartella.elimina(c, f);
      }
    }
  }

  static Future<String?> _controllaSostituito(
    CartellaSinc cartella,
    String budget,
  ) async {
    if (cartella is CartellaCifrata) cartella = cartella.interna;
    final testo = await cartella.leggi(budget, 'budget.json');
    if (testo == null) return null;
    try {
      if (jsonDecode(testo) case final Map<String, Object?> j) {
        if (j['sostituito'] == true) {
          throw BudgetSostituito(eliminato: j['eliminato'] == true);
        }
        // Il nome del budget scritto in chiaro nella cartella.
        if (j['nome'] case final String nome) return nome;
      }
    } on FormatException {
      // File illeggibile (forse ancora in arrivo): si va avanti.
    }
    return null;
  }

  /// Prepara i trigger quando si apre un budget che si sincronizza o si è
  /// sincronizzato (il registro continua anche a sincronizzazione spenta).
  Future<void> prepara() async {
    if ((await info()).dispositivo != null) await _creaTrigger();
  }

  /// Al prossimo giro si rileggono dall'inizio le modifiche di [tabella]:
  /// serve dopo una migrazione che aggiunge una tabella, perché la versione
  /// di prima le ha saltate segnandole come lette.
  Future<void> rileggi(String tabella) async {
    if (await _esisteTabella('sinc_info')) {
      await _impostaInfo('rileggi', tabella);
    }
  }

  /// Mette nel registro tutte le righe attuali, come se fossero appena state
  /// inserite da questo dispositivo.
  Future<void> _copiaIniziale() async {
    for (final t in db.allTables) {
      final nome = t.actualTableName;
      final colonne = [for (final c in t.$columns) c.name];
      final chiavi = [for (final c in t.$primaryKey) c.name];
      String oggetto(List<String> nomi) =>
          'json_object(${nomi.map((c) => "'$c', $c").join(', ')})';
      await db.customStatement(
        'INSERT INTO sinc_registro '
        '(dispositivo, ora, tabella, chiave, colonna, valore) '
        "SELECT $_dispositivoSql, $_oraSql, '$nome', ${oggetto(chiavi)}, "
        'NULL, ${oggetto(colonne)} FROM $nome',
      );
    }
  }

  // -------------------------------------------------------------------
  // Scrittura nella cartella

  /// Byte oltre i quali il file del registro si chiude e se ne apre un altro
  /// (circa 550 modifiche).
  @visibleForTesting
  int sogliaSegmento = 256 * 1024;

  static String _nomeSegmento(String dispositivo, int inizio) =>
      inizio == 0 ? '$dispositivo.jsonl' : '$dispositivo.$inizio.jsonl';

  static final _segmento = RegExp(r'^([^.]+)\.(\d+)$');

  /// Le modifiche di questo dispositivo dopo la numero [da], fino alla [a]
  /// se c'è, una per riga.
  Future<String> _righeRegistro(String dispositivo, int da, [int? a]) async {
    final righe = await db
        .customSelect(
          'SELECT * FROM sinc_registro WHERE dispositivo = ? AND n > ? '
          '${a == null ? '' : 'AND n <= $a '}ORDER BY n',
          variables: [Variable.withString(dispositivo), Variable.withInt(da)],
        )
        .get();
    final testo = StringBuffer();
    for (final r in righe) {
      testo.writeln(jsonEncode(_daRiga(r, locale: true).json()));
    }
    return testo.toString();
  }

  /// Scrive il registro di questo dispositivo, se ci sono modifiche nuove.
  /// Restituisce quante modifiche erano ancora da scrivere.
  ///
  /// Di norma aggiunge in fondo all'ultimo segmento solo le modifiche nuove,
  /// o ne apre uno se ha superato [sogliaSegmento]. Lo riscrive tutto se
  /// manca o se non ha la dimensione lasciata l'ultima volta (cartella
  /// cambiata, file cancellato o rimesso a una versione vecchia); i segmenti
  /// chiusi si riscrivono se mancano.
  Future<int> invia(CartellaSinc cartella, {String? nomeBudget}) async {
    final i = await info();
    if (!i.attiva) return 0;
    final budget = i.budgetId!;
    // La sottocartella prende il nome condiviso, non quello (magari
    // "Casa (2)") che il budget ha su questo dispositivo.
    var nomeCondiviso = await _controllaSostituito(cartella, budget);
    final dispositivo = i.dispositivo!;
    // Il numero da cui riparte ogni segmento, dal più vecchio.
    final inizi = [
      for (final n in (await _info('segmenti') ?? '0').split(',')) int.parse(n),
    ];
    var file = _nomeSegmento(dispositivo, inizi.last);
    // Il nome si riscrive anche senza modifiche nuove: un budget rinominato
    // deve cambiare nome anche per chi lo apre da un altro dispositivo.
    final scritto = await _info('nome_scritto');
    if (nomeBudget != null && nomeBudget != scritto) {
      // Alla prima volta su questo dispositivo un nome già presente nella
      // cartella non si tocca (può essere "Casa (2)" per un doppione locale).
      final presente =
          scritto == null &&
          await cartella.leggi(budget, 'budget.json') != null;
      if (!presente) {
        await cartella.scrivi(
          budget,
          'budget.json',
          jsonEncode({'id': budget, 'nome': nomeBudget}),
        );
        nomeCondiviso = nomeBudget;
      }
      await _impostaInfo('nome_scritto', nomeBudget);
    }
    final scritte = int.tryParse(await _info('inviate') ?? '') ?? 0;
    final byteAttesi = int.tryParse(await _info('inviate_byte') ?? '');
    final ultima = await db
        .customSelect(
          'SELECT max(n) AS n FROM sinc_registro WHERE dispositivo = ?',
          variables: [Variable.withString(dispositivo)],
        )
        .getSingle();
    final fino = ultima.read<int?>('n') ?? 0;
    final byte = await cartella.dimensione(budget, file);
    final inOrdine = byte != null && byte == byteAttesi;
    if (fino == scritte && inOrdine) {
      await _allineaCartella(cartella, budget, nomeCondiviso);
      return 0;
    }
    if (inizi.length > 1) {
      final presenti = await cartella.elenca(budget);
      for (var k = 0; k < inizi.length - 1; k++) {
        final chiuso = _nomeSegmento(dispositivo, inizi[k]);
        if (presenti.contains(chiuso)) continue;
        await cartella.scrivi(
          budget,
          chiuso,
          await _righeRegistro(dispositivo, inizi[k], inizi[k + 1]),
        );
      }
    }
    if (inOrdine && byte < sogliaSegmento) {
      await cartella.aggiungi(
        budget,
        file,
        await _righeRegistro(dispositivo, scritte),
      );
    } else {
      // Il segmento nuovo si scrive prima di segnarlo: se ci si ferma in
      // mezzo, al giro dopo si riscrive con lo stesso nome.
      if (inOrdine) {
        inizi.add(scritte);
        file = _nomeSegmento(dispositivo, scritte);
      }
      await cartella.scrivi(
        budget,
        file,
        await _righeRegistro(dispositivo, inizi.last),
      );
    }
    await cartella.scrivi(
      budget,
      '$dispositivo.json',
      jsonEncode({
        'nome': _nomeDispositivo(),
        'aggiornato': DateTime.now().toUtc().toIso8601String(),
        // Questo dispositivo trova la cartella anche se ha il nome dopo l'id.
        'cartelle': versioneCartelle,
      }),
    );
    await _impostaInfo('segmenti', inizi.join(','));
    await _impostaInfo('inviate', '$fino');
    await scriviRiassunto(cartella);
    await _impostaInfo(
      'inviate_byte',
      '${await cartella.dimensione(budget, file)}',
    );
    await _allineaCartella(cartella, budget, nomeCondiviso);
    return fino - scritte;
  }

  /// La sottocartella prende il nome del budget. Mai per un budget protetto
  /// ([CartellaCifrata]): il nome finirebbe in chiaro nella cartella.
  static Future<void> _allineaCartella(
    CartellaSinc cartella,
    String budget,
    String? nomeBudget,
  ) async {
    if (nomeBudget != null && cartella is CartellaPerId) {
      await cartella.allineaNome(budget, nomeBudget);
    }
  }

  static String _nomeDispositivo() {
    try {
      return Platform.localHostname;
    } catch (_) {
      return 'Dispositivo';
    }
  }

  _Modifica _daRiga(QueryRow r, {required bool locale}) => _Modifica(
    dispositivo: r.read<String>('dispositivo'),
    numero: locale ? r.read<int>('n') : r.read<int>('numero'),
    ora: r.read<int>('ora'),
    tabella: r.read<String>('tabella'),
    chiave: r.read<String>('chiave'),
    colonna: r.read<String?>('colonna'),
    valore: r.read<String?>('valore'),
  );

  // -------------------------------------------------------------------
  // Lettura e unione

  /// Lunghezza e hash dell'ultimo testo letto e applicato per intero di ogni
  /// file: i registri si rileggono a ogni giro e decodificarli costa a ogni riga.
  final _testiLetti = <String, (int, int)>{};

  /// Legge i registri degli altri dispositivi e applica le modifiche nuove.
  /// Restituisce quante ne ha applicate.
  Future<int> ricevi(CartellaSinc cartella, {DateTime? oggi}) async {
    final i = await info();
    if (!i.attiva) return 0;
    final budget = i.budgetId!;
    await _controllaSostituito(cartella, budget);
    // Un dispositivo appena collegato parte dal riassunto più completo, se
    // c'è, e poi legge dai registri solo le modifiche successive.
    var applicate = await _caricaRiassunto(cartella, budget, i.dispositivo!);
    final daRileggere = await _info('rileggi');
    // I segmenti di ogni dispositivo, come numero da cui ripartono.
    final segmenti = <String, List<int>>{};
    for (final file in await cartella.elenca(budget)) {
      if (!file.endsWith('.jsonl')) continue;
      final nome = file.substring(0, file.length - '.jsonl'.length);
      final m = _segmento.firstMatch(nome);
      final altro = m?[1] ?? nome;
      if (altro == i.dispositivo) continue;
      (segmenti[altro] ??= []).add(m == null ? 0 : int.parse(m[2]!));
    }
    var buchi = false;
    for (final MapEntry(key: altro, value: inizi) in segmenti.entries) {
      inizi.sort();
      // Ogni segmento ha il suo numero in `sinc_letti`: se uno arriva dopo i
      // successivi si legge comunque. Quello senza inizio (o preso da un
      // riassunto) vale per tutti.
      var fino = await _letto(altro);
      for (final (k, inizio) in inizi.indexed) {
        if (fino < inizio && !buchi) {
          buchi = true;
          await _impostaInfo('buchi', '1');
        }
        final file = _nomeSegmento(altro, inizio);
        final chiave = file.substring(0, file.length - '.jsonl'.length);
        final gia = inizio == 0 ? fino : max(fino, await _letto(chiave));
        // Un segmento chiuso letto fino in fondo non cambia più.
        final chiuso = k + 1 < inizi.length && gia >= inizi[k + 1];
        if (chiuso && daRileggere == null) {
          fino = gia;
          continue;
        }
        final (:ultimo, :nuove) = await _riceviFile(
          cartella,
          budget,
          file,
          altro: altro,
          chiave: chiave,
          ultimo: gia,
          daRileggere: daRileggere,
          oggi: oggi,
        );
        fino = ultimo;
        applicate += nuove;
      }
    }
    // Manca un segmento, o è arrivato a metà: vedi [scriviRiassunto].
    if (!buchi && await _info('buchi') == '1') {
      await _impostaInfo('buchi', null);
    }
    if (daRileggere != null) {
      await db.customStatement(
        "DELETE FROM sinc_info WHERE chiave = 'rileggi'",
      );
    }
    return applicate;
  }

  Future<int> _letto(String chiave) async =>
      (await db
              .customSelect(
                'SELECT ultimo FROM sinc_letti WHERE dispositivo = ?',
                variables: [Variable.withString(chiave)],
              )
              .getSingleOrNull())
          ?.read<int>('ultimo') ??
      0;

  /// Applica le modifiche di [file], del dispositivo [altro], dopo la numero
  /// [ultimo]. Restituisce fin dove è arrivato e quante ne ha applicate.
  Future<({int ultimo, int nuove})> _riceviFile(
    CartellaSinc cartella,
    String budget,
    String file, {
    required String altro,
    required String chiave,
    required int ultimo,
    required String? daRileggere,
    required DateTime? oggi,
  }) async {
    final testo = await cartella.leggi(budget, file);
    if (testo == null) return (ultimo: ultimo, nuove: 0);
    final percorso = '$budget/$file';
    final impronta = (testo.length, testo.hashCode);
    if (daRileggere == null && _testiLetti[percorso] == impronta) {
      return (ultimo: ultimo, nuove: 0);
    }
    var completo = true; // senza righe rovinate o scritte a metà
    final nuove = <_Modifica>[];
    final righe = [
      for (final r in const LineSplitter().convert(testo))
        if (r.trim().isNotEmpty) r,
    ];
    for (final (i, riga) in righe.indexed) {
      final m = _Modifica.daJson(altro, riga);
      if (m == null) {
        // L'ultima può essere scritta a metà: si rilegge al giro dopo.
        // Una rovinata in mezzo non migliora mai: si salta, altrimenti
        // ferma per sempre le righe di quel dispositivo.
        completo = false;
        if (i == righe.length - 1) break;
        debugPrint('Sincronizzazione: riga illeggibile in $file, saltata');
        continue;
      }
      // Quelle già applicate le scarta [_applica].
      if (m.numero <= ultimo && m.tabella != daRileggere) continue;
      nuove.add(m);
    }
    if (nuove.isNotEmpty) await _applica(nuove, oggi: oggi);
    if (completo) _testiLetti[percorso] = impronta;
    if (nuove.isEmpty) return (ultimo: ultimo, nuove: 0);
    final arrivato = max(ultimo, nuove.last.numero);
    await db.customStatement(
      'INSERT INTO sinc_letti (dispositivo, ultimo) VALUES (?, ?) '
      'ON CONFLICT (dispositivo) DO UPDATE SET ultimo = excluded.ultimo',
      [chiave, arrivato],
    );
    return (ultimo: arrivato, nuove: nuove.length);
  }

  // -------------------------------------------------------------------
  // Riassunto

  /// Un riassunto scritto da una versione dello schema più vecchia di questa
  /// può aver saltato le modifiche di tabelle che non conosceva: non si usa
  /// (restano i registri, completi).
  static const _schemaMinimoRiassunto = 17;

  /// Ogni quante modifiche nuove nel registro si riscrive il riassunto.
  static const modificheTraRiassunti = 2000;

  /// Scrive `<dispositivo>.riassunto`: il registro ridotto all'ultima
  /// modifica di ogni campo, riga ed eliminazione, con il numero fino a cui
  /// sono state lette le modifiche di ogni dispositivo. Un dispositivo che
  /// si collega lo applica al posto di tutta la storia. Si scrive quando il
  /// registro è cresciuto di [modificheTraRiassunti] dall'ultima volta, o
  /// sempre con [forza]; mai se manca un segmento di un altro dispositivo,
  /// che risulterebbe letto. Restituisce vero se l'ha scritto.
  Future<bool> scriviRiassunto(
    CartellaSinc cartella, {
    bool forza = false,
  }) async {
    final i = await info();
    if (!i.attiva || await _info('buchi') == '1') return false;
    final io = i.dispositivo!;
    final ultimo =
        (await db
                .customSelect('SELECT max(n) AS n FROM sinc_registro')
                .getSingle())
            .read<int?>('n') ??
        0;
    final precedente = int.tryParse(await _info('riassunto_n') ?? '') ?? 0;
    if (!forza && ultimo - precedente < modificheTraRiassunti) return false;

    final vettore = <String, int>{
      for (final r
          in await db
              .customSelect(
                'SELECT dispositivo, max(coalesce(numero, n)) AS fino '
                'FROM sinc_registro GROUP BY dispositivo',
              )
              .get())
        r.read<String>('dispositivo'): r.read<int>('fino'),
    };
    // L'ultima modifica di ogni tipo per ogni riga: eliminazione, riga
    // intera, ciascun campo.
    final righe = await db.customSelect('''
      SELECT * FROM (
        SELECT *, row_number() OVER (
          PARTITION BY tabella, chiave, colonna,
            (colonna IS NULL AND valore IS NULL)
          ORDER BY ora DESC, dispositivo DESC
        ) AS ultima
        FROM sinc_registro
      ) WHERE ultima = 1
      ORDER BY ora, dispositivo''').get();
    final modifiche = [
      for (final r in righe)
        _Modifica(
          dispositivo: r.read<String>('dispositivo'),
          numero: r.read<int?>('numero') ?? r.read<int>('n'),
          ora: r.read<int>('ora'),
          tabella: r.read<String>('tabella'),
          chiave: r.read<String>('chiave'),
          colonna: r.read<String?>('colonna'),
          valore: r.read<String?>('valore'),
        ),
    ];
    // Di una riga eliminata (con chiave che non si riusa) basta
    // l'eliminazione.
    // [modifiche] è in ordine di tempo: l'ultima tra eliminazione e riga
    // rimessa dice se la riga è ancora eliminata.
    final eliminate = <String>{};
    for (final m in modifiche) {
      if (_chiaviRiusate.contains(m.tabella)) continue;
      if (m.eliminazione) eliminate.add('${m.tabella} ${m.chiave}');
      if (m.rinata) eliminate.remove('${m.tabella} ${m.chiave}');
    }
    final utili = [
      for (final m in modifiche)
        if (m.eliminazione || !eliminate.contains('${m.tabella} ${m.chiave}'))
          m,
    ];
    await cartella.scrivi(
      i.budgetId!,
      '$io.riassunto',
      jsonEncode({
        'versione': 1,
        'schema': db.schemaVersion,
        'dispositivo': io,
        'vettore': vettore,
        'modifiche': [
          for (final m in utili) {'d': m.dispositivo, ...m.json()},
        ],
      }),
    );
    await _impostaInfo('riassunto_n', '$ultimo');
    return true;
  }

  /// Se il registro è vuoto (dispositivo appena collegato), applica il
  /// riassunto più completo trovato nella cartella e segna come lette le
  /// modifiche che contiene. Restituisce quante modifiche ha applicato.
  Future<int> _caricaRiassunto(
    CartellaSinc cartella,
    String budget,
    String io,
  ) async {
    final pieno = await db
        .customSelect(
          'SELECT 1 FROM sinc_registro UNION ALL SELECT 1 FROM sinc_letti '
          'LIMIT 1',
        )
        .get();
    if (pieno.isNotEmpty) return 0;
    ({Map<String, int> vettore, List<_Modifica> modifiche})? scelto;
    var totaleScelto = -1;
    for (final file in await cartella.elenca(budget)) {
      if (!file.endsWith('.riassunto') || file == '$io.riassunto') continue;
      try {
        final j = jsonDecode(await cartella.leggi(budget, file) ?? '');
        if (j
            case {
              'versione': 1,
              'schema': final int schema,
              'vettore': final Map<String, Object?> v,
              'modifiche': final List<Object?> elenco,
            }
            when schema >= _schemaMinimoRiassunto) {
          final vettore = {
            for (final MapEntry(:key, :value) in v.entries)
              if (value is int) key: value,
          };
          final totale = vettore.values.fold(0, (a, b) => a + b);
          if (totale <= totaleScelto) continue;
          final modifiche = <_Modifica>[];
          for (final e in elenco) {
            final d = e is Map<String, Object?> ? e['d'] : null;
            final m = d is String ? _Modifica.daJson(d, jsonEncode(e)) : null;
            if (m == null) throw const FormatException('modifica illeggibile');
            modifiche.add(m);
          }
          scelto = (vettore: vettore, modifiche: modifiche);
          totaleScelto = totale;
        }
      } catch (_) {
        // Riassunto illeggibile (magari ancora in arrivo): si usano i
        // registri.
      }
    }
    if (scelto == null) return 0;
    await _applica(scelto.modifiche);
    for (final MapEntry(key: dispositivo, value: fino)
        in scelto.vettore.entries) {
      await db.customStatement(
        'INSERT INTO sinc_letti (dispositivo, ultimo) VALUES (?, ?) '
        'ON CONFLICT (dispositivo) DO UPDATE SET ultimo = excluded.ultimo',
        [dispositivo, fino],
      );
    }
    return scelto.modifiche.length;
  }

  /// Budget presenti nella cartella condivisa.
  static Future<List<BudgetCondiviso>> budgetCondivisi(
    CartellaSinc cartella,
  ) async {
    final risultato = <BudgetCondiviso>[];
    for (final id in await cartella.budget()) {
      final testo = await cartella.leggi(id, 'budget.json');
      if (testo == null) continue;
      try {
        final j = jsonDecode(testo);
        if (j case {'sostituito': true}) continue;
        if (j case {'protezione': final Object p}) {
          final protezione = ProtezioneBudget.daJson(p);
          if (protezione != null) {
            risultato.add(
              BudgetCondiviso(
                id: id,
                nome: lCorrente.sncNomeProtetto,
                protezione: protezione,
              ),
            );
          }
        } else if (j case {'nome': final String nome}) {
          risultato.add(
            BudgetCondiviso(
              id: id,
              nome: nome,
              aggiornato: await _ultimoAggiornamento(cartella, id),
            ),
          );
        }
      } catch (_) {
        // File illeggibile: il budget non si propone.
      }
    }
    risultato.sort(
      (a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()),
    );
    return risultato;
  }

  /// Data più recente tra i file `<dispositivo>.json` del budget [id].
  static Future<DateTime?> _ultimoAggiornamento(
    CartellaSinc cartella,
    String id,
  ) async {
    DateTime? ultimo;
    try {
      for (final file in await cartella.elenca(id)) {
        if (!file.endsWith('.json') || file == 'budget.json') continue;
        try {
          final j = jsonDecode(await cartella.leggi(id, file) ?? '');
          final d = DateTime.tryParse((j['aggiornato'] as String?) ?? '');
          if (d != null && (ultimo == null || d.isAfter(ultimo))) ultimo = d;
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      return null;
    }
    return ultimo?.toLocal();
  }

  /// Gli altri dispositivi che scrivono nella cartella di questo budget.
  Future<List<AltroDispositivo>> altriDispositivi(CartellaSinc cartella) async {
    final i = await info();
    if (!i.attiva) return [];
    final risultato = <AltroDispositivo>[];
    for (final file in await cartella.elenca(i.budgetId!)) {
      if (!file.endsWith('.json') || file == 'budget.json') continue;
      final id = file.substring(0, file.length - '.json'.length);
      if (id == i.dispositivo) continue;
      try {
        final j = jsonDecode(await cartella.leggi(i.budgetId!, file) ?? '');
        risultato.add(
          AltroDispositivo(
            id: id,
            nome: (j['nome'] as String?) ?? 'Dispositivo',
            aggiornato: DateTime.tryParse((j['aggiornato'] as String?) ?? '')
                ?.toLocal(),
          ),
        );
      } catch (_) {
        continue;
      }
    }
    return risultato;
  }

  /// Applica le modifiche di un altro dispositivo, nell'ordine del suo
  /// registro. I trigger restano fermi: le modifiche entrano nel registro
  /// con il dispositivo d'origine.
  Future<void> _applica(List<_Modifica> modifiche, {DateTime? oggi}) async {
    final tabelle = {for (final t in db.allTables) t.actualTableName: t};
    // Le righe possono arrivare prima di quelle a cui si riferiscono (una
    // transazione di un dispositivo, la sua categoria da un altro).
    await db.customStatement('PRAGMA foreign_keys = OFF');
    var applicate = false;
    final ricorrenti = <String>{};
    try {
      await db.annulla.senzaRegistrare(
        () => db.transaction(() async {
          await _impostaInfo('applica', '1');
          for (final m in modifiche) {
            final tabella = tabelle[m.tabella];
            if (tabella == null) continue;
            final gia = await db
                .customSelect(
                  'SELECT 1 FROM sinc_registro '
                  'WHERE dispositivo = ? AND numero = ?',
                  variables: [
                    Variable.withString(m.dispositivo),
                    Variable.withInt(m.numero),
                  ],
                )
                .get();
            if (gia.isNotEmpty) continue;
            // Una modifica che non si applica (colonna obbligatoria mancante,
            // chiave illeggibile) si salta da sola: un SAVEPOINT annulla ciò
            // che aveva già scritto, senza fermare la transazione.
            await db.customStatement('SAVEPOINT modifica');
            try {
              await _applicaUna(tabella, m);
              await db.customStatement(
                'INSERT INTO sinc_registro '
                '(dispositivo, numero, ora, tabella, chiave, colonna, valore) '
                'VALUES (?, ?, ?, ?, ?, ?, ?)',
                [
                  m.dispositivo,
                  m.numero,
                  m.ora,
                  m.tabella,
                  m.chiave,
                  m.colonna,
                  m.valore,
                ],
              );
              await db.customStatement('RELEASE modifica');
              applicate = true;
              if (m.tabella == 'ricorrenze' && _tocca(m)) {
                ricorrenti.add(
                  (jsonDecode(m.chiave) as Map<String, Object?>)['id']!
                      as String,
                );
              }
            } catch (e) {
              await db.customStatement('ROLLBACK TO modifica');
              await db.customStatement('RELEASE modifica');
              debugPrint(
                'Sincronizzazione: modifica ${m.dispositivo}/${m.numero} '
                'non applicabile, saltata ($e)',
              );
            }
          }
          await _sistemaOrfani(tabelle);
          await _riportaGenerate(ricorrenti, oggi ?? DateTime.now());
          await db.customStatement(
            "DELETE FROM sinc_info WHERE chiave = 'applica'",
          );
        }),
      );
    } finally {
      await db.customStatement('PRAGMA foreign_keys = ON');
    }
    // «Annulla» ricorda le righe per `rowid`: dopo le modifiche di un altro
    // dispositivo quel numero può essere di un'altra riga.
    if (applicate) await db.annulla.dimentica();
    // Le schermate si aggiornano come dopo una modifica fatta qui.
    db.notifyUpdates({for (final t in db.allTables) TableUpdate.onTable(t)});
  }

  /// Vero se [m] può cambiare la serie di una ricorrente (riga intera, o uno
  /// dei campi che dicono dove si trova).
  static bool _tocca(_Modifica m) =>
      m.colonna == null ||
      m.rinata ||
      const {'inizio', 'frequenza', 'generate'}.contains(m.colonna);

  /// Due dispositivi possono toccare la stessa ricorrente senza saperlo: A
  /// ne sposta la prossima volta (`inizio` nuovo, `generate` a zero), B nel
  /// frattempo ne genera una (`generate` avanti). Ogni campo vince da solo e
  /// la serie salterebbe mesi. Dopo un'unione che tocca queste ricorrenti,
  /// se l'ultima volta segnata come fatta cade oltre 5 giorni da [oggi],
  /// `generate` torna alla prima volta non ancora arrivata. Il margine
  /// lascia stare le ricorrenti con importo dalla banca, che possono avere
  /// `generate` avanti di qualche giorno. Le volte già inserite non si
  /// rifanno (`_semeScadenza`). Ogni dispositivo fa lo stesso da sé e dà lo
  /// stesso risultato, quindi la correzione non entra nel registro.
  Future<void> _riportaGenerate(Set<String> ids, DateTime oggi) async {
    final giorno = DateTime(oggi.year, oggi.month, oggi.day);
    final margine = DateTime(giorno.year, giorno.month, giorno.day + 5);
    for (final id in ids) {
      final r = await (db.select(
        db.ricorrenze,
      )..where((x) => x.id.equals(id))).getSingleOrNull();
      if (r == null || r.generate <= 0) continue;
      final ultima = scadenza(r.inizio, r.frequenza, r.generate - 1);
      if (!ultima.isAfter(margine)) continue;
      var n = 0;
      while (n < r.generate - 1 &&
          !scadenza(r.inizio, r.frequenza, n).isAfter(giorno)) {
        n++;
      }
      await (db.update(db.ricorrenze)..where((x) => x.id.equals(id))).write(
        RicorrenzeCompanion(generate: Value(n)),
      );
    }
  }

  /// Righe rimaste legate a una riga eliminata su un altro dispositivo (per
  /// esempio una scadenza da confermare preparata offline per una ricorrente
  /// eliminata altrove). Le modifiche si applicano con le chiavi esterne
  /// spente, quindi possono restare: un riferimento facoltativo si toglie
  /// (una categoria diventa "Da assegnare"), le assegnazioni e le scadenze
  /// da confermare si eliminano. Si tocca solo ciò che punta a una riga
  /// eliminata, non a una che deve ancora arrivare dal registro di un altro
  /// dispositivo. Ogni dispositivo fa lo stesso da sé, quindi la correzione
  /// non entra nel registro.
  Future<void> _sistemaOrfani(Map<String, TableInfo> tabelle) async {
    const daEliminare = {
      'assegnazioni',
      'parti_transazione',
      'scadenze_in_attesa',
      'movimenti_da_abbinare',
    };
    final orfani = await db.customSelect('PRAGMA foreign_key_check').get();
    for (final o in orfani) {
      final nome = o.read<String>('table');
      final rowid = o.read<int?>('rowid');
      final tabella = tabelle[nome];
      if (rowid == null || tabella == null) continue;
      final legame =
          (await db.customSelect('PRAGMA foreign_key_list($nome)').get())
              .firstWhere((l) => l.read<int>('id') == o.read<int>('fkid'));
      final colonna = legame.read<String>('from');
      final madre = legame.read<String>('table');
      final chiaveMadre = legame.read<String>('to');
      final valore =
          (await db
                  .customSelect(
                    'SELECT $colonna AS v FROM $nome WHERE rowid = ?',
                    variables: [Variable.withInt(rowid)],
                  )
                  .getSingle())
              .data['v'];
      if (!await _esiste(
        'SELECT 1 FROM sinc_registro AS e WHERE e.tabella = ? '
        'AND e.chiave = ? AND $_nonSuperata',
        [
          madre,
          jsonEncode({chiaveMadre: valore}),
        ],
      )) {
        continue;
      }
      final facoltativa = tabella.$columns.any(
        (c) => c.name == colonna && c.$nullable,
      );
      if (facoltativa) {
        await db.customStatement(
          'UPDATE $nome SET $colonna = NULL WHERE rowid = ?',
          [rowid],
        );
      } else if (daEliminare.contains(nome)) {
        await db.customStatement('DELETE FROM $nome WHERE rowid = ?', [rowid]);
      }
    }
  }

  /// Condizione SQL "la modifica del registro è più recente di [m]".
  static const _piuRecente = '(ora > ? OR (ora = ? AND dispositivo > ?))';

  List<Object?> _parametriRecente(_Modifica m) => [m.ora, m.ora, m.dispositivo];

  Future<bool> _esiste(String sql, List<Object?> parametri) async {
    final r = await db
        .customSelect(sql, variables: [for (final p in parametri) _var(p)])
        .get();
    return r.isNotEmpty;
  }

  static Variable<Object> _var(Object? p) => switch (p) {
    null => const Variable(null),
    final int i => Variable.withInt(i),
    final double d => Variable.withReal(d),
    final bool b => Variable.withInt(b ? 1 : 0),
    final String s => Variable.withString(s),
    _ => Variable.withString(jsonEncode(p)),
  };

  static final _inizioGiorno = RegExp(r'^\d{4}-\d{2}-\d{2}');

  /// Le colonne-giorno possono arrivare nel formato vecchio
  /// (`2027-01-01T00:00:00.000 +01:00`): da registri e riassunti scritti
  /// prima dello schema 20 o da un dispositivo non aggiornato. Si salvano
  /// come `AAAA-MM-GG`, le prime 10 lettere, che sono già il giorno scelto.
  /// Un testo che non comincia con un giorno (`x`) lancia [FormatException]:
  /// la modifica si salta, invece di rendere illeggibile la tabella.
  static Object? _soloGiorno(String tabella, String colonna, Object? valore) {
    if (valore is! String ||
        !(DatabaseDuckySaving.colonneGiorno[tabella]?.contains(colonna) ??
            false)) {
      return valore;
    }
    if (!_inizioGiorno.hasMatch(valore)) {
      throw FormatException('Giorno non valido in $tabella.$colonna', valore);
    }
    return valore.substring(0, 10);
  }

  Future<void> _applicaUna(TableInfo tabella, _Modifica m) async {
    final nome = m.tabella;
    // I nomi di colonna finiscono nell'SQL: si accettano solo quelli della
    // tabella. Un registro scritto da una versione più nuova dell'app può
    // avere colonne che qui non esistono: si ignorano invece di fermare la
    // sincronizzazione.
    final colonneNote = {for (final c in tabella.$columns) c.name};
    final chiaviNote = {for (final c in tabella.$primaryKey) c.name};
    final chiave = (jsonDecode(m.chiave) as Map<String, Object?>);
    if (chiave.length != chiaviNote.length ||
        !chiave.keys.every(chiaviNote.contains)) {
      return;
    }
    if (m.colonna != null && !m.rinata && !colonneNote.contains(m.colonna)) {
      return;
    }
    final dove = chiave.keys.map((c) => '$c = ?').join(' AND ');
    final valoriChiave = chiave.values.toList();
    final riusata = _chiaviRiusate.contains(nome);

    // Eliminazioni già note per questa riga.
    if (riusata) {
      if (await _esiste(
        'SELECT 1 FROM sinc_registro WHERE tabella = ? AND chiave = ? '
        'AND colonna IS NULL AND valore IS NULL AND $_piuRecente',
        [nome, m.chiave, ..._parametriRecente(m)],
      )) {
        return;
      }
    } else if (m.rinata || m.eliminazione) {
      // Tra eliminazione e riga rimessa vince la più recente.
      final contraria = m.rinata
          ? 'colonna IS NULL AND valore IS NULL'
          : "colonna = '$_rinata'";
      if (await _esiste(
        'SELECT 1 FROM sinc_registro WHERE tabella = ? AND chiave = ? '
        'AND $contraria AND $_piuRecente',
        [nome, m.chiave, ..._parametriRecente(m)],
      )) {
        return;
      }
    } else if (await _esiste(
      'SELECT 1 FROM sinc_registro AS e WHERE e.tabella = ? '
      'AND e.chiave = ? AND $_nonSuperata',
      [nome, m.chiave],
    )) {
      return;
    }

    if (m.eliminazione) {
      // Per le chiavi riusate, una riga scritta dopo l'eliminazione resta.
      if (riusata &&
          await _esiste(
            'SELECT 1 FROM sinc_registro WHERE tabella = ? AND chiave = ? '
            'AND valore IS NOT NULL AND $_piuRecente',
            [nome, m.chiave, ..._parametriRecente(m)],
          )) {
        return;
      }
      await db.customStatement('DELETE FROM $nome WHERE $dove', valoriChiave);
      return;
    }

    final Map<String, Object?> campi;
    if (m.riga) {
      campi = {
        for (final MapEntry(:key, :value)
            in (jsonDecode(m.valore!) as Map<String, Object?>).entries)
          if (colonneNote.contains(key)) key: _soloGiorno(nome, key, value),
      };
      final esiste = await _esiste(
        'SELECT 1 FROM $nome WHERE $dove',
        valoriChiave,
      );
      if (!esiste) {
        final colonne = campi.keys.toList();
        await db.customStatement(
          'INSERT INTO $nome (${colonne.join(', ')}) '
          'VALUES (${colonne.map((_) => '?').join(', ')})',
          [for (final c in colonne) _sql(campi[c])],
        );
        // Modifiche più recenti ai campi della riga possono essere arrivate
        // prima di lei (da un dispositivo letto prima di quello che l'ha
        // creata): si riapplicano, nell'ordine di tempo.
        // Sulla riga appena creata valgono anche le modifiche ai campi
        // arrivate prima; se è rimessa o a chiave riusata, solo le più
        // recenti.
        final tutte = !riusata && !m.rinata;
        final successive = await db
            .customSelect(
              'SELECT colonna, valore FROM sinc_registro '
              'WHERE tabella = ? AND chiave = ? AND colonna IS NOT NULL '
              '${tutte ? '' : 'AND $_piuRecente '}ORDER BY ora, dispositivo',
              variables: [
                for (final p in [
                  nome,
                  m.chiave,
                  if (!tutte) ..._parametriRecente(m),
                ])
                  _var(p),
              ],
            )
            .get();
        for (final r in successive) {
          final colonna = r.read<String>('colonna');
          if (!colonneNote.contains(colonna) || chiave.containsKey(colonna)) {
            continue;
          }
          await db.customStatement(
            'UPDATE $nome SET $colonna = ? WHERE $dove',
            [
              _sql(
                _soloGiorno(
                  nome,
                  colonna,
                  jsonDecode(r.read<String>('valore')),
                ),
              ),
              ...valoriChiave,
            ],
          );
        }
        return;
      }
    } else {
      campi = {
        m.colonna!: _soloGiorno(nome, m.colonna!, jsonDecode(m.valore!)),
      };
    }
    // Riga già presente: ogni campo cambia solo se nessuna modifica più
    // recente lo ha già toccato.
    for (final MapEntry(key: colonna, value: valore) in campi.entries) {
      if (chiave.containsKey(colonna)) continue;
      // La creazione di una riga dà solo i valori di partenza: una modifica
      // a un campo la batte anche se fatta prima (lo stesso movimento
      // scaricato più tardi da un altro dispositivo non la cancella). Per le
      // chiavi riusate conta solo l'ora.
      const creazione = 'colonna IS NULL AND valore IS NOT NULL';
      final piuForte = riusata
          ? '(colonna = ? OR ($creazione)) AND $_piuRecente'
          : m.riga && !m.rinata
          ? "(colonna = ? OR ((colonna = '$_rinata' OR ($creazione)) "
                'AND $_piuRecente))'
          : "(colonna = ? OR colonna = '$_rinata') AND $_piuRecente";
      if (await _esiste(
        'SELECT 1 FROM sinc_registro WHERE tabella = ? AND chiave = ? '
        'AND $piuForte',
        [nome, m.chiave, colonna, ..._parametriRecente(m)],
      )) {
        continue;
      }
      await db.customStatement('UPDATE $nome SET $colonna = ? WHERE $dove', [
        _sql(valore),
        ...valoriChiave,
      ]);
    }
  }

  /// Valore da passare a SQLite: i valori JSON sono già interi, testo o
  /// null; i booleani diventano 0 e 1.
  static Object? _sql(Object? v) => switch (v) {
    true => 1,
    false => 0,
    _ => v,
  };
}

/// Tiene allineato un budget aperto con la cartella condivisa: all'avvio,
/// poco dopo ogni modifica e a intervalli regolari.
class Sincronizzatore {
  Sincronizzatore(
    this.db, {
    required this.cartella,
    this.nomeBudget,
    this.intervallo = const Duration(seconds: 30),
    this.attesaDopoModifica = const Duration(seconds: 3),
  }) : registro = RegistroSinc(db);

  final DatabaseDuckySaving db;
  final RegistroSinc registro;
  final CartellaSinc cartella;

  /// Nome del budget, scritto nella cartella per chi vuole collegarsi.
  String? nomeBudget;
  final Duration intervallo;
  final Duration attesaDopoModifica;

  /// Stato da mostrare nell'interfaccia.
  final stato = StatoSinc();

  Timer? _periodico;
  Timer? _rinvio;
  StreamSubscription<void>? _iscrizione;
  Future<EsitoSinc>? _inCorso;
  bool _chiuso = false;

  /// Primo giro e poi i giri automatici.
  Future<void> avvia() async {
    await registro.prepara();
    await sincronizza();
    if (_chiuso) return;
    _periodico = Timer.periodic(intervallo, (_) => sincronizza());
    _iscrizione = db.modifiche().listen((_) {
      if (_applicando) return;
      _modifiche++;
      stato._attesa();
      _rinvio?.cancel();
      _rinvio = Timer(attesaDopoModifica, sincronizza);
    });
  }

  /// Quante modifiche locali sono state notate: se aumentano durante un giro,
  /// alla fine resta qualcosa da inviare.
  int _modifiche = 0;

  bool _applicando = false;

  /// Un giro completo: prima riceve, poi invia. Se un giro è già in corso
  /// restituisce quello.
  Future<EsitoSinc> sincronizza() {
    if (_chiuso) {
      return Future.value(const EsitoSinc(ricevute: 0, inviate: 0));
    }
    return _inCorso ??= _giro().whenComplete(() => _inCorso = null);
  }

  Future<EsitoSinc> _giro() async {
    stato._aggiorna(inCorso: true);
    final modifiche = _modifiche;
    try {
      final c = cartella;
      if (c is CartellaCifrata) {
        final budget = (await registro.info()).budgetId;
        if (budget != null) await c.allineaProtezione(budget);
      }
      _applicando = true;
      final ricevute = await registro.ricevi(cartella);
      // Le notifiche delle modifiche ricevute arrivano dopo questo punto:
      // si aspetta un giro del ciclo degli eventi prima di riascoltarle.
      await Future<void>.delayed(Duration.zero);
      _applicando = false;
      final inviate = await registro.invia(cartella, nomeBudget: nomeBudget);
      stato.inAttesa = _modifiche != modifiche;
      stato._aggiorna(inCorso: false, ultima: DateTime.now(), errore: null);
      return EsitoSinc(ricevute: ricevute, inviate: inviate);
    } catch (e) {
      _applicando = false;
      // Il testo grezzo resta nel log di debug; all'utente va quello tradotto.
      debugPrint('Sincronizzazione non riuscita: $e');
      stato._aggiorna(
        inCorso: false,
        errore: testoErroreSinc(e),
        eliminato: e is BudgetSostituito && e.eliminato,
      );
      return const EsitoSinc(ricevute: 0, inviate: 0);
    }
  }

  /// Prima di chiudere l'app: scrive subito le modifiche in attesa e
  /// restituisce l'errore, o `null` se è andato tutto bene. Non ferma la
  /// sincronizzazione, perché la chiusura si può ancora annullare.
  Future<String?> scriviPrimaDiUscire({
    Duration limite = const Duration(seconds: 15),
  }) {
    Future<String?> scrivi() async {
      _rinvio?.cancel();
      // Un giro già in corso può aver inviato prima dell'ultima modifica.
      await _inCorso;
      await sincronizza();
      final errore = stato.errore;
      if (errore != null) {
        // Il giro si ferma se non riesce a ricevere: l'invio si tenta lo
        // stesso.
        try {
          await registro.invia(cartella, nomeBudget: nomeBudget);
        } catch (_) {
          // L'errore da mostrare è quello del giro.
        }
      }
      return errore;
    }

    return scrivi().timeout(
      limite,
      onTimeout: () => lCorrente.sncCartellaNonRisponde,
    );
  }

  /// Ferma i giri automatici; se c'erano modifiche da scrivere, le scrive.
  Future<void> chiudi() async {
    if (_chiuso) return;
    _periodico?.cancel();
    _rinvio?.cancel();
    await _iscrizione?.cancel();
    await _inCorso;
    try {
      await registro.invia(cartella, nomeBudget: nomeBudget);
    } catch (_) {
      // Si riproverà alla prossima apertura.
    }
    _chiuso = true;
  }
}

/// Ultimo esito della sincronizzazione, per l'interfaccia.
class StatoSinc extends ChangeNotifier {
  bool inCorso = false;
  DateTime? ultima;
  String? errore;

  /// Vero se ci sono modifiche locali non ancora inviate.
  bool inAttesa = false;

  void _attesa() {
    if (inAttesa) return;
    inAttesa = true;
    notifyListeners();
  }

  /// Vero se un altro dispositivo ha eliminato il budget dalla cartella.
  bool eliminato = false;

  void _aggiorna({
    bool? eliminato,
    required bool inCorso,
    DateTime? ultima,
    Object? errore = _nessuno,
  }) {
    this.inCorso = inCorso;
    if (eliminato != null) this.eliminato = eliminato;
    if (ultima != null) this.ultima = ultima;
    if (!identical(errore, _nessuno)) this.errore = errore as String?;
    notifyListeners();
  }

  static const _nessuno = Object();
}
