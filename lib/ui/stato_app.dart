// SPDX-License-Identifier: GPL-3.0-or-later
/// Stato condiviso dell'interfaccia: database, mese e conto mostrati.
library;

import '../l10n/contesto.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/filtro_report.dart';
import '../banche/sessione_condivisa.dart';
import '../core/mese.dart';
import '../dati/archivio_budget.dart';
import '../dati/database.dart';
import '../dati/dropbox.dart';
import '../dati/protezione.dart';
import '../dati/sincronizzazione.dart';
import 'banche/aggiorna_banche.dart';

enum Sezione {
  budget,
  transazioni,
  ricorrenti,
  report,
  importa,
  sincronizzazione,
  banche,
}

/// Apre un altro budget: l'app ricomincia da quello, nel mese indicato (di
/// norma il corrente). Per un budget protetto si può passare la chiave dei
/// dati già ricavata dalla password; altrimenti la password si chiede.
typedef ApriBudget = Future<void> Function(
  VoceBudget voce, {
  Mese? mese,
  Uint8List? chiave,
});

class StatoApp extends ChangeNotifier {
  StatoApp(
    this.db, {
    Mese? mese,
    this.archivio,
    this._budget,
    this._apriBudget,
    this._eliminaAperto,
    this._chiave,
  }) : _mese = mese ?? Mese.di(DateTime.now());

  final DatabaseDuckySaving db;

  /// Elenco dei budget del dispositivo; `null` quando l'app ha un database
  /// solo (nei test).
  final ArchivioBudget? archivio;

  VoceBudget? _budget;

  /// Il budget aperto, a cui appartiene [db].
  VoceBudget? get budget => _budget;

  final ApriBudget? _apriBudget;

  /// Vero quando si può passare a un altro budget.
  bool get budgetMultipli => archivio != null && _apriBudget != null;

  final Future<void> Function()? _eliminaAperto;

  /// Toglie il budget aperto da questo dispositivo e ne apre un altro.
  Future<void> eliminaBudgetAperto() async => await _eliminaAperto?.call();

  /// Chiude il budget aperto e apre [voce].
  Future<void> apriBudget(
    VoceBudget voce, {
    Mese? mese,
    Uint8List? chiave,
  }) async {
    final apri = _apriBudget;
    if (apri == null) return;
    await apri(voce, mese: mese, chiave: chiave);
  }

  Uint8List? _chiave;

  /// Chiave dei dati del budget aperto, se è protetto da password. Resta
  /// solo in memoria.
  Uint8List? get chiave => _chiave;

  /// Vero se il budget aperto è protetto da password.
  bool get protetto {
    final a = archivio;
    final b = _budget;
    return a != null && b != null && a.protetto(b);
  }

  /// Da chiamare dopo aver messo, cambiato o tolto la password del budget
  /// aperto.
  void protezioneCambiata(Uint8List? chiave) {
    _chiave = chiave;
    notifyListeners();
  }

  /// Aggiorna il nome del budget aperto dopo averlo rinominato.
  void budgetRinominato(VoceBudget voce) {
    if (voce.id != _budget?.id) return;
    _budget = voce;
    final sinc = _sinc;
    if (sinc != null) {
      // Il nuovo nome va nella cartella condivisa subito.
      sinc.nomeBudget = voce.nome;
      unawaited(sinc.sincronizza());
    }
    notifyListeners();
  }

  Mese _mese;
  Mese get mese => _mese;
  set mese(Mese valore) {
    if (valore == _mese) return;
    _mese = valore;
    notifyListeners();
  }

  /// Mesi affiancati nel Budget su desktop, da 1 a [massimoMesiAffiancati];
  /// se la finestra è stretta se ne mostrano meno.
  int _mesiAffiancati = 1;
  int get mesiAffiancati => _mesiAffiancati;
  set mesiAffiancati(int valore) {
    valore = valore.clamp(1, massimoMesiAffiancati);
    if (valore == _mesiAffiancati) return;
    _mesiAffiancati = valore;
    notifyListeners();
  }

  static const massimoMesiAffiancati = 3;

  FiltroReport _filtroReport = const FiltroReport();

