/// Finestre della password dei budget protetti (DECISIONI.md, voce 38).
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget.dart';
import '../dati/database.dart';
import '../dati/protezione.dart';
import 'tema.dart';

const _rosso = Color(0xFFB3261E);

/// Margini della finestra: su un telefono stretto lascia più spazio ai campi,
/// e la finestra resta al centro.
const _margineFinestra = EdgeInsets.symmetric(horizontal: 16, vertical: 24);

/// Larghezza del contenuto: [massima], ma mai oltre lo schermo meno i margini
/// e il riempimento della finestra (48 in tutto), così non esce dal centro.
double _larghezzaFinestra(BuildContext context, double massima) {
  final disponibile = MediaQuery.sizeOf(context).width - 32 - 48;
  return disponibile < massima ? disponibile : massima;
}

/// Testo per chi ha dimenticato la password.
const testoPasswordDimenticata =
    'La password non si può recuperare né reimpostare: non è salvata da '
    'nessuna parte, nemmeno nell\'app. Senza password i dati di questo '
    'budget restano illeggibili. Se l\'hai cambiata da poco, prova quella '
    'nuova anche su questo dispositivo.';

Future<void> mostraPasswordDimenticata(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Password dimenticata'),
        content: const SizedBox(
          width: 400,
          child: Text(testoPasswordDimenticata),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Ho capito'),
          ),
        ],
      ),
    );

/// Campo per una password, con l'occhio per mostrarla.
class CampoPassword extends StatefulWidget {
  const CampoPassword({
    super.key,
    required this.controller,
    required this.etichetta,
    this.errore,
    this.autofocus = false,
    this.onSubmitted,
    this.abilitato = true,
  });

  final TextEditingController controller;
  final String etichetta;
  final String? errore;
  final bool autofocus;
  final bool abilitato;
  final ValueChanged<String>? onSubmitted;

  @override
  State<CampoPassword> createState() => _CampoPasswordState();
}

class _CampoPasswordState extends State<CampoPassword> {
  bool _visibile = false;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    obscureText: !_visibile,
    autofocus: widget.autofocus,
    enabled: widget.abilitato,
    autocorrect: false,
    enableSuggestions: false,
    keyboardType: TextInputType.visiblePassword,
    decoration: InputDecoration(
      labelText: widget.etichetta,
      errorText: widget.errore,
      errorMaxLines: 3,
      suffixIcon: IconButton(
        tooltip: _visibile ? 'Nascondi' : 'Mostra',
        icon: Icon(_visibile ? Icons.visibility_off : Icons.visibility),
        onPressed: () => setState(() => _visibile = !_visibile),
      ),
    ),
    onSubmitted: widget.onSubmitted,
  );
}

/// Chiede la password del budget [nome] e la prova con [sblocca].
/// Restituisce la chiave dei dati, o `null` se si annulla.
Future<Uint8List?> chiediPasswordBudget(
  BuildContext context, {
  required String nome,
  required Future<Uint8List> Function(String password) sblocca,
  bool bloccante = false,
}) => showDialog<Uint8List>(
  context: context,
  barrierDismissible: !bloccante,
  // Blocco automatico: lo sfondo copre del tutto il budget.
  barrierColor: bloccante ? Theme.of(context).colorScheme.surface : null,
  builder: (_) => PopScope(
    canPop: !bloccante,
    child: _DialogoSblocco(nome: nome, sblocca: sblocca, bloccante: bloccante),
  ),
);

class _DialogoSblocco extends StatefulWidget {
  const _DialogoSblocco({
    required this.nome,
    required this.sblocca,
    required this.bloccante,
  });

  final String nome;
  final bool bloccante;
  final Future<Uint8List> Function(String password) sblocca;

  @override
  State<_DialogoSblocco> createState() => _DialogoSbloccoState();
}

