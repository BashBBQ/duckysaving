// SPDX-License-Identifier: GPL-3.0-or-later
/// Annulla delle modifiche ai dati.
///
/// Trigger temporanei (vivono solo nella connessione aperta) registrano, per
/// ogni modifica a una tabella del budget, l'SQL che la riporta indietro.
/// Le righe registrate a ridosso l'una dell'altra formano una "operazione";
/// [RegistroAnnulla.annulla] disfa l'ultima. Il registro non si salva su
/// disco: alla chiusura dell'app l'annulla riparte da zero.
library;

import 'package:drift/drift.dart';

import 'database.dart';

class RegistroAnnulla {
  RegistroAnnulla(this.db);

  final DatabaseDuckySaving db;

  /// Righe registrate a meno di questo intervallo l'una dall'altra fanno
  /// parte della stessa operazione (giorni giuliani: 0,4 secondi).
  static const _intervallo = 0.4 / 86400;

  /// Un'operazione più grande (importazione, ricostruzione) non si annulla.
  static const maxRigheOperazione = 400;

  /// Righe di registro conservate al massimo.
  static const _maxRighe = 5000;

  int _sospensioni = 0;

  /// Crea registro e trigger sulla connessione aperta. Si chiama a ogni
  /// apertura, dopo le migrazioni.
  Future<void> prepara() async {
    await db.customStatement('DROP TABLE IF EXISTS temp.annulla_log');
    await db.customStatement('DROP TABLE IF EXISTS temp.annulla_ctl');
    await db.customStatement('''
      CREATE TEMP TABLE annulla_log (
        seq INTEGER PRIMARY KEY AUTOINCREMENT,
        ora REAL NOT NULL,
        tabella TEXT NOT NULL,
        sql TEXT NOT NULL
      )''');
    await db.customStatement(
      'CREATE TEMP TABLE annulla_ctl (spento INTEGER NOT NULL)',
    );
    await db.customStatement('INSERT INTO annulla_ctl VALUES (0)');
    const attivo = '(SELECT spento FROM annulla_ctl) = 0';
    for (final t in db.allTables) {
      final nome = t.actualTableName;
      final colonne = [for (final c in t.$columns) c.name];
      String registra(String sql) =>
          "INSERT INTO annulla_log (ora, tabella, sql) "
          "VALUES (julianday('now'), '$nome', $sql);";
      final elenco = colonne.join(', ');
      final valoriVecchi = colonne
          .map((c) => 'quote(OLD.$c)')
          .join(" || ',' || ");
      final assegni = colonne
          .map((c) => "'$c=' || quote(OLD.$c)")
          .join(" || ',' || ");
      await db.customStatement('''
        CREATE TEMP TRIGGER annulla_${nome}_ins AFTER INSERT ON main.$nome
        WHEN $attivo
        BEGIN
          ${registra("'DELETE FROM $nome WHERE rowid=' || NEW.rowid")}
        END''');
      await db.customStatement('''
        CREATE TEMP TRIGGER annulla_${nome}_del AFTER DELETE ON main.$nome
        WHEN $attivo
        BEGIN
          ${registra("'INSERT INTO $nome (rowid, $elenco) VALUES (' || OLD.rowid || ',' || $valoriVecchi || ')'")}
        END''');
      await db.customStatement('''
        CREATE TEMP TRIGGER annulla_${nome}_upd AFTER UPDATE ON main.$nome
        WHEN $attivo
        BEGIN
          ${registra("'UPDATE $nome SET ' || $assegni || ' WHERE rowid=' || NEW.rowid")}
        END''');
    }
  }

  /// Toglie i trigger: serve ai test che riportano il database a uno schema
  /// vecchio con `DROP COLUMN`.
  Future<void> rimuoviTrigger() async {
    for (final t in db.allTables) {
      for (final tipo in ['ins', 'del', 'upd']) {
        await db.customStatement(
          'DROP TRIGGER IF EXISTS annulla_${t.actualTableName}_$tipo',
        );
      }
    }
  }

  Future<void> _spegni(bool spento) =>
      db.customStatement('UPDATE annulla_ctl SET spento = ${spento ? 1 : 0}');

  /// Esegue [azione] senza registrarla: per ciò che non è una scelta
  /// dell'utente (sincronizzazione, importazioni, ricorrenti automatiche).
  Future<T> senzaRegistrare<T>(Future<T> Function() azione) async {
    if (_sospensioni++ == 0) await _spegni(true);
    try {
      return await azione();
    } finally {
      if (--_sospensioni == 0) await _spegni(false);
    }
  }

  /// Ultimo numero di registro, 0 se vuoto.
  Future<int> ultimo() async {
    final r = await db
        .customSelect('SELECT COALESCE(MAX(seq), 0) AS m FROM annulla_log')
        .getSingle();
    return r.read<int>('m');
  }

  /// Svuota il registro: nulla più si può annullare.
  Future<void> dimentica() => db.customStatement('DELETE FROM annulla_log');

  /// Righe dell'ultima operazione, dalla più recente.
  Future<List<({int seq, String sql})>> _ultimaOperazione() async {
    final righe = await db
        .customSelect(
          'SELECT seq, ora, sql FROM annulla_log ORDER BY seq DESC LIMIT ?',
          variables: [Variable.withInt(maxRigheOperazione + 1)],
        )
        .get();
    final risultato = <({int seq, String sql})>[];
    double? precedente;
    for (final r in righe) {
      final ora = r.read<double>('ora');
      if (precedente != null && precedente - ora > _intervallo) break;
      precedente = ora;
      risultato.add((seq: r.read<int>('seq'), sql: r.read<String>('sql')));
    }
    return risultato;
  }

  /// Vero se c'è qualcosa da annullare.
  Future<bool> puoAnnullare() async => await ultimo() > 0;

  /// Disfa l'ultima operazione. Falso se non c'è nulla da annullare o se
  /// l'operazione era troppo grande (in quel caso il registro si svuota).
  Future<bool> annulla() async {
    final righe = await _ultimaOperazione();
    if (righe.isEmpty) return false;
    if (righe.length > maxRigheOperazione) {
      await dimentica();
      return false;
    }
    await senzaRegistrare(() async {
      await db.transaction(() async {
        for (final r in righe) {
          await db.customStatement(r.sql);
        }
        await db.customStatement('DELETE FROM annulla_log WHERE seq >= ?', [
          righe.last.seq,
        ]);
      });
    });
    db.notifyUpdates({for (final t in db.allTables) TableUpdate.onTable(t)});
    return true;
  }

  /// Tiene il registro entro un limite.
  Future<void> pota() => db.customStatement(
    'DELETE FROM annulla_log WHERE seq <= '
    '(SELECT COALESCE(MAX(seq), 0) FROM annulla_log) - $_maxRighe',
  );
}
