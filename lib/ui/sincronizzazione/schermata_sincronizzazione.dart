/// Sezione "Sincronizzazione": collega il budget aperto a una cartella
/// condivisa (di norma dentro Dropbox) e mostra come sta andando.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../dati/archivio_budget.dart';
import '../../dati/cartelle_budget.dart';
import '../../dati/dropbox.dart';
import '../../dati/protezione.dart';
import '../../dati/sincronizzazione.dart';
import '../password.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'avviso_eliminato.dart';
import 'ricerca_budget.dart';
import 'scarico_budget.dart';
import 'sfoglia_dropbox.dart';

/// Vero dove la sincronizzazione tramite cartella funziona: su Android i
/// client di Dropbox non tengono cartelle sincronizzate normali.
bool get cartellaDisponibile => !Platform.isAndroid && !Platform.isIOS;

/// Vero dove ci si collega a Dropbox con le sue API (Android).
bool get dropboxDisponibile => forzaDropbox ?? Platform.isAndroid;

/// Solo per i test: finge di essere su Android.
@visibleForTesting
bool? forzaDropbox;

/// Vero dove si può sincronizzare in un modo o nell'altro.
bool get sincronizzazioneDisponibile =>
    cartellaDisponibile || dropboxDisponibile;

/// Cartella condivisa come la vede l'utente.
String _nomeCartella(String valore) => valore.startsWith(prefissoDropbox)
    ? 'Dropbox: ${valore.substring(prefissoDropbox.length)}'
    : valore;

/// Percorso della cartella scelta nella finestra di sistema, senza la barra
/// finale che l'indirizzo di una cartella porta con sé (la radice la tiene).
@visibleForTesting
String percorsoScelto(Uri cartella, {bool? windows}) {
  final suWindows = windows ?? Platform.isWindows;
  final percorso = cartella.toFilePath(windows: suWindows);
  final barra = suWindows ? r'\' : '/';
  if (!percorso.endsWith(barra)) return percorso;
  final senza = percorso.substring(0, percorso.length - 1);
  return senza.isEmpty || senza.endsWith(':') ? percorso : senza;
}

/// Se l'utente ha scelto la sottocartella di un budget invece della cartella
/// che le contiene, si risale di un livello.
String _cartellaPrincipale(String percorso) {
  if (File('$percorso${Platform.pathSeparator}budget.json').existsSync()) {
    return Directory(percorso).parent.path;
  }
  return percorso;
}

String _oraBreve(DateTime d) {
  final oggi = DateTime.now();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  if (d.year == oggi.year && d.month == oggi.month && d.day == oggi.day) {
    return 'oggi alle $hh:$mm';
  }
  return 'il ${d.day}/${d.month}/${d.year} alle $hh:$mm';
}

class SchermataSincronizzazione extends StatelessWidget {
  const SchermataSincronizzazione({super.key});