class _DialogoSbloccoState extends State<_DialogoSblocco> {
  final _campo = TextEditingController();
  String? _errore;
  bool _inCorso = false;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  Future<void> _conferma() async {
    if (_inCorso || _campo.text.isEmpty) return;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      final chiave = await widget.sblocca(_campo.text);
      if (mounted) Navigator.pop(context, chiave);
    } on PasswordErrata {
      if (mounted) {
        setState(() {
          _errore = 'Password errata.';
          _inCorso = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errore = 'Non riesco ad aprire il budget: $e';
          _inCorso = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      'Password di "${widget.nome}"',
      style: stile(dimensione: 20, peso: 700, titolo: true),
    ),
    insetPadding: _margineFinestra,
    content: SizedBox(
      width: _larghezzaFinestra(context, 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CampoPassword(
            controller: _campo,
            etichetta: 'Password',
            errore: _errore,
            autofocus: true,
            abilitato: !_inCorso,
            onSubmitted: (_) => _conferma(),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => mostraPasswordDimenticata(context),
            child: const Text('Password dimenticata?'),
          ),
        ],
      ),
    ),
    actions: [
      if (!widget.bloccante)
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
      FilledButton(
        onPressed: _inCorso ? null : _conferma,
        child: _inCorso
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Caricamento in corso',
                ),
              )
            : const Text('Apri'),
      ),
    ],
  );
}

/// Chiede una password nuova (due volte) e, con [conVecchia], anche quella
/// attuale. [esegui] la usa e può lanciare [PasswordErrata] (password
/// attuale sbagliata); il suo risultato è restituito. `null` se si annulla.
Future<T?> chiediPasswordNuova<T>(
  BuildContext context, {
  required String titolo,
  required String spiegazione,
  required String azione,
  required bool conVecchia,
  bool conNuova = true,
  required Future<T> Function(String? vecchia, String? nuova) esegui,
}) => showDialog<T>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _DialogoPasswordNuova<T>(
    titolo: titolo,
    spiegazione: spiegazione,
    azione: azione,
    conVecchia: conVecchia,
    conNuova: conNuova,
    esegui: esegui,
  ),
);

class _DialogoPasswordNuova<T> extends StatefulWidget {
  const _DialogoPasswordNuova({
    required this.titolo,
    required this.spiegazione,
    required this.azione,
    required this.conVecchia,
    required this.conNuova,
    required this.esegui,
  });

  final String titolo;
  final String spiegazione;
  final String azione;
  final bool conVecchia;
  final bool conNuova;
  final Future<T> Function(String? vecchia, String? nuova) esegui;

  @override
  State<_DialogoPasswordNuova<T>> createState() =>
      _DialogoPasswordNuovaState<T>();
}

class _DialogoPasswordNuovaState<T> extends State<_DialogoPasswordNuova<T>> {
  final _vecchia = TextEditingController();
  final _nuova = TextEditingController();
  final _ripetuta = TextEditingController();
  String? _erroreVecchia;
  String? _erroreNuova;
  String? _errore;
  bool _inCorso = false;

  @override
  void dispose() {
    _vecchia.dispose();
    _nuova.dispose();
    _ripetuta.dispose();
    super.dispose();
  }

  Future<void> _conferma() async {
    if (_inCorso) return;
    final erroreNuova = widget.conNuova
        ? controllaPasswordNuova(_nuova.text, _ripetuta.text)
        : null;
    final erroreVecchia = widget.conVecchia && _vecchia.text.isEmpty
        ? 'Scrivi la password attuale.'
        : null;
    setState(() {
      _erroreNuova = erroreNuova;
      _erroreVecchia = erroreVecchia;
      _errore = null;
    });
    if (erroreNuova != null || erroreVecchia != null) return;
    setState(() => _inCorso = true);
    try {
      final esito = await widget.esegui(
        widget.conVecchia ? _vecchia.text : null,
        widget.conNuova ? _nuova.text : null,
      );
      if (mounted) Navigator.pop(context, esito);
    } on PasswordErrata {
      if (mounted) {
        setState(() {
          _erroreVecchia = 'Password errata.';
          _inCorso = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errore = 'Operazione non riuscita: $e';
          _inCorso = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.titolo,
      style: stile(dimensione: 20, peso: 700, titolo: true),
    ),
    insetPadding: _margineFinestra,
    content: SizedBox(
      width: _larghezzaFinestra(context, 440),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.spiegazione,
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 12),
            if (widget.conVecchia)
              CampoPassword(
                controller: _vecchia,
                etichetta: 'Password attuale',
                errore: _erroreVecchia,
                autofocus: true,
                abilitato: !_inCorso,
              ),
            if (widget.conNuova) ...[
              CampoPassword(
                controller: _nuova,
                etichetta: 'Password nuova',
                autofocus: !widget.conVecchia,
                abilitato: !_inCorso,
              ),
              CampoPassword(
                controller: _ripetuta,
                etichetta: 'Ripeti la password nuova',
                errore: _erroreNuova,
                abilitato: !_inCorso,
                onSubmitted: (_) => _conferma(),
              ),
            ],
            if (_errore != null) ...[
              const SizedBox(height: 12),
              Text(_errore!, style: stile(dimensione: 13, colore: _rosso)),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _inCorso ? null : () => Navigator.pop(context),
        child: const Text('Annulla'),
      ),
      FilledButton(
        onPressed: _inCorso ? null : _conferma,
        child: _inCorso
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Caricamento in corso',
                ),
              )
            : Text(widget.azione),
      ),
    ],
  );
}

