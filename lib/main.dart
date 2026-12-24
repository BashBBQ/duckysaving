// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart'
    show ValueListenable, debugPrint, kDebugMode;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:material_ui/material_ui.dart';

import 'aggiornamento/aggiornamento.dart';
import 'core/mese.dart';
import 'dati/archivio_budget.dart';
import 'dati/database.dart';
import 'dati/registro_errori.dart';
import 'l10n/app_localizations.dart';
import 'l10n/contesto.dart';
import 'l10n/lingua_scelta.dart';
import 'ui/annulla.dart';
import 'ui/aspetto.dart';
import 'ui/banner_aggiornamento.dart';
import 'ui/benvenuto.dart';
import 'ui/guscio.dart';
import 'ui/impronta.dart';
import 'ui/notifiche.dart';
import 'ui/password.dart';
import 'ui/schermo_protetto.dart';
import 'ui/stato_app.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDebugMode) {
    // Nelle build di debug l'errore mostra anche dove è avvenuto.
    ErrorWidget.builder = (d) => Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFF8B0000),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Text(
              '${d.exception}\n\n${d.stack}',
              style: const TextStyle(
                color: Color(0xFFFFFF99),
                fontSize: 9,
                fontFamily: 'monospace',
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
  await ScelteLingua.carica();
  await SceltaAspetto.carica();
  final archivio = await ArchivioBudget.predefinito();
  final budget = await archivio.daAprire();
  void avvia(VoceBudget voce, DatabaseDuckySaving db, Uint8List? chiave) =>
      runApp(
        DuckySavingApp(
          db: db,
          archivio: archivio,
          budget: voce,
          chiave: chiave,
          controlloAggiornamento: controllaAggiornamento,
          schermoProtetto: schermoProtettoPredefinito(),
          bloccoAutomatico: Platform.isAndroid,
          lingua: ScelteLingua.scelta,
        ),
      );
  if (archivio.protetto(budget)) {
    // Prima la password: il database non si apre senza.
    runApp(
      SbloccoAvvio(
        archivio: archivio,
        budget: budget,
        apri: avvia,
        lingua: ScelteLingua.scelta,
      ),
    );
  } else {
    try {
      // Il database si apre ora: un budget che non si può aprire (per
      // esempio di una versione più recente) non porta a una schermata piena
      // di errori, ma a una scelta tra gli altri budget.
      avvia(budget, await archivio.apriConChiave(budget, null), null);
    } catch (e) {
      debugPrint('Il budget "${budget.nome}" non si apre: $e');
      runApp(
        SbloccoAvvio(
          archivio: archivio,
          budget: budget,
          apri: avvia,
          lingua: ScelteLingua.scelta,
          nonApribile: e,
        ),
      );
    }
  }
}

class DuckySavingApp extends StatefulWidget {
  const DuckySavingApp({
    super.key,
    required this.db,
    this.mese,
    this.archivio,
    this.budget,
    this.chiave,
    this.controlloAggiornamento,
    this.schermoProtetto = const SchermoProtettoNullo(),
    this.bloccoAutomatico = false,
    this.attesaBlocco = const Duration(minutes: 5),
    this.adesso = DateTime.now,
    this.lingua,
  });

  /// La lingua scelta (`null` = quella del sistema). Senza questo valore l'app
  /// resta in italiano, come nei test.
  final ValueListenable<String?>? lingua;

  /// Protezione dello schermo, attiva solo con un budget con password aperto.
  final SchermoProtetto schermoProtetto;

  /// Vero (su Android) per richiedere di nuovo la password di un budget
  /// protetto quando l'app torna in primo piano dopo [attesaBlocco].
  final bool bloccoAutomatico;
  final Duration attesaBlocco;
  final DateTime Function() adesso;

  /// Database del budget aperto all'avvio.
  final DatabaseDuckySaving db;

  /// Tutti i budget del dispositivo, con [budget] quello di [db]. Senza
  /// archivio l'app lavora su [db] e non offre altri budget.
  final ArchivioBudget? archivio;
  final VoceBudget? budget;

  /// Chiave dei dati di [budget], se è protetto da password.
  final Uint8List? chiave;

  /// Controllo facoltativo dell'ultima release; null = nessun controllo.
  final ControlloAggiornamento? controlloAggiornamento;

  /// Mese mostrato all'avvio; di norma quello corrente.
  final Mese? mese;

  @override
  State<DuckySavingApp> createState() => _DuckySavingAppState();
}

class _DuckySavingAppState extends State<DuckySavingApp>
    with WidgetsBindingObserver {
  final _navigatore = GlobalKey<NavigatorState>();
  final _messaggi = GlobalKey<ScaffoldMessengerState>();
  late StatoApp stato = _nuovoStato(
    widget.db,
    widget.budget,
    widget.mese,
    widget.chiave,
  );

  StatoApp _nuovoStato(
    DatabaseDuckySaving db,
    VoceBudget? budget,
    Mese? mese,
    Uint8List? chiave,
  ) => StatoApp(
    db,
    mese: mese,
    archivio: widget.archivio,
    budget: budget,
    apriBudget: widget.archivio == null ? null : _apriBudget,
    eliminaAperto: widget.archivio == null ? null : _eliminaAperto,
    chiave: chiave,
  );

  DateTime? _inBackgroundDa;
  bool _eraInPausa = false;
  bool _bloccato = false;
  bool? _schermoImpostato;

  /// Schermo protetto solo mentre il budget aperto ha una password.
  void _aggiornaSchermo() {
    final voluto = stato.protetto;
    if (voluto == _schermoImpostato) return;
    _schermoImpostato = voluto;
    unawaited(widget.schermoProtetto.imposta(voluto));
  }

  /// Chiede di nuovo la password del budget protetto aperto. Non si può
  /// chiudere: si esce solo con la password giusta.
  Future<void> _blocca() async {
    final archivio = widget.archivio;
    final voce = stato.budget;
    final contesto = _navigatore.currentContext;
    if (_bloccato || archivio == null || voce == null || contesto == null) {
      return;
    }
    _bloccato = true;
    try {
      await chiediPasswordBudget(
        contesto,
        nome: voce.nome,
        sblocca: (password) => archivio.sblocca(voce, password),
        bloccante: true,
        impronta: (archivio, voce),
      );
    } finally {
      _bloccato = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    stato.addListener(_aggiornaSchermo);
    _aggiornaSchermo();
    // Non ci sono processi in background: le transazioni ricorrenti arrivate
    // a scadenza si inseriscono all'apertura e quando l'app torna in primo
    // piano (sul telefono può restare aperta per giorni).
    unawaited(_avvia(stato));
  }

  /// All'apertura di un budget: prima si allinea con gli altri dispositivi
  /// (se è sincronizzato), poi si preparano le ricorrenti arrivate a
  /// scadenza, così non si preparano due volte cose già fatte altrove.
  Future<void> _avvia(StatoApp stato) => stato.avvio(() async {
    await _backup(stato);
    await stato.avviaSinc();
    await stato.db.generaRicorrentiFuoriAnnulla();
    await aggiornaPromemoria(stato);
  });

  /// Il backup del giorno del budget aperto, se non c'è ancora. Un errore
  /// non ferma l'app: si riprova alla prossima apertura, e l'utente ne è
  /// avvisato con un messaggio discreto.
  Future<void> _backup(StatoApp stato) async {
    final budget = stato.budget;
    final archivio = widget.archivio;
    if (archivio == null || budget == null) return;
    try {
      await archivio.backup(budget, stato.db);
    } catch (e) {
      debugPrint('Backup del giorno non riuscito all\'avvio: $e');
      await _avvisaBackupFallito(e);
    }
  }

  /// Messaggio non bloccante: il backup del giorno non è riuscito.
  Future<void> _avvisaBackupFallito(Object errore) async {
    // All'avvio la prima schermata può non essere ancora disegnata.
    await SchedulerBinding.instance.endOfFrame;
    if (!mounted) return;
    _messaggi.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(messaggioBackupFallito(errore)),
          duration: const Duration(seconds: 12),
        ),
      );
  }

  /// La chiusura in corso del database del budget lasciato per ultimo.
  Future<void> _chiusura = Future.value();

  /// Toglie il budget aperto da questo dispositivo: passa a un altro (se non
  /// ce n'è, ne crea uno vuoto) e, chiuso il database, ne elimina i file.
  Future<void> _eliminaAperto() async {
    final archivio = widget.archivio!;
    final voce = stato.budget!;
    try {
      final altri = [
        for (final v in await archivio.elenco())
          if (v.id != voce.id) v,
      ];
      // Meglio uno senza password, che si apre da solo.
      final candidati = [
        ...altri.where((v) => !archivio.protetto(v)),
        ...altri.where(archivio.protetto),
      ];
      BudgetDaVersionePiuNuova? troppoNuovo;
      var passato = candidati.isEmpty;
      for (final prossimo in candidati) {
        try {
          await _apriBudget(prossimo);
          passato = true;
          break;
        } on BudgetDaVersionePiuNuova catch (e) {
          // Un budget di una versione più recente non si apre: si prova il
          // successivo.
          troppoNuovo = e;
        }
      }
      // Tutti gli altri sono troppo nuovi: quello aperto resta.
      if (!passato && troppoNuovo != null) throw troppoNuovo;
      if (candidati.isEmpty) {
        await _apriBudget(
          await archivio.crea(
            voce.nome.toLowerCase() == nomePrimoBudget.toLowerCase()
                ? lCorrente.nuovoBudget
                : nomePrimoBudget,
          ),
        );
      }
      // Password annullata: il budget resta aperto e non si tocca.
      if (stato.budget?.id == voce.id) return;
      await _chiusura;
      await archivio.elimina(voce);
      await sbloccoImpronta.togli(voce.id);
      await notifiche.togli(voce.id);
    } catch (e) {
      _messaggi.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            (_navigatore.currentContext?.l ?? lCorrente).nonRiescoEliminare(
              voce.nome,
              '$e',
            ),
          ),
        ),
      );
    }
  }

  /// Passa a un altro budget: chiude le finestre aperte, ricrea lo stato
  /// sul nuovo database e chiude quello di prima.
  Future<void> _apriBudget(
    VoceBudget voce, {
    Mese? mese,
    Uint8List? chiave,
  }) async {
    final archivio = widget.archivio!;
    final vecchio = stato;
    if (voce.id == vecchio.budget?.id) return;
    if (chiave == null && archivio.protetto(voce)) {
      final contesto = _navigatore.currentContext;
      if (contesto == null) return;
      chiave = await chiediPasswordBudget(
        contesto,
        nome: voce.nome,
        sblocca: (password) => archivio.sblocca(voce, password),
        impronta: (archivio, voce),
      );
      if (chiave == null || !mounted || stato != vecchio) return;
    }
    final db = await archivio.apriConChiave(voce, chiave);
    await archivio.segnaAperto(voce);
    if (!mounted) {
      await db.close();
      return;
    }
    // Le finestre chiuse qui leggono ancora il vecchio database finché non
    // finisce la loro animazione di uscita.
    final uscenti = <Route<dynamic>>[];
    _navigatore.currentState?.popUntil((r) {
      if (r.isFirst) return true;
      uscenti.add(r);
      return false;
    });
    vecchio.removeListener(_aggiornaSchermo);
    setState(() => stato = _nuovoStato(db, voce, mese, chiave));
    stato.addListener(_aggiornaSchermo);
    _aggiornaSchermo();
    unawaited(_avvia(stato));
    _chiusura = _chiudiQuandoLibero(vecchio, uscenti);
    unawaited(_chiusura);
  }

  /// Chiude il database di [vecchio] quando nessuna finestra lo usa più:
  /// dopo che le finestre [uscenti] hanno finito l'animazione e sono state
  /// eliminate, e dopo il fotogramma che toglie la vecchia schermata
  /// principale.
  Future<void> _chiudiQuandoLibero(
    StatoApp vecchio,
    List<Route<dynamic>> uscenti,
  ) async {
    await Future.wait([
      for (final r in uscenti)
        if (r is TransitionRoute) r.completed,
    ]);
    await SchedulerBinding.instance.endOfFrame;
    await vecchio.fermaSinc();
    await aggiornaPromemoria(vecchio);
    vecchio.dispose();
    await vecchio.db.close();
  }

  /// La richiesta di chiusura in corso: premere di nuovo la X non ne apre
  /// una seconda.
  Future<AppExitResponse>? _uscita;

  /// Chiusura della finestra su desktop: prima di uscire le modifiche degli
  /// ultimi secondi vanno scritte per gli altri dispositivi.
  @override
  Future<AppExitResponse> didRequestAppExit() =>
      _uscita ??= _esci().whenComplete(() => _uscita = null);

  Future<AppExitResponse> _esci() async {
    final errore = await stato.scriviPrimaDiUscire();
    final contesto = _navigatore.currentContext;
    if (errore == null || contesto == null || !contesto.mounted) {
      return AppExitResponse.exit;
    }
    final chiudi = await showDialog<bool>(
      context: contesto,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(context.l.modificheNonSincronizzate),
        content: SingleChildScrollView(
          child: Text(context.l.modificheNonSincronizzateTesto(errore)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l.chiudiComunque),
          ),
        ],
      ),
    );
    return chiudi == true ? AppExitResponse.exit : AppExitResponse.cancel;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Prima che il sistema sospenda o chiuda l'app (sul telefono succede
    // spesso), le modifiche fatte qui partono verso gli altri dispositivi.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(stato.sincronizza());
    }
    // I promemoria seguono ciò che si è cambiato ad app aperta.
    if (state == AppLifecycleState.paused) {
      unawaited(aggiornaPromemoria(stato));
    }
    if (state == AppLifecycleState.paused) _eraInPausa = true;
    if (widget.bloccoAutomatico) {
      if (state == AppLifecycleState.paused && !_bloccato) {
        _inBackgroundDa ??= widget.adesso();
      } else if (state == AppLifecycleState.resumed) {
        final da = _inBackgroundDa;
        _inBackgroundDa = null;
        if (da != null &&
            stato.protetto &&
            widget.adesso().difference(da) >= widget.attesaBlocco) {
          unawaited(_blocca());
        }
      }
    }
    if (state == AppLifecycleState.resumed) {
      final attuale = stato;
      unawaited(_backup(attuale));
      Future<void> allinea() async {
        await attuale.sincronizza();
        await attuale.db.generaRicorrentiFuoriAnnulla();
        await aggiornaPromemoria(attuale);
      }

      // L'indicazione solo dopo una vera pausa (telefono): sul computer si
      // torna qui a ogni cambio di finestra.
      unawaited(_eraInPausa ? attuale.riallinea(allinea) : allinea());
      _eraInPausa = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stato.removeListener(_aggiornaSchermo);
    if (_schermoImpostato ?? false) {
      unawaited(widget.schermoProtetto.imposta(false));
    }
    stato.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AmbitoStato(
      stato: stato,
      child: LinguaApp(
        scelta: widget.lingua,
        costruisci: (locale, risolvi) => MaterialApp(
          navigatorKey: _navigatore,
          scaffoldMessengerKey: _messaggi,
          title: 'DuckySaving',
          debugShowCheckedModeBanner: false,
          theme: temaDuckySaving(),
          locale: locale,
          localeResolutionCallback: risolvi,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: delegatiLocalizzazione,
          builder: (context, child) => conBarraDiStato(
            Colori.disposizione == Disposizione.classica
                ? Colori.barra
                : Colori.fondo,
            AmbitoLingua(child: child!),
          ),
          // Senza conti si propone il primo avvio; il primo conto creato porta
          // automaticamente alle schermate normali.
          // La chiave fa ripartire da capo le schermate quando cambia budget.
          home: Osserva<bool>(
            key: ObjectKey(stato),
            carica: (db) async =>
                await db.vuoto() && (await db.categorieOrdinate()).isEmpty,
            builder: (context, primoAvvio) => primoAvvio
                ? const Benvenuto()
                : BannerAggiornamento(
                    controllo: widget.controlloAggiornamento,
                    child: GestoreAnnulla(
                      key: ObjectKey(stato.db),
                      db: stato.db,
                      child: const Guscio(),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