  @override
  Widget build(BuildContext context) {
    // Attivandola o fermandola cambia il sincronizzatore: si rilegge lo stato.
    final sinc = StatoApp.di(context).sinc;
    return LayoutBuilder(
      builder: (context, vincoli) {
        final largo = vincoli.maxWidth >= 640;
        return Scaffold(
          appBar: largo
              ? null
              : AppBar(
                  title: Text(
                    'Sincronizzazione',
                    style: stile(dimensione: 20, peso: 700, titolo: true),
                  ),
                ),
          body: Osserva<InfoSinc>(
            chiave: sinc,
            carica: (db) => RegistroSinc(db).info(),
            builder: (context, info) => ListView(
              padding: largo
                  ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
                  : const EdgeInsets.all(16),
              children: [
                if (largo) ...[
                  Text(
                    'Sincronizzazione',
                    style: stile(dimensione: 26, peso: 700, titolo: true),
                  ),
                  const SizedBox(height: 16),
                ],
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: !sincronizzazioneDisponibile
                      ? const _SoloDesktop()
                      : info.attiva
                      ? _Attiva(info: info)
                      : dropboxDisponibile
                      ? const _NonAttivaDropbox()
                      : const _NonAttiva(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Paragrafo extends StatelessWidget {
  const _Paragrafo(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(testo, style: stile(dimensione: 14, colore: Colori.testoTenue)),
  );
}

class _SoloDesktop extends StatelessWidget {
  const _SoloDesktop();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Paragrafo(
        'La sincronizzazione funziona su Windows e Linux (attraverso una '
        'cartella di Dropbox) e su Android (collegandosi a Dropbox).',
      ),
    ],
  );
}

class _NonAttiva extends StatefulWidget {
  const _NonAttiva();

  @override
  State<_NonAttiva> createState() => _NonAttivaState();
}

class _NonAttivaState extends State<_NonAttiva> {
  bool _inCorso = false;
  String? _errore;

  Future<void> _attiva() async {
    final stato = StatoApp.leggi(context);
    final scelta = await FilePicker.pickDirectory(
      dialogTitle: 'Cartella condivisa per DuckySaving',
    );
    if (scelta == null) return;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      final cartella = _cartellaPrincipale(percorsoScelto(scelta));
      await RegistroSinc(stato.db).attiva(cartella);
      await stato.avviaSinc();
    } catch (e) {
      if (mounted) {
        setState(() => _errore = 'Non riesco a usare la cartella: $e');
      }
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Paragrafo(
          'Per usare questo budget su più computer, scegli una cartella dentro '
          'Dropbox (per esempio "Dropbox/DuckySaving"). DuckySaving ci scrive '
          'le modifiche di questo computer e legge quelle degli altri: ognuno '
          'tiene i suoi dati e funziona anche senza rete.',
        ),
        const _Paragrafo(
          'La stessa cartella può contenere più budget: ognuno ha la sua '
          'sottocartella.',
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: _inCorso ? null : _attiva,
              icon: const Icon(Icons.folder_shared_outlined, size: 18),
              label: Text(
                'Sincronizza "${stato.budget?.nome ?? 'questo budget'}"',
              ),
            ),
            if (stato.budgetMultipli)
              OutlinedButton.icon(
                onPressed: _inCorso ? null : () => apriBudgetCondiviso(context),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: const Text('Apri un budget già condiviso'),
              ),
          ],
        ),
        if (_errore != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _errore!,
              style: stile(dimensione: 13, colore: const Color(0xFFB3261E)),
            ),
          ),
      ],
    );
  }
}

class _NonAttivaDropbox extends StatefulWidget {
  const _NonAttivaDropbox();

  @override
  State<_NonAttivaDropbox> createState() => _NonAttivaDropboxState();
}

class _NonAttivaDropboxState extends State<_NonAttivaDropbox> {
  final _chiave = TextEditingController(text: chiaveAppPredefinita);
  final _codice = TextEditingController();
  final _cartella = TextEditingController(text: 'DuckySaving');
  ConnessioneDropbox? _connessione;
  bool _letto = false;
  bool _inCorso = false;
  bool _attesaCodice = false;
  String? _verifica;
  String? _errore;

  @override
  void initState() {
    super.initState();
    DropboxSalvato.corrente().then((c) {
      if (mounted) {
        setState(() {
          _connessione = c;
          _letto = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _chiave.dispose();
    _codice.dispose();
    _cartella.dispose();
    super.dispose();
  }

  Future<void> _esegui(Future<void> Function() lavoro, String errore) async {
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      await lavoro();
    } on ErroreDropbox catch (e) {
      if (mounted) setState(() => _errore = e.messaggio);
    } catch (e) {
      if (mounted) setState(() => _errore = '$errore: $e');
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  Future<void> _apriDropbox() async {
    final chiave = _chiave.text.trim();
    if (chiave.isEmpty) {
      setState(() => _errore = 'Scrivi prima la chiave dell\'app Dropbox.');
      return;
    }
    await _esegui(() async {
      final v = ConnessioneDropbox.nuovaVerifica();
      final aperto = await launchUrl(
        ConnessioneDropbox.indirizzoAutorizzazione(chiave, v.impronta),
        mode: LaunchMode.externalApplication,
      );
      if (!aperto) {
        throw ErroreDropbox('Non riesco ad aprire il browser.');
      }
      if (mounted) {
        setState(() {
          _verifica = v.verifica;
          _attesaCodice = true;
        });
      }
    }, 'Non riesco ad aprire Dropbox');
  }

  Future<void> _confermaCodice() async {
    final codice = _codice.text.trim();
    if (codice.isEmpty || _verifica == null) {
      setState(() => _errore = 'Incolla il codice mostrato da Dropbox.');
      return;
    }
    await _esegui(() async {
      final c = await ConnessioneDropbox.collega(
        chiaveApp: _chiave.text.trim(),
        codice: codice,
        verifica: _verifica!,
      );
      await DropboxSalvato.imposta(c);
      if (mounted) {
        setState(() {
          _connessione = c;
          _attesaCodice = false;
          _verifica = null;
          _codice.clear();
        });
      }
    }, 'Non riesco a collegare Dropbox');
  }

  Future<void> _scollega() async {
    await DropboxSalvato.scollega();
    if (mounted) setState(() => _connessione = null);
  }

  Future<void> _sfoglia() async {
    final scelta = await sfogliaDropbox(context);
    if (scelta != null && mounted) _cartella.text = scelta.substring(1);
  }

  Future<void> _attiva() async {
    final stato = StatoApp.leggi(context);
    final percorso = percorsoDropbox(_cartella.text);
    if (percorso.isEmpty) {
      setState(() => _errore = 'Scrivi il nome della cartella di Dropbox.');
      return;
    }
    await _esegui(() async {
      // Prova subito l'accesso: così un errore si vede qui.
      await _connessione!.elenca(percorso);
      await RegistroSinc(stato.db).attiva('$prefissoDropbox$percorso');
      await stato.avviaSinc();
    }, 'Non riesco a usare la cartella');
  }

  Widget _campo(TextEditingController c, String etichetta, {String? aiuto}) =>
      TextField(
        controller: c,
        enabled: !_inCorso,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: etichetta,
          helperText: aiuto,
          border: const OutlineInputBorder(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    if (!_letto) return const SizedBox(height: 24);
    final collegato = _connessione != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!collegato) ...[
          const _Paragrafo(
            'Per usare questo budget anche sui computer, DuckySaving si '
            'collega al tuo Dropbox. Non serve la password: Dropbox ti chiede '
            'il permesso nel browser. La chiave dell\'app è già inserita: tocca '
            '"Collega Dropbox".',
          ),
          _campo(_chiave, 'Chiave dell\'app Dropbox'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _inCorso ? null : _apriDropbox,
            icon: const Icon(Icons.link, size: 18),
            label: const Text('Collega Dropbox'),
          ),
          if (_attesaCodice) ...[
            const SizedBox(height: 16),
            const _Paragrafo(
              'Nel browser tocca "Consenti" e copia il codice che Dropbox '
              'mostra, poi torna qui e incollalo.',
            ),
            _campo(_codice, 'Codice di Dropbox'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _inCorso ? null : _confermaCodice,
              child: const Text('Conferma'),
            ),
          ],
        ] else ...[
          const _Paragrafo(
            'Dropbox è collegato. Scegli la cartella dove stanno i budget '
            'condivisi: sui computer è la stessa cartella dentro Dropbox. '
            'Ognuno tiene i suoi dati e funziona anche senza rete.',
          ),
          _campo(
            _cartella,
            'Cartella di Dropbox',
            aiuto: 'Per esempio DuckySaving: la crea se non c\'è.',
          ),
          TextButton.icon(
            onPressed: _inCorso ? null : _sfoglia,
            icon: const Icon(Icons.folder_open, size: 18),
            label: const Text('Sfoglia Dropbox'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: _inCorso ? null : _attiva,
                icon: const Icon(Icons.cloud_sync_outlined, size: 18),
                label: Text(
                  'Sincronizza "${stato.budget?.nome ?? 'questo budget'}"',
                ),
              ),
              if (stato.budgetMultipli)
                OutlinedButton.icon(
                  onPressed: _inCorso
                      ? null
                      : () => apriBudgetCondiviso(context),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Apri un budget già condiviso'),
                ),
              TextButton(
                onPressed: _inCorso ? null : _scollega,
                child: const Text('Scollega Dropbox'),
              ),
            ],
          ),
        ],
        if (_inCorso)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        if (_errore != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _errore!,
              style: stile(dimensione: 13, colore: const Color(0xFFB3261E)),
            ),
          ),
      ],
    );
  }
}

class _Attiva extends StatelessWidget {
  const _Attiva({required this.info});

  final InfoSinc info;

  Future<void> _disattiva(BuildContext context) async {
    final stato = StatoApp.leggi(context);
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Smettere di sincronizzare?'),
        content: const Text(
          'Il budget resta su questo computer com\'è ora. Le modifiche fatte '
          'qui non arriveranno più agli altri dispositivi, e viceversa, '
          'finché non riattivi la sincronizzazione.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Smetti'),
          ),
        ],
      ),
    );
    if (conferma != true) return;
    await RegistroSinc(stato.db).disattiva();
    await stato.fermaSinc();
  }

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final sinc = stato.sinc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Riquadro(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CARTELLA CONDIVISA', style: stileIntestazione),
                const SizedBox(height: 4),
                SelectableText(
                  _nomeCartella(info.cartella ?? ''),
                  style: stile(peso: 600),
                ),
                if (stato.protetto) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: Colori.testoTenue,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Budget protetto da password: i file nella '
                          'cartella condivisa sono cifrati.',
                          style: stile(colore: Colori.testoTenue),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (sinc == null)
                  Text(
                    'La sincronizzazione partirà alla prossima apertura.',
                    style: stile(colore: Colori.testoTenue),
                  )
                else
                  ListenableBuilder(
                    listenable: sinc.stato,
                    builder: (context, _) => _StatoGiro(stato: sinc.stato),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    if (sinc != null)
                      FilledButton.icon(
                        onPressed: () => sinc.sincronizza(),
                        icon: const Icon(Icons.sync, size: 18),
                        label: const Text('Sincronizza ora'),
                      ),
                    OutlinedButton(
                      onPressed: () => _disattiva(context),
                      child: const Text('Smetti di sincronizzare'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('ALTRI DISPOSITIVI', style: stileIntestazione),
        const SizedBox(height: 8),
        _AltriDispositivi(info: info),
        const SizedBox(height: 24),
        _Paragrafo(
          dropboxDisponibile
              ? 'Per aprire questo budget su un computer: installa DuckySaving '
                    'e Dropbox, apri "I miei budget", scegli "Apri un budget '
                    'condiviso" e indica la cartella di Dropbox che vedi qui '
                    'sopra.'
              : 'Per aprire questo budget su un altro computer: installa '
                    'DuckySaving, apri "I miei budget" e scegli "Apri un '
                    'budget condiviso", indicando la stessa cartella di '
                    'Dropbox.',
        ),
      ],
    );
  }
}

class _StatoGiro extends StatelessWidget {
  const _StatoGiro({required this.stato});