/// Schermata d'avvio quando l'ultimo budget aperto è protetto: chiede la
/// password, oppure lascia aprire un altro budget.
class SbloccoAvvio extends StatefulWidget {
  const SbloccoAvvio({
    super.key,
    required this.archivio,
    required this.budget,
    required this.apri,
  });

  final ArchivioBudget archivio;
  final VoceBudget budget;

  /// Avvia l'app sul budget [voce], aperto in [db].
  final void Function(
    VoceBudget voce,
    DatabaseDuckySaving db,
    Uint8List? chiave,
  )
  apri;

  @override
  State<SbloccoAvvio> createState() => _SbloccoAvvioState();
}

class _SbloccoAvvioState extends State<SbloccoAvvio> {
  final _campo = TextEditingController();
  late VoceBudget _budget = widget.budget;
  List<VoceBudget> _altri = const [];
  String? _errore;
  bool _inCorso = false;

  @override
  void initState() {
    super.initState();
    widget.archivio.elenco().then((voci) {
      if (mounted) setState(() => _altri = voci);
    });
  }

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  Future<void> _sblocca() async {
    if (_inCorso || _campo.text.isEmpty) return;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      final chiave = await widget.archivio.sblocca(_budget, _campo.text);
      final db = await widget.archivio.apriConChiave(_budget, chiave);
      await widget.archivio.segnaAperto(_budget);
      widget.apri(_budget, db, chiave);
    } on PasswordErrata {
      setState(() {
        _errore = 'Password errata.';
        _inCorso = false;
      });
    } catch (e) {
      setState(() {
        _errore = 'Non riesco ad aprire il budget: $e';
        _inCorso = false;
      });
    }
  }

  Future<void> _scegli(VoceBudget voce) async {
    if (widget.archivio.protetto(voce)) {
      setState(() {
        _budget = voce;
        _errore = null;
        _campo.clear();
      });
      return;
    }
    await widget.archivio.segnaAperto(voce);
    widget.apri(voce, widget.archivio.apri(voce), null);
  }

  @override
  Widget build(BuildContext context) {
    final altri = [
      for (final v in _altri)
        if (v.id != _budget.id) v,
    ];
    return MaterialApp(
      title: 'DuckySaving',
      debugShowCheckedModeBanner: false,
      theme: temaDuckySaving(),
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Riquadro(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 40,
                          color: Colori.accento,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _budget.nome,
                          textAlign: TextAlign.center,
                          style: stile(dimensione: 22, peso: 700, titolo: true),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Questo budget è protetto da password.',
                          textAlign: TextAlign.center,
                          style: stile(colore: Colori.testoTenue),
                        ),
                        const SizedBox(height: 16),
                        CampoPassword(
                          controller: _campo,
                          etichetta: 'Password',
                          errore: _errore,
                          autofocus: true,
                          abilitato: !_inCorso,
                          onSubmitted: (_) => _sblocca(),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _inCorso ? null : _sblocca,
                          child: _inCorso
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    semanticsLabel: 'Caricamento in corso',
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Apri'),
                        ),
                        TextButton(
                          onPressed: () => mostraPasswordDimenticata(context),
                          child: const Text('Password dimenticata?'),
                        ),
                        if (altri.isNotEmpty) ...[
                          const Divider(height: 32),
                          Text(
                            'OPPURE APRI UN ALTRO BUDGET',
                            style: stileIntestazione,
                          ),
                          for (final v in altri)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                widget.archivio.protetto(v)
                                    ? Icons.lock_outline
                                    : Icons.account_balance_wallet_outlined,
                                color: Colori.testoTenue,
                              ),
                              title: Text(v.nome),
                              enabled: !_inCorso,
                              onTap: () => _scegli(v),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
