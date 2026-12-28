// SPDX-License-Identifier: GPL-3.0-or-later
/// Sessione della banca condivisa tra i dispositivi dello stesso budget
/// (DECISIONI.md, voce 74). Opzione spenta di default: senza il marcatore
/// nella cartella condivisa non si legge e non si scrive nulla.
///
/// Un nuovo consenso su un dispositivo invalida quello degli altri, quindi
/// ogni dispositivo pubblica la propria sessione in `<dispositivo>.banca`
/// (scritto solo da lui) e adotta quella più recente trovata nella cartella.
/// In un budget protetto da password la [CartellaSinc] è già cifrata con la
/// chiave dei dati; in uno senza password il file resta in chiaro.
library;

import 'dart:convert';

import '../dati/sincronizzazione.dart';
import 'portachiavi.dart';

class SessioneCondivisa {
  SessioneCondivisa({
    required this.cartella,
    required this.budget,
    required this.dispositivo,
    DateTime Function()? adesso,
  }) : _adesso = adesso ?? DateTime.now;

  final CartellaSinc cartella;
  final String budget;
  final String dispositivo;
  final DateTime Function() _adesso;

  /// File che dice che l'opzione è accesa: lo vedono tutti i dispositivi.
  static const marcatore = 'condivisione.banca';
  static const _estensione = '.banca';

  String get _mioFile => '$dispositivo$_estensione';

  Future<bool> attiva() async {
    // L'elenco prima della lettura: su Dropbox via API `leggi` si fida
    // dell'ultimo elenco, e un marcatore cancellato da un altro dispositivo
    // risulterebbe ancora acceso fino al giro dopo.
    if (!(await cartella.elenca(budget)).contains(marcatore)) return false;
    final testo = await cartella.leggi(budget, marcatore);
    if (testo == null || testo.trim().isEmpty) return false;
    try {
      return (jsonDecode(testo.trim()) as Map)['attiva'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Accende l'opzione e pubblica le sessioni che questo dispositivo ha già.
  Future<void> accendi(
    SegretiBanca segreti,
    List<({String id, String banca, DateTime scadenza})> conti,
  ) async {
    await cartella.scrivi(
      budget,
      marcatore,
      jsonEncode({'attiva': true, 'da': dispositivo}),
    );
    for (final c in conti) {
      final s = await segreti.sessione(c.id);
      if (s == null) continue;
      await pubblica(
        c.id,
        s,
        banca: c.banca,
        scadenza: c.scadenza,
        creata: await segreti.creataSessione(c.id) ?? _adesso(),
      );
    }
  }

  /// Spegne l'opzione per tutti i dispositivi: cancella il marcatore e i file
  /// `.banca` di ogni dispositivo.
  Future<void> spegni() async {
    for (final f in await cartella.elenca(budget)) {
      if (f.endsWith(_estensione)) await cartella.elimina(budget, f);
    }
  }

  Future<Map<String, Object?>> _leggiFile(String nome) async {
    try {
      final testo = await cartella.leggi(budget, nome);
      if (testo == null || testo.trim().isEmpty) return {};
      final conti = (jsonDecode(testo.trim()) as Map)['conti'];
      return conti is Map ? Map<String, Object?>.from(conti) : {};
    } catch (_) {
      // File illeggibile (scritto a metà o chiave diversa): come se mancasse.
      return {};
    }
  }

  Future<void> _scriviMio(Map<String, Object?> conti) async {
    if (conti.isEmpty) {
      await cartella.elimina(budget, _mioFile);
    } else {
      await cartella.scrivi(
        budget,
        _mioFile,
        jsonEncode({'v': 1, 'conti': conti}),
      );
    }
  }

  /// Scrive nel file di questo dispositivo la sessione di [collegamento], se
  /// l'opzione è accesa.
  Future<void> pubblica(
    String collegamento,
    SessioneSalvata s, {
    required String banca,
    required DateTime scadenza,
    required DateTime creata,
  }) async {
    if (!await attiva()) return;
    final conti = await _leggiFile(_mioFile);
    conti[collegamento] = {
      'sessione': s.sessione,
      'uid': s.uid,
      'banca': banca,
      'scadenza': scadenza.millisecondsSinceEpoch,
      'creata': creata.millisecondsSinceEpoch,
    };
    await _scriviMio(conti);
  }

  /// Toglie il conto dal file di questo dispositivo (scollegamento).
  Future<void> rimuovi(String collegamento) async {
    final conti = await _leggiFile(_mioFile);
    if (conti.remove(collegamento) != null) await _scriviMio(conti);
  }

  /// Cerca nella cartella la sessione più recente (per `creata`) e non
  /// scaduta di [collegamento]; se è più nuova di quella del portachiavi la
  /// copia lì. Vero solo se ha cambiato la sessione locale. Non lancia mai
  /// errori: senza rete si usa quella che c'è.
  Future<bool> adotta(SegretiBanca segreti, String collegamento) async {
    try {
      if (!await attiva()) return false;
      Map? migliore;
      for (final f in await cartella.elenca(budget)) {
        if (!f.endsWith(_estensione) || f == marcatore) continue;
        final e = (await _leggiFile(f))[collegamento];
        if (e is! Map) continue;
        final scadenza = e['scadenza'];
        final creata = e['creata'];
        if (e['sessione'] is! String ||
            e['uid'] is! String ||
            scadenza is! int ||
            creata is! int ||
            !DateTime.fromMillisecondsSinceEpoch(scadenza).isAfter(_adesso())) {
          continue;
        }
        if (migliore == null || creata > (migliore['creata'] as int)) {
          migliore = e;
        }
      }
      if (migliore == null) return false;
      final creata = DateTime.fromMillisecondsSinceEpoch(
        migliore['creata'] as int,
      );
      final locale = await segreti.creataSessione(collegamento);
      if (locale != null && !creata.isAfter(locale)) return false;
      await segreti.salvaSessione(collegamento, (
        sessione: migliore['sessione'] as String,
        uid: migliore['uid'] as String,
      ), creata: creata);
      return true;
    } catch (_) {
      return false;
    }
  }
}