  final StatoSinc stato;

  @override
  Widget build(BuildContext context) {
    if (stato.inCorso) {
      return Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              semanticsLabel: 'Caricamento in corso',
            ),
          ),
          const SizedBox(width: 8),
          Text('Sincronizzazione in corso…', style: stile()),
        ],
      );
    }
    if (stato.eliminato) return const AvvisoBudgetEliminato();
    if (stato.errore != null) {
      return Text(
        'Ultimo tentativo non riuscito: ${stato.errore}',
        style: stile(colore: const Color(0xFFB3261E)),
      );
    }
    final ultima = stato.ultima;
    return Row(
      children: [
        const Icon(Icons.check_circle, color: Colori.accento, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            ultima == null
                ? 'In attesa del primo giro'
                : 'Allineato ${_oraBreve(ultima)}',
            style: stile(),
          ),
        ),
      ],
    );
  }
}

class _AltriDispositivi extends StatefulWidget {
  const _AltriDispositivi({required this.info});

  final InfoSinc info;

  @override
  State<_AltriDispositivi> createState() => _AltriDispositiviState();
}

class _AltriDispositiviState extends State<_AltriDispositivi> {
  Future<List<AltroDispositivo>>? _elenco;
  StatoSinc? _stato;
  bool _eraInCorso = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stato = StatoApp.leggi(context).sinc?.stato;
    if (!identical(stato, _stato)) {
      _stato?.removeListener(_cambiato);
      _stato = stato;
      _stato?.addListener(_cambiato);
    }
    _elenco ??= _carica();
  }

  @override
  void dispose() {
    _stato?.removeListener(_cambiato);
    super.dispose();
  }

  // A fine giro i file degli altri dispositivi possono essere cambiati (su
  // Android il primo elenco arriva spesso prima del primo giro).
  void _cambiato() {
    final inCorso = _stato?.inCorso ?? false;
    final finito = _eraInCorso && !inCorso;
    _eraInCorso = inCorso;
    if (finito && mounted) setState(() => _elenco = _carica());
  }

  Future<List<AltroDispositivo>> _carica() {
    final stato = StatoApp.leggi(context);
    // Per un budget protetto i file sono cifrati: si leggono attraverso la
    // cartella della sincronizzazione in corso.
    final cartella =
        stato.sinc?.cartella ??
        (stato.protetto
            ? null
            : cartellaDa(widget.info.cartella!, DropboxSalvato.richiedi));
    if (cartella == null) return Future.value(const <AltroDispositivo>[]);
    return RegistroSinc(stato.db).altriDispositivi(cartella);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<AltroDispositivo>>(
    future: _elenco,
    builder: (context, dati) {
      if (dati.hasError) {
        return const _Paragrafo(
          'Non riesco a leggere l\'elenco degli altri dispositivi: '
          'riprova dopo "Sincronizza ora".',
        );
      }
      final altri = dati.data;
      if (altri == null) return const SizedBox(height: 24);
      if (altri.isEmpty) {
        return const _Paragrafo(
          'Nessun altro dispositivo ancora: le modifiche di questo '
          'dispositivo sono già nella cartella e aspettano il prossimo.',
        );
      }
      return Riquadro(
        child: Column(
          children: [
            for (final a in altri)
              ListTile(
                leading: const Icon(Icons.computer_outlined),
                title: Text(a.nome),
                subtitle: a.aggiornato == null
                    ? null
                    : Text('Ultima modifica ${_oraBreve(a.aggiornato!)}'),
              ),
          ],
        ),
      );
    },
  );
}

