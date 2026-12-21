// SPDX-License-Identifier: GPL-3.0-or-later
/// Navigazione su desktop degli aspetti senza barra laterale fissa: la barra
/// in alto e la barra a icone. Conti, budget, esportazione e scelte stanno
/// nella barra laterale di sempre, aperta come menu.
library;

import 'package:material_ui/material_ui.dart';

import '../core/importo.dart';
import '../dati/database.dart';
import '../l10n/contesto.dart';
import 'banche/aggiorna_banche.dart';
import 'guscio.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Barra in alto con le sezioni principali.
class GuscioBarraAlta extends StatelessWidget {
  const GuscioBarraAlta({super.key, required this.contenuto});

  final Widget contenuto;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const _Menu(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('barra-alta'),
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colori.superficie,
              border: Border(bottom: BorderSide(color: Colori.bordo)),
            ),
            child: Row(
              children: [
                const _ApriMenu(),
                const SizedBox(width: 8),
                Text(
                  'DuckySaving',
                  style: stile(dimensione: 18, peso: 700, titolo: true),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in _principali)
                          _ConConteggio(
                            sezione: s,
                            costruisci: (attiva, quante) =>
                                _VoceAlta(s, attiva, quante),
                          ),
                      ],
                    ),
                  ),
                ),
                const PulsanteAggiornaBanche(conAvviso: false),
                const SizedBox(width: 8),
                const _Totale(),
              ],
            ),
          ),
          Expanded(child: contenuto),
        ],
      ),
    );
  }
}

/// Barra stretta a sinistra, con icona e nome per ogni sezione.
class GuscioBarraIcone extends StatelessWidget {
  const GuscioBarraIcone({super.key, required this.contenuto});

  final Widget contenuto;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const _Menu(),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('barra-icone'),
            width: 92,
            decoration: BoxDecoration(
              color: Colori.barra,
              border: Border(right: BorderSide(color: Colori.barraBordo)),
            ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    const _ApriMenu(),
                    const PulsanteAggiornaBanche(
                      chiaro: true,
                      conAvviso: false,
                    ),
                    const SizedBox(height: 8),
                    for (final s in [
                      ..._principali,
                      Sezione.importa,
                      Sezione.sincronizzazione,
                      Sezione.banche,
                    ])
                      _ConConteggio(
                        sezione: s,
                        costruisci: (attiva, quante) =>
                            _VoceIcona(s, attiva, quante),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: contenuto),
        ],
      ),
    );
  }
}

const _principali = [
  Sezione.budget,
  Sezione.transazioni,
  Sezione.report,
  Sezione.ricorrenti,
];

IconData _icona(Sezione s) => switch (s) {
  Sezione.budget => Icons.account_balance_wallet_outlined,
  Sezione.transazioni => Icons.swap_horiz,
  Sezione.report => Icons.bar_chart_outlined,
  Sezione.ricorrenti => Icons.repeat,
  Sezione.importa => Icons.upload_file_outlined,
  Sezione.sincronizzazione => Icons.sync,
  Sezione.banche => Icons.account_balance_outlined,
};

/// Dice alla voce se è quella aperta e, per le ricorrenti, quante scadenze
/// aspettano conferma.
class _ConConteggio extends StatelessWidget {
  const _ConConteggio({required this.sezione, required this.costruisci});

  final Sezione sezione;
  final Widget Function(bool attiva, int quante) costruisci;

  @override
  Widget build(BuildContext context) {
    final attiva = StatoApp.di(context).sezione == sezione;
    if (sezione != Sezione.ricorrenti) return costruisci(attiva, 0);
    return Osserva<int>(
      carica: (db) => db.quanteDaConfermare(),
      caricamento: costruisci(attiva, 0),
      builder: (context, quante) => costruisci(attiva, quante),
    );
  }
}

class _VoceAlta extends StatelessWidget {
  const _VoceAlta(this.sezione, this.attiva, this.quante);

  final Sezione sezione;
  final bool attiva;
  final int quante;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => apriSezione(context, sezione),
      child: Container(
        height: 60,
        alignment: Alignment.center,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: attiva ? Colori.accento : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Badge(
          isLabelVisible: quante > 0,
          label: Text('$quante'),
          offset: const Offset(12, -6),
          child: Text(
            nomeSezione(context.l, sezione),
            style: stile(
              peso: attiva ? 600 : 400,
              colore: attiva ? Colori.testo : Colori.testoTenue,
            ),
          ),
        ),
      ),
    );
  }
}

class _VoceIcona extends StatelessWidget {
  const _VoceIcona(this.sezione, this.attiva, this.quante);

  final Sezione sezione;
  final bool attiva;
  final int quante;

  @override
  Widget build(BuildContext context) {
    final colore = attiva ? Colori.accento : Colori.barraTestoTenue;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Material(
        color: attiva ? Colori.barraSelezione : Colors.transparent,
        borderRadius: BorderRadius.circular(Colori.raggio),
        child: InkWell(
          borderRadius: BorderRadius.circular(Colori.raggio),
          onTap: () => apriSezione(context, sezione),
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              child: Column(
                children: [
                  Badge(
                    isLabelVisible: quante > 0,
                    label: Text('$quante'),
                    child: Icon(_icona(sezione), color: colore, size: 22),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nomeSezione(context.l, sezione),
                      style: stile(dimensione: 11, colore: colore),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Somma dei saldi; toccandola si apre il registro di tutti i conti.
class _Totale extends StatelessWidget {
  const _Totale();

  @override
  Widget build(BuildContext context) {
    return Osserva<List<SaldoConto>>(
      carica: (db) => db.saldiConti(),
      caricamento: const SizedBox(),
      builder: (context, saldi) => TextButton(
        onPressed: () => StatoApp.leggi(context).apriTuttiIConti(),
        child: Text(
          '${context.l.totale} '
          '${formattaImporto(saldi.fold(0, (s, c) => s + c.saldo), conValuta: true)}',
          style: stile(peso: 600, cifre: true),
        ),
      ),
    );
  }
}

class _ApriMenu extends StatelessWidget {
  const _ApriMenu();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
      icon: Icon(
        Icons.menu,
        color: Colori.disposizione == Disposizione.icone
            ? Colori.barraTitolo
            : Colori.testo,
      ),
      onPressed: () => Scaffold.of(context).openDrawer(),
    );
  }
}

/// La barra laterale come menu a scomparsa: si richiude appena si va altrove.
class _Menu extends StatefulWidget {
  const _Menu();

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  Object? _dove;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = StatoApp.di(context);
    final dove = (s.sezione, s.contoId, s.tuttiIConti, s.ricorrentiDelConto);
    final prima = _dove;
    _dove = dove;
    if (prima != null && prima != dove) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scaffold.of(context).closeDrawer();
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      const Drawer(width: 280, child: BarraLaterale());
}