  /// Filtri del Report (conti, categorie, beneficiari), uguali per tutte le
  /// schede. Restano finché l'app è aperta.
  FiltroReport get filtroReport => _filtroReport;
  set filtroReport(FiltroReport valore) {
    if (valore == _filtroReport) return;
    _filtroReport = valore;
    notifyListeners();
  }

  bool _avvisoConsensiNascosto = false;

  /// Avviso dei consensi bancari chiuso nel Budget: vale fino alla chiusura
  /// dell'app, non si salva.
  bool get avvisoConsensiNascosto => _avvisoConsensiNascosto;

  void nascondiAvvisoConsensi() {
    _avvisoConsensiNascosto = true;
    notifyListeners();
  }

  bool _avvisoPrevisioneNascosto = false;

  /// Avviso dei conti che vanno sotto zero chiuso nel Budget: vale fino alla
  /// chiusura dell'app, non si salva.
  bool get avvisoPrevisioneNascosto => _avvisoPrevisioneNascosto;

  void nascondiAvvisoPrevisione() {
    _avvisoPrevisioneNascosto = true;
    notifyListeners();
  }

  bool _previsioneRichiesta = false;

  /// Apre il Report sulla scheda Previsione (su desktop).
  void apriPrevisione() {
    _previsioneRichiesta = true;
    sezione = Sezione.report;
  }

  /// Vero, una volta sola, dopo [apriPrevisione]: lo legge il Report quando
  /// si apre.
  bool prendiPrevisioneRichiesta() {
    final richiesta = _previsioneRichiesta;
    _previsioneRichiesta = false;
    return richiesta;
  }

  /// Mese per cui è stato chiuso il promemoria di fine mese; si salva con il
  /// budget, se c'è un archivio.
  int? _promemoriaChiuso;

  bool promemoriaChiuso(Mese mese) {
    final a = archivio;
    final b = _budget;
    final salvato = a != null && b != null ? a.promemoriaChiuso(b) : null;
    return mese.chiave == (salvato ?? _promemoriaChiuso);
  }

  void chiudiPromemoria(Mese mese) {
    _promemoriaChiuso = mese.chiave;
    final a = archivio;
    final b = _budget;
    if (a != null && b != null) a.chiudiPromemoria(b, mese.chiave);
    notifyListeners();
  }

  Sezione _sezione = Sezione.budget;
  Sezione get sezione => _sezione;
  set sezione(Sezione valore) {
    if (valore == _sezione && _ricorrentiDelConto == null) return;
    _sezione = valore;
    _ricorrentiDelConto = null;
    notifyListeners();
  }

  String? _ricorrentiDelConto;

  /// Su desktop: nome del conto di cui l'area di contenuto mostra le
  /// ricorrenti (al posto del registro), con la barra laterale sempre visibile.
  String? get ricorrentiDelConto => _ricorrentiDelConto;

  void apriRicorrentiDelConto(String nomeConto) {
    _ricorrentiDelConto = nomeConto;
    _sezione = Sezione.transazioni;
    notifyListeners();
  }

  void chiudiRicorrentiDelConto() {
    if (_ricorrentiDelConto == null) return;
    _ricorrentiDelConto = null;
    notifyListeners();
  }

  String? _contoId;

  /// Conto mostrato in Transazioni; `null` finché l'utente non ne sceglie uno.
  String? get contoId => _contoId;

  bool _tuttiIConti = false;

  /// Vero quando Transazioni mostra il registro di tutti i conti insieme.
  bool get tuttiIConti => _tuttiIConti;

  bool _registroPerMese = false;

  /// Vero quando Transazioni mostra solo il mese scelto ([mese]).
  bool get registroPerMese => _registroPerMese;

  set registroPerMese(bool valore) {
    if (valore == _registroPerMese) return;
    _registroPerMese = valore;
    notifyListeners();
  }

  /// Il pulsante «Transazioni»: tutti i conti, solo per il mese scelto.
  void apriTransazioni() {
    _tuttiIConti = true;
    _registroPerMese = true;
    _soloSenzaCategoria = false;
    _meseSenzaCategoria = null;
    _ricorrentiDelConto = null;
    _sezione = Sezione.transazioni;
    notifyListeners();
  }