/// Apre un budget che un altro computer ha già messo nella cartella
/// condivisa: lo crea su questo dispositivo, lo riempie con i registri e lo
/// apre.
Future<void> apriBudgetCondiviso(BuildContext context) async {
  final stato = StatoApp.leggi(context);
  final archivio = stato.archivio;
  if (archivio == null) return;
  final messaggi = ScaffoldMessenger.maybeOf(context);
  void avvisa(String testo) =>
      messaggi?.showSnackBar(SnackBar(content: Text(testo)));

  final String percorso;
  final CartellaSinc cartella;
  if (dropboxDisponibile) {
    if (await DropboxSalvato.corrente() == null) {
      avvisa('Collega prima Dropbox da Sincronizzazione.');
      return;
    }
    if (!context.mounted) return;
    final scritto = await _chiediCartellaDropbox(context);
    final nome = percorsoDropbox(scritto ?? '');
    if (nome.isEmpty || !context.mounted) return;
    percorso = '$prefissoDropbox$nome';
    cartella = cartellaDa(percorso, DropboxSalvato.richiedi);
  } else {
    final scelta = await FilePicker.pickDirectory(
      dialogTitle: 'Cartella condivisa di DuckySaving',
    );
    if (scelta == null || !context.mounted) return;
    percorso = _cartellaPrincipale(percorsoScelto(scelta));
    cartella = CartellaPerId(CartellaLocale(percorso));
  }
  final condivisi = await cercaBudgetCondivisi(
    context,
    cartella: percorso.startsWith(prefissoDropbox)
        ? percorso.substring(prefissoDropbox.length)
        : percorso,
    cerca: () => RegistroSinc.budgetCondivisi(cartella),
  );
  if (condivisi == null || !context.mounted) return;
  // Budget con lo stesso nome si distinguono dall'inizio dell'id.
  final visti = <String>{};
  final ripetuti = <String>{};
  for (final c in condivisi) {
    if (!visti.add(c.nome.toLowerCase())) ripetuti.add(c.nome.toLowerCase());
  }
  bool nomeRipetuto(BudgetCondiviso b) =>
      ripetuti.contains(b.nome.toLowerCase());
  final budget = condivisi.length == 1
      ? condivisi.single
      : await showDialog<BudgetCondiviso>(
          context: context,
          builder: (c) => SimpleDialog(
            title: const Text('Quale budget?'),
            children: [
              for (final b in condivisi)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, b),
                  // I budget protetti hanno il nome nascosto e quelli con
                  // lo stesso nome si equivalgono: si distinguono
                  // dall'inizio dell'id.
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.protetto || nomeRipetuto(b)
                              ? '${b.nome} (${b.id.substring(0, 8)})'
                              : b.nome,
                        ),
                      ),
                      if (b.aggiornato != null) ...[
                        const SizedBox(width: 16),
                        Text(
                          'agg. ${_oraBreve(b.aggiornato!)}',
                          style: Theme.of(c).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
  if (budget == null || !context.mounted) return;

  // Un budget protetto: prima la password, poi il nome vero.
  var nome = budget.nome;
  Uint8List? chiave;
  CartellaSinc daLeggere = cartella;
  final protezione = budget.protezione;
  if (protezione != null) {
    chiave = await chiediPasswordBudget(
      context,
      nome: 'budget condiviso',
      sblocca: protezione.sblocca,
    );
    if (chiave == null || !context.mounted) return;
    final cifrata = CartellaCifrata(
      cartella,
      cifrario: await Cifrario.da(chiave),
      chiave: chiave,
      protezione: protezione,
    );
    daLeggere = cifrata;
    try {
      final j = jsonDecode(await cifrata.leggi(budget.id, 'budget.json') ?? '');
      if (j case {'nome': final String n}) nome = n;
    } catch (_) {
      // Nome illeggibile: resta quello generico.
    }
  }

  // Se questo budget è già sul dispositivo si apre quello, senza copie.
  if (!context.mounted) return;
  final aperto = stato.budget;
  final gia = await archivio.riprendiCondiviso(
    budget.id,
    percorso,
    chiave: chiave,
    aperto: aperto,
    dbAperto: aperto == null ? null : stato.db,
  );
  if (gia != null) {
    if (!context.mounted) return;
    avvisa('"${gia.nome}" è già su questo dispositivo: apro quello.');
    if (gia.id == aperto?.id) {
      await stato.avviaSinc();
    } else {
      await stato.apriBudget(gia, chiave: chiave);
    }
    return;
  }

  // Un budget locale con lo stesso nome ma non collegato a questo: si chiede
  // prima di creare la copia «(2)», senza toccare quello che c'è.
  final omonimo = (await archivio.elenco()).any(
    (v) => v.nome.toLowerCase() == nome.trim().toLowerCase(),
  );
  if (omonimo) {
    if (!context.mounted) return;
    final prosegui = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Esiste già un budget con questo nome'),
        content: Text(
          'Su questo dispositivo c\'è già un budget «$nome» non collegato a '
          'questo della cartella condivisa. Il tuo budget non viene toccato: '
          'quello della cartella si apre come copia separata, per esempio '
          '«$nome (2)». Se erano lo stesso budget, poi elimina il doppione '
          'da «I miei budget».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Apri come copia'),
          ),
        ],
      ),
    );
    if (!(prosegui ?? false) || !context.mounted) return;
  }

  // Il nome dev'essere diverso da quelli dei budget già presenti. Se lo
  // scarico fallisce (per esempio senza rete) il budget a metà si elimina,
  // così "Riprova" riparte da zero.
  if (!context.mounted) return;
  VoceBudget? voce;
  final scaricato = await scaricaBudgetCondiviso(
    context,
    nome: nome,
    scarica: () async {
      for (var n = 1; voce == null; n++) {
        try {
          voce = await archivio.crea(n == 1 ? nome : '$nome ($n)');
        } on NomeBudgetNonValido {
          if (n > 50) rethrow;
        }
      }
      final creata = voce!;
      try {
        if (protezione != null) archivio.salvaProtezione(creata, protezione);
        final db = await archivio.apriConChiave(creata, chiave);
        try {
          final registro = RegistroSinc(db);
          await registro.attiva(percorso, budgetId: budget.id);
          await registro.ricevi(daLeggere);
        } finally {
          await db.close();
        }
      } catch (_) {
        voce = null;
        try {
          await archivio.elimina(creata);
        } catch (_) {
          // Resta un budget vuoto: si elimina da "I miei budget".
        }
        rethrow;
      }
    },
  );
  final creata = voce;
  if (!scaricato || creata == null || !context.mounted) return;
  await stato.apriBudget(creata, chiave: chiave);
}

