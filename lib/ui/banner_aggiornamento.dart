// SPDX-License-Identifier: GPL-3.0-or-later
/// Avviso discreto in cima all'app quando esiste una versione più recente,
/// e interruttore per il controllo nella schermata Altro.
library;

import '../l10n/contesto.dart';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../aggiornamento/aggiornamento.dart';
import 'tema.dart';

typedef ControlloAggiornamento = Future<Aggiornamento?> Function();

class BannerAggiornamento extends StatefulWidget {
  const BannerAggiornamento({
    super.key,
    required this.controllo,
    this.piuTardi = rimandaAggiornamento,
    required this.child,
  });

  /// Senza controllo (null) non si fa nulla.
  final ControlloAggiornamento? controllo;

  /// Ricorda la scelta "Più tardi" (niente avviso fino a domani).
  final Future<void> Function() piuTardi;
  final Widget child;

  @override
  State<BannerAggiornamento> createState() => _BannerAggiornamentoState();
}

class _BannerAggiornamentoState extends State<BannerAggiornamento>
    with WidgetsBindingObserver {
  Aggiornamento? _nuovo;
  bool _nascosto = false;

  /// Vero dopo che l'app è passata in secondo piano o è stata ridotta a icona.
  bool _inSecondoPiano = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlla();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Sul telefono l'app resta in memoria per giorni: si ricontrolla anche
  /// quando torna visibile, non solo all'avvio.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _inSecondoPiano = true;
    } else if (state == AppLifecycleState.resumed && _inSecondoPiano) {
      _inSecondoPiano = false;
      _controlla();
    }
  }

  void _controlla() {
    widget.controllo?.call().then((a) {
      if (!mounted || a == null) return;
      setState(() {
        _nuovo = a;
        _nascosto = false;
      });
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final nuovo = _nuovo;
    final testo = stile(dimensione: 14, colore: Colori.barraTesto);
    return Column(
      children: [
        if (nuovo != null && !_nascosto)
          Material(
            color: Colori.barra,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l.ePossibileVersione(nuovo.versione),
                            style: testo,
                          ),
                          if (nuovo.note != null)
                            Text(
                              nuovo.note!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: stile(
                                dimensione: 12,
                                colore: Colori.barraTestoTenue,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: const Key('aggiorna-app'),
                      onPressed: () => launchUrl(
                        nuovo.pagina,
                        mode: LaunchMode.externalApplication,
                      ).catchError((_) => false),
                      child: Text(context.l.scarica),
                    ),
                    TextButton(
                      key: const Key('nascondi-aggiornamento'),
                      onPressed: () {
                        setState(() => _nascosto = true);
                        widget.piuTardi();
                      },
                      child: Text(
                        context.l.piuTardi,
                        style: stile(
                          dimensione: 14,
                          colore: Colori.barraTestoTenue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(child: widget.child),
      ],
    );
  }
}

/// Versione e build installate, in fondo alla barra laterale del desktop
/// (sul telefono sta in "Altro", sotto "Controlla aggiornamenti").
class VersioneApp extends StatefulWidget {
  const VersioneApp({super.key, this.stile});

  final TextStyle? stile;

  @override
  State<VersioneApp> createState() => _VersioneAppState();
}

class _VersioneAppState extends State<VersioneApp> {
  late final Future<String> _versione = versioneConBuild();

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _versione,
    builder: (context, esito) => esito.hasData
        ? Text(context.l.versione('${esito.data}'), style: widget.stile)
        : const SizedBox.shrink(),
  );
}

/// "Controlla aggiornamenti" nella schermata Altro.
class InterruttoreAggiornamenti extends StatefulWidget {
  const InterruttoreAggiornamenti({super.key});

  @override
  State<InterruttoreAggiornamenti> createState() =>
      _InterruttoreAggiornamentiState();
}

class _InterruttoreAggiornamentiState extends State<InterruttoreAggiornamenti> {
  bool _attivo = true;
  String? _versione;

  @override
  void initState() {
    super.initState();
    ImpostazioniAggiornamento.leggi().then((p) {
      if (mounted) setState(() => _attivo = p.attivo);
    }, onError: (_) {});
    versioneConBuild().then((v) {
      if (mounted) setState(() => _versione = v);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final v = _versione;
    return SwitchListTile(
      key: const Key('interruttore-aggiornamenti'),
      title: Text(context.l.controllaAggiornamenti),
      subtitle: Text(
        v == null
            ? context.l.controllaAggiornamentiSub
            : context.l.controllaAggiornamentiVersione(v),
      ),
      value: _attivo,
      onChanged: (valore) async {
        setState(() => _attivo = valore);
        final p = await ImpostazioniAggiornamento.leggi();
        await ImpostazioniAggiornamento.salva(p.copia(attivo: valore));
      },
    );
  }
}