  /// Cambia il conto del registro dal menu dei filtri, senza toccare il mese:
  /// `null` per tutti i conti.
  void filtraConto(String? id) {
    if (id == null) {
      _tuttiIConti = true;
    } else {
      _contoId = id;
      _tuttiIConti = false;
    }
    notifyListeners();
  }

  void apriConto(String id) {
    _contoId = id;
    _tuttiIConti = false;
    _registroPerMese = false;
    _ricorrentiDelConto = null;
    _sezione = Sezione.transazioni;
    notifyListeners();
  }

  void apriTuttiIConti() {
    _tuttiIConti = true;
    _registroPerMese = false;
    _ricorrentiDelConto = null;
    _sezione = Sezione.transazioni;
    notifyListeners();
  }

  bool _soloSenzaCategoria = false;
  Mese? _meseSenzaCategoria;

  /// Vero se il registro mostra solo le uscite senza categoria.
  bool get soloSenzaCategoria => _soloSenzaCategoria;

  /// Se il filtro è limitato a un mese del budget, quel mese.
  Mese? get meseSenzaCategoria => _meseSenzaCategoria;

  /// Accende o spegne il filtro «senza categoria» (toglie anche il mese).
  void filtraSenzaCategoria(bool valore) {
    if (valore == _soloSenzaCategoria &&
        (valore || _meseSenzaCategoria == null)) {
      return;
    }
    _soloSenzaCategoria = valore;
    _meseSenzaCategoria = null;
    notifyListeners();
  }

  /// Apre il registro di tutti i conti con le uscite senza categoria di [mese].
  void apriSenzaCategoria(Mese mese) {
    _soloSenzaCategoria = true;
    _meseSenzaCategoria = mese;
    apriTuttiIConti();
  }

  /// Larghezza della barra laterale su desktop, cambiata trascinandone il
  /// bordo. È a parte dal resto dello stato perché durante il trascinamento
  /// deve ridisegnarsi solo la struttura, non le schermate.
  final larghezzaBarra = ValueNotifier<double>(larghezzaBarraPredefinita);

  /// Scarico dei movimenti dalle banche, condiviso da tasto e schermata.
  final aggiornatoreBanche = AggiornatoreBanche();

  static const larghezzaBarraPredefinita = 264.0;
  static const larghezzaBarraMinima = 220.0;
  static const larghezzaBarraMassima = 480.0;

  Sincronizzatore? _sinc;

  /// Sincronizzazione del budget aperto, se è attiva.
  Sincronizzatore? get sinc => _sinc;

  /// Avvia la sincronizzazione del budget aperto, se è attiva: un primo giro
  /// subito e poi i giri automatici. Non lancia mai errori: quelli della
  /// cartella finiscono nello stato del [Sincronizzatore].
  Future<void> avviaSinc() async {
    if (_chiuso) return;
    await _sinc?.chiudi();
    _sinc = null;
    erroreSinc = null;
    protezioneSincIllegibile = false;
    try {
      final info = await RegistroSinc(db).info();
      if (!info.attiva || _chiuso) return;
      var cartella = cartellaDa(info.cartella!, DropboxSalvato.richiedi);
      final a = archivio;
      final b = _budget;
      final protezione = a != null && b != null ? a.protezione(b) : null;
      // Protetto, ma il file della protezione è illeggibile.
      if (protezione == null && (_chiave != null || protetto)) {
        protezioneSincIllegibile = true;
        notifyListeners();
        return;
      }
      if (protezione != null) {
        // Un budget protetto non scrive mai nella cartella in chiaro.
        final chiave = _chiave;
        if (chiave == null) return;
        cartella = CartellaCifrata(
          cartella,
          cifrario: await Cifrario.da(chiave),
          chiave: chiave,
          protezione: protezione,
          protezioneCambiata: (p) async => a!.salvaProtezione(b!, p),
        );
      }
      if (_chiuso) return;
      final sinc = Sincronizzatore(
        db,
        cartella: cartella,
        nomeBudget: _budget?.nome,
        // Dropbox va interrogato via rete: giri meno frequenti.
        intervallo: info.cartella!.startsWith(prefissoDropbox)
            ? const Duration(minutes: 1)
            : const Duration(seconds: 30),
      );
      _sinc = sinc;
      notifyListeners();
      await sinc.avvia();
    } catch (e) {
      if (_chiuso) return;
      // Il budget resta usabile anche se la sincronizzazione non parte; il
      // motivo si vede nella schermata della sincronizzazione.
      erroreSinc = '$e';
      notifyListeners();
    }
  }