/// Chiede il nome della cartella di Dropbox che contiene i budget condivisi.
Future<String?> _chiediCartellaDropbox(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (_) => const DialogoCartellaDropbox(),
    );

/// Finestra che chiede la cartella di Dropbox. Il campo di testo vive con la
/// finestra: va liberato solo quando la finestra sparisce davvero, dopo
/// l'animazione di chiusura, non appena si tocca "Cerca".
class DialogoCartellaDropbox extends StatefulWidget {
  const DialogoCartellaDropbox({super.key});

  @override
  State<DialogoCartellaDropbox> createState() => _DialogoCartellaDropboxState();
}

class _DialogoCartellaDropboxState extends State<DialogoCartellaDropbox> {
  final _campo = TextEditingController(text: 'DuckySaving');

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  /// La cartella scelta sfogliando si usa subito, come "Cerca".
  Future<void> _sfoglia() async {
    final scelta = await sfogliaDropbox(context);
    if (scelta != null && mounted) Navigator.pop(context, scelta);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cartella di Dropbox'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _campo,
          decoration: const InputDecoration(
            helperText: 'La cartella dei budget condivisi',
          ),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _sfoglia,
          icon: const Icon(Icons.folder_open, size: 18),
          label: const Text('Sfoglia Dropbox'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annulla'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _campo.text),
        child: const Text('Cerca'),
      ),
    ],
  );
}
