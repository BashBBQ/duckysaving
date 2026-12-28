// SPDX-License-Identifier: GPL-3.0-or-later
/// Il giro periodico della sincronizzazione ([Sincronizzatore]) e il suo
/// ultimo esito per l'interfaccia ([StatoSinc]).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;

import '../l10n/contesto.dart';
import 'database.dart';
import 'protezione.dart';
import 'sincronizzazione.dart';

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