  /// Perché l'ultima [avviaSinc] non è partita (testo dell'errore), o `null`.
  String? erroreSinc;

  /// Vero se [avviaSinc] non è partita perché il file della protezione del
  /// budget non si legge.
  bool protezioneSincIllegibile = false;

  /// Accesso alla sessione della banca nella cartella condivisa; `null` se il
  /// budget non è sincronizzato. L'opzione può essere comunque spenta: lo dice
  /// [SessioneCondivisa.attiva].
  Future<SessioneCondivisa?> sessioneCondivisa() async {
    final cartella = _sinc?.cartella;
    if (cartella == null) return null;
    final info = await RegistroSinc(db).info();
    if (!info.attiva) return null;
    return SessioneCondivisa(
      cartella: cartella,
      budget: info.budgetId!,
      dispositivo: info.dispositivo!,
    );
  }

  /// Ferma la sincronizzazione del budget aperto (dopo averla disattivata).
  Future<void> fermaSinc() async {
    final sinc = _sinc;
    _sinc = null;
    notifyListeners();
    await sinc?.chiudi();
  }

  /// Un giro di sincronizzazione, se è attiva; da chiamare per esempio
  /// quando l'app torna in primo piano.
  Future<void> sincronizza() async => await _sinc?.sincronizza();

  /// Come [Sincronizzatore.scriviPrimaDiUscire]; `null` anche se il budget
  /// non è sincronizzato.
  Future<String?> scriviPrimaDiUscire() async =>
      await _sinc?.scriviPrimaDiUscire();

  /// Dopo quanto, all'apertura, si mostrano comunque i dati salvati qui: la
  /// rete lenta o assente non deve impedire di usare il budget.
  static const attesaMassimaDati = Duration(seconds: 10);

  bool _datiInArrivo = false;

  /// Vero all'apertura di un budget sincronizzato, finché non sono arrivate
  /// le modifiche degli altri dispositivi: gli importi salvati qui possono
  /// essere vecchi e non vanno mostrati.
  bool get datiInArrivo => _datiInArrivo;

  bool _aggiornamentoInCorso = false;

  /// Vero mentre l'apertura (o il ritorno in primo piano) si sta ancora
  /// allineando con gli altri dispositivi.
  bool get aggiornamentoInCorso => _aggiornamentoInCorso;

  Timer? _limiteAttesa;

  /// Vero se l'apertura ha superato [attesaMassimaDati]: si vedono i dati
  /// salvati qui, ma le modifiche degli altri non sono ancora arrivate.
  bool get aperturaInRitardo => _aggiornamentoInCorso && _attesaScaduta;
  bool _attesaScaduta = false;

  /// Esegue i [passi] di apertura del budget segnando [datiInArrivo] finché
  /// non finiscono, al massimo per [attesaMassimaDati]. Senza
  /// sincronizzazione non c'è niente da aspettare.
  Future<void> avvio(Future<void> Function() passi) async {
    _datiInArrivo = true;
    try {
      var sincronizzato = false;
      try {
        sincronizzato = (await RegistroSinc(db).info()).attiva;
      } catch (_) {
        // Come in [avviaSinc]: il budget resta usabile.
      }
      if (_chiuso) return;
      if (sincronizzato) {
        _aggiornamentoInCorso = true;
        _limiteAttesa = Timer(attesaMassimaDati, () {
          _attesaScaduta = true;
          _mostraDati();
        });
        notifyListeners();
      } else {
        _mostraDati();
      }
      await passi();
    } finally {
      _fineAggiornamento();
    }
  }

  /// Al ritorno in primo piano: i dati restano visibili, con l'indicazione
  /// che si stanno aggiornando, mentre si eseguono i [passi].
  Future<void> riallinea(Future<void> Function() passi) async {
    if (_chiuso || _sinc == null || _aggiornamentoInCorso) return passi();
    _aggiornamentoInCorso = true;
    notifyListeners();
    try {
      await passi();
    } finally {
      _fineAggiornamento();
    }
  }

  void _mostraDati() {
    if (_chiuso || !_datiInArrivo) return;
    _datiInArrivo = false;
    notifyListeners();
  }

  void _fineAggiornamento() {
    _limiteAttesa?.cancel();
    _attesaScaduta = false;
    if (_chiuso || (!_datiInArrivo && !_aggiornamentoInCorso)) return;
    _datiInArrivo = false;
    _aggiornamentoInCorso = false;
    notifyListeners();
  }

  bool _chiuso = false;

  @override
  void dispose() {
    _chiuso = true;
    _limiteAttesa?.cancel();
    larghezzaBarra.dispose();
    aggiornatoreBanche.dispose();
    unawaited(_sinc?.chiudi());
    super.dispose();
  }

  static StatoApp di(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AmbitoStato>()!.notifier!;

  /// Come [di], ma senza ricostruire il widget quando lo stato cambia: va
  /// usato nei gestori di eventi.
  static StatoApp leggi(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_AmbitoStato>()!.notifier!;
}

class AmbitoStato extends StatelessWidget {
  const AmbitoStato({super.key, required this.stato, required this.child});

  final StatoApp stato;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _AmbitoStato(notifier: stato, child: child);
}

class _AmbitoStato extends InheritedNotifier<StatoApp> {
  const _AmbitoStato({required super.notifier, required super.child});
}

/// Carica un dato dal database e lo ricarica a ogni modifica del database o
/// quando cambia [chiave].
class Osserva<T> extends StatefulWidget {
  const Osserva({
    super.key,
    required this.carica,
    required this.builder,
    this.chiave,
    this.caricamento,
  });

  final Future<T> Function(DatabaseDuckySaving db) carica;
  final Widget Function(BuildContext context, T dato) builder;
  final Object? chiave;

  /// Cosa mostrare finché il dato non è pronto; di norma una rotella.
  final Widget? caricamento;

  @override
  State<Osserva<T>> createState() => _OsservaState<T>();
}

class _OsservaState<T> extends State<Osserva<T>> {
  StreamSubscription<void>? _iscrizione;
  DatabaseDuckySaving? _db;
  T? _dato;
  bool _pronto = false;
  Object? _errore;
  int _richiesta = 0;

  /// Attesa che raggruppa le modifiche ravvicinate in una sola ricarica
  /// (un'importazione scrive una riga alla volta). Passato `_attesaMassima`
  /// dalla prima modifica si ricarica comunque, così durante una scrittura
  /// lunga la schermata si aggiorna ogni tanto.
  static const _attesa = Duration(milliseconds: 80);
  static const _attesaMassima = Duration(seconds: 1);
  Timer? _timer;
  DateTime? _primaModifica;

  void _modificato() {
    final adesso = DateTime.now();
    _primaModifica ??= adesso;
    _timer?.cancel();
    final inAttesa = adesso.difference(_primaModifica!);
    final resto = _attesaMassima - inAttesa;
    _timer = Timer(resto < _attesa ? Duration.zero : _attesa, () {
      _timer = null;
      _primaModifica = null;
      if (mounted) _ricarica();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = StatoApp.leggi(context).db;
    if (!identical(db, _db)) {
      _db = db;
      _iscrizione?.cancel();
      _iscrizione = db.modifiche().listen((_) => _modificato());
      _ricarica();
    }
  }

  @override
  void didUpdateWidget(Osserva<T> vecchio) {
    super.didUpdateWidget(vecchio);
    if (vecchio.chiave != widget.chiave) _ricarica();
  }

  Future<void> _ricarica() async {
    final numero = ++_richiesta;
    try {
      final dato = await widget.carica(_db!);
      if (!mounted || numero != _richiesta) return;
      setState(() {
        _dato = dato;
        _pronto = true;
        _errore = null;
      });
    } catch (e) {
      if (!mounted || numero != _richiesta) return;
      setState(() => _errore = e);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _iscrizione?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_errore != null) {
      return Center(child: Text(context.l.erroreLeggereDati('$_errore')));
    }
    if (!_pronto) {
      return widget.caricamento ??
          Center(
            child: CircularProgressIndicator(
              semanticsLabel: context.l.caricamentoInCorso,
            ),
          );
    }
    return widget.builder(context, _dato as T);
  }
}
