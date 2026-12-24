// SPDX-License-Identifier: GPL-3.0-or-later
/// Struttura delle schermate: barra laterale su desktop, barra in basso su
/// telefono.
library;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/importo.dart';
import '../dati/database.dart';
import 'annulla.dart';
import 'banche/aggiorna_banche.dart';
import 'banche/schermata_banche.dart';
import 'aspetto.dart';
import 'banner_aggiornamento.dart';
import 'budget/schermata_budget.dart';
import 'copie_budget.dart';
import 'dialoghi.dart';
import '../l10n/lingua_scelta.dart';
import 'dialoghi/scegli_lingua.dart';
import 'esporta/dialogo_esporta_tutto.dart';
import 'i_miei_budget.dart';
import 'importa/schermata_importa.dart';
import 'navigazione.dart';
import 'notifiche.dart';
import 'report/schermata_report.dart';
import 'ricorrenti/schermata_ricorrenti.dart';
import 'sincronizzazione/luce_sinc.dart';
import 'sincronizzazione/schermata_sincronizzazione.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'stato_app.dart';
import 'tema.dart';
import 'transazioni/schermata_transazioni.dart';

/// Larghezza da cui si usa la disposizione desktop.
const larghezzaDesktop = 800.0;

class Guscio extends StatelessWidget {
  const Guscio({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, vincoli) => vincoli.maxWidth >= larghezzaDesktop
          ? const _GuscioDesktop()
          : const _GuscioTelefono(),
    );
  }
}

String nomeSezione(AppLocalizations l, Sezione s) => switch (s) {
  Sezione.budget => l.sezioneBudget,
  Sezione.transazioni => l.sezioneTransazioni,
  Sezione.report => l.sezioneReport,
  Sezione.ricorrenti => l.sezioneRicorrenti,
  Sezione.importa => l.sezioneImporta,
  Sezione.sincronizzazione => l.sezioneSincronizzazione,
  Sezione.banche => l.sezioneBanche,
};

// ---------------------------------------------------------------------------
// Desktop

class _GuscioDesktop extends StatelessWidget {
  const _GuscioDesktop();

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final contenuto = switch (stato.sezione) {
      Sezione.budget => const SchermataBudget(),
      Sezione.transazioni =>
        stato.ricorrentiDelConto == null
            ? const SchermataTransazioni()
            : SchermataRicorrenti(
                key: ValueKey('ricorrenti-${stato.ricorrentiDelConto}'),
                nomeConto: stato.ricorrentiDelConto,
                alIndietro: stato.chiudiRicorrentiDelConto,
              ),
      Sezione.report => const SchermataReport(),
      Sezione.ricorrenti => const SchermataRicorrenti(),
      Sezione.importa => const SchermataImporta(),
      Sezione.sincronizzazione => const SchermataSincronizzazione(),
      Sezione.banche => const SchermataBanche(),
    };
    if (Colori.disposizione == Disposizione.alta) {
      return GuscioBarraAlta(contenuto: contenuto);
    }
    if (Colori.disposizione == Disposizione.icone) {
      return GuscioBarraIcone(contenuto: contenuto);
    }
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, vincoli) => ValueListenableBuilder<double>(
          valueListenable: stato.larghezzaBarra,
          // Le schermate non dipendono dalla larghezza: non si ricostruiscono
          // durante il trascinamento.
          child: contenuto,
          builder: (context, larghezza, contenuto) => Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: _limitaBarra(larghezza, vincoli.maxWidth),
                child: const BarraLaterale(),
              ),
              _BordoBarra(larghezzaFinestra: vincoli.maxWidth),
              Expanded(child: contenuto!),
            ],
          ),
        ),
      ),
    );
  }
}

/// La barra resta tra la larghezza minima e la massima, e non supera il
/// 40% della finestra, così il contenuto ha sempre spazio.
double _limitaBarra(double larghezza, double finestra) {
  final massima = (finestra * 0.4).clamp(
    StatoApp.larghezzaBarraMinima,
    StatoApp.larghezzaBarraMassima,
  );
  return larghezza.clamp(StatoApp.larghezzaBarraMinima, massima);
}

/// Bordo destro della barra laterale: trascinandolo si allarga o si
/// restringe la barra; un doppio clic la riporta alla larghezza iniziale.
class _BordoBarra extends StatelessWidget {
  const _BordoBarra({required this.larghezzaFinestra});

  final double larghezzaFinestra;

  @override
  Widget build(BuildContext context) {
    final larghezza = StatoApp.leggi(context).larghezzaBarra;
    return Tooltip(
      message: context.l.trascinaLarghezza,
      waitDuration: const Duration(milliseconds: 800),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        child: GestureDetector(
          key: const Key('bordo-barra'),
          behavior: HitTestBehavior.opaque,
          // Il bordo segue il puntatore dal primo pixel.
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragUpdate: (d) => larghezza.value = _limitaBarra(
            _limitaBarra(larghezza.value, larghezzaFinestra) + d.delta.dx,
            larghezzaFinestra,
          ),
          onDoubleTap: () =>
              larghezza.value = StatoApp.larghezzaBarraPredefinita,
          child: Container(
            width: 6,
            color: Colori.barra,
            alignment: Alignment.centerRight,
            child: VerticalDivider(
              width: 1,
              thickness: 1,
              color: Colori.barraBordo,
            ),
          ),
        ),
      ),
    );
  }
}

class BarraLaterale extends StatelessWidget {
  const BarraLaterale({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    return Material(
      color: Colori.barra,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'DuckySaving',
                      style: stile(
                        dimensione: 22,
                        peso: 700,
                        titolo: true,
                        colore: Colori.barraTitolo,
                      ),
                    ),
                  ),
                  const PulsanteAggiornaBanche(chiaro: true, conAvviso: false),
                ],
              ),
            ),
            const RigaAggiornamentoBanche(),
            const BudgetApertoBarra(),
            const SizedBox(height: 28),
            for (final s in _sezioniAlte)
              if (s == Sezione.ricorrenti)
                Osserva<int>(
                  carica: (db) => db.quanteDaConfermare(),
                  caricamento: _VoceMenu(
                    testo: nomeSezione(context.l, s),
                    selezionata: stato.sezione == s,
                    onTap: () => apriSezione(context, s),
                  ),
                  builder: (context, quante) => _VoceMenu(
                    testo: nomeSezione(context.l, s),
                    selezionata: stato.sezione == s,
                    conteggio: quante,
                    onTap: () => apriSezione(context, s),
                  ),
                )
              else
                _VoceMenu(
                  testo: nomeSezione(context.l, s),
                  selezionata: stato.sezione == s,
                  onTap: () => apriSezione(context, s),
                ),
            const SizedBox(height: 28),
            const _ContiBarra(),
            const SizedBox(height: 28),
            for (final s in _sezioniBasse)
              if (s == Sezione.ricorrenti)
                Osserva<int>(
                  carica: (db) => db.quanteDaConfermare(),
                  caricamento: _VoceMenu(
                    testo: nomeSezione(context.l, s),
                    selezionata: stato.sezione == s,
                    onTap: () => apriSezione(context, s),
                  ),
                  builder: (context, quante) => _VoceMenu(
                    testo: nomeSezione(context.l, s),
                    selezionata: stato.sezione == s,
                    conteggio: quante,
                    onTap: () => apriSezione(context, s),
                  ),
                )
              else
                _VoceMenu(
                  testo: nomeSezione(context.l, s),
                  selezionata: stato.sezione == s,
                  onTap: () => apriSezione(context, s),
                ),
            _VoceMenu(
              testo: context.l.esportaExcel,
              selezionata: false,
              onTap: () => mostraEsportaTutto(context),
            ),
            ValueListenableBuilder<String?>(
              valueListenable: ScelteLingua.scelta,
              builder: (context, _, _) => _VoceMenu(
                testo: voceLingua(context),
                selezionata: false,
                onTap: () => mostraScegliLingua(context),
              ),
            ),
            _VoceMenu(
              testo: voceAspetto(context),
              selezionata: false,
              onTap: () => mostraScegliAspetto(context),
            ),
            _VoceMenu(
              testo: context.l.licenzeTitolo,
              selezionata: false,
              onTap: () => mostraLicenze(context),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                context.l.datiSoloQuestoDispositivo,
                style: stile(dimensione: 12, colore: Colori.barraTestoTenue),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: VersioneApp(
                stile: stile(dimensione: 12, colore: Colori.barraTestoTenue),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Apre una sezione da una barra di navigazione: «Transazioni» mostra sempre tutti i
/// conti del mese scelto.
void apriSezione(BuildContext context, Sezione s) {
  final stato = StatoApp.leggi(context);
  if (s == Sezione.transazioni) {
    stato.apriTransazioni();
  } else {
    stato.sezione = s;
  }
}

const _sezioniAlte = [
  Sezione.budget,
  Sezione.report,
  Sezione.transazioni,
  Sezione.ricorrenti,
];
const _sezioniBasse = [
  Sezione.sincronizzazione,
  Sezione.banche,
  Sezione.importa,
];

class _VoceMenu extends StatelessWidget {
  const _VoceMenu({
    required this.testo,
    required this.selezionata,
    required this.onTap,
    this.conteggio = 0,
  });

  final String testo;
  final bool selezionata;
  final VoidCallback onTap;

  /// Elementi in attesa (le ricorrenti da confermare), mostrati a destra.
  final int conteggio;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selezionata ? Colori.barraSelezione : Colors.transparent,
        borderRadius: BorderRadius.circular(Colori.raggio),
        child: InkWell(
          borderRadius: BorderRadius.circular(Colori.raggio),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    testo,
                    style: stile(
                      dimensione: 14,
                      peso: selezionata ? 600 : 400,
                      colore: selezionata
                          ? Colori.barraTitolo
                          : Colori.barraTesto,
                    ),
                  ),
                ),
                if (conteggio > 0)
                  Tooltip(
                    message: context.l.daConfermare,
                    child: Badge(
                      label: Text('$conteggio'),
                      backgroundColor: Colori.accento,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContiBarra extends StatelessWidget {
  const _ContiBarra();

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    // Saldi che possono essere vecchi: si aspettano quelli aggiornati.
    if (stato.datiInArrivo) {
      return Center(
        child: CircularProgressIndicator(
          semanticsLabel: context.l.aggiornamentoSaldi,
        ),
      );
    }
    return Osserva<List<SaldoConto>>(
      carica: (db) => db.saldiConti(),
      builder: (context, tutti) {
        // I conti fuori budget stanno sotto il totale, che non li conta.
        final saldi = [
          for (final s in tutti)
            if (!s.conto.fuoriBudget) s,
        ];
        final fuori = [
          for (final s in tutti)
            if (s.conto.fuoriBudget) s,
        ];
        final totale = saldi.fold(0, (s, c) => s + c.saldo);
        final totalissimo = tutti.fold(0, (s, c) => s + c.saldo);
        final base = stile(
          dimensione: 14,
          colore: Colori.barraTesto,
          cifre: true,
        );
        Widget riga(SaldoConto s) => InkWell(
          onTap: () => StatoApp.leggi(context).apriConto(s.conto.id),
          onLongPress: () => mostraModificaConto(context, s.conto),
          onSecondaryTap: () => mostraModificaConto(context, s.conto),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.conto.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: base.copyWith(
                      fontWeight: _contoAperto(stato, s)
                          ? FontWeight.w600
                          : null,
                      color: _contoAperto(stato, s) ? Colori.barraTitolo : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _ImportoBarra(
                  Text(
                    formattaImporto(s.saldo, conValuta: true),
                    style: base.copyWith(
                      color: s.saldo < 0 ? Colori.barraNegativo : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l.contiIntestazione,
                      style: stileIntestazione.copyWith(
                        color: Colori.barraTestoTenue,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l.nuovoConto,
                    color: Colori.barraTestoTenue,
                    icon: const Icon(Icons.add, size: 18),
                    onPressed: () => mostraNuovoConto(context),
                  ),
                ],
              ),
              _ElencoRiordinabile(
                righe: saldi,
                riga: riga,
                dopoRiordino: (ids) => _salvaOrdine(context, [
                  ...ids,
                  ...fuori.map((f) => f.conto.id),
                ]),
              ),
              Divider(color: Colori.barraBordo, height: 20),
              Tooltip(
                message: context.l.transazioniTuttiConti,
                child: InkWell(
                  onTap: () => StatoApp.leggi(context).apriTuttiIConti(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l.totale,
                            style: base.copyWith(
                              fontWeight: FontWeight.w600,
                              color: _tuttiAperti(stato)
                                  ? Colori.barraTitolo
                                  : null,
                            ),
                          ),
                        ),
                        _ImportoBarra(
                          Text(
                            formattaImporto(totale, conValuta: true),
                            style: base.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Osserva<List<SaldoConto>>(
                carica: (db) => db.saldiConti(chiusi: true),
                builder: (context, chiusi) => chiusi.isEmpty
                    ? const SizedBox.shrink()
                    : TextButton(
                        onPressed: () => mostraContiChiusi(context),
                        child: Text(context.l.contiChiusiN(chiusi.length)),
                      ),
              ),
              if (fuori.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  context.l.fuoriBudgetIntestazione,
                  style: stileIntestazione.copyWith(
                    color: Colori.barraTestoTenue,
                  ),
                ),
                const SizedBox(height: 4),
                _ElencoRiordinabile(
                  righe: fuori,
                  riga: riga,
                  dopoRiordino: (ids) => _salvaOrdine(context, [
                    ...saldi.map((f) => f.conto.id),
                    ...ids,
                  ]),
                ),
                Divider(color: Colori.barraBordo, height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.l.totalissimo,
                          style: base.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      _ImportoBarra(
                        Text(
                          formattaImporto(totalissimo, conValuta: true),
                          style: base.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  bool _contoAperto(StatoApp stato, SaldoConto s) =>
      stato.sezione == Sezione.transazioni &&
      !stato.tuttiIConti &&
      stato.contoId == s.conto.id;

  bool _tuttiAperti(StatoApp stato) =>
      stato.sezione == Sezione.transazioni && stato.tuttiIConti;
}

/// Saldo nella barra laterale: con la barra stretta si rimpicciolisce invece
/// di andare a capo.
class _ImportoBarra extends StatelessWidget {
  const _ImportoBarra(this.testo);

  final Widget testo;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 104),
    child: FittedBox(fit: BoxFit.scaleDown, child: testo),
  );
}

// ---------------------------------------------------------------------------
// Telefono

class _GuscioTelefono extends StatefulWidget {
  const _GuscioTelefono();

  @override
  State<_GuscioTelefono> createState() => _GuscioTelefonoState();
}

class _GuscioTelefonoState extends State<_GuscioTelefono> {
  int _scheda = 0;

  @override
  Widget build(BuildContext context) {
    final pagine = [
      const SchermataBudget(),
      const SchermataReport(),
      const _ElencoContiTelefono(),
      const _AltroTelefono(),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (esci, _) async {
        if (esci) return;
        final conferma = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(c.l.uscireDomanda),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(c.l.resta),
              ),
              FilledButton(
                key: const Key('conferma-uscita'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(c.l.esci),
              ),
            ],
          ),
        );
        if (conferma == true) await SystemNavigator.pop();
      },
      child: Scaffold(
        body: IndexedStack(index: _scheda, children: pagine),
        floatingActionButton: _scheda == 0
            ? FloatingActionButton(
                tooltip: context.l.aggiungiTransazione,
                backgroundColor: Colori.primario,
                foregroundColor: Colori.suPrimario,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Colori.raggio * 2),
                ),
                onPressed: () => apriNuovaTransazione(context),
                child: const Icon(Icons.add),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colori.superficie,
          selectedIndex: _scheda,
          onDestinationSelected: (i) => setState(() => _scheda = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: context.l.sezioneBudget,
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              label: context.l.sezioneReport,
            ),
            NavigationDestination(
              icon: const Icon(Icons.account_balance_outlined),
              label: context.l.schedaConti,
            ),
            NavigationDestination(
              icon: Osserva<int>(
                carica: (db) => db.quanteDaConfermare(),
                caricamento: const Icon(Icons.more_horiz),
                builder: (context, quante) => Badge(
                  isLabelVisible: quante > 0,
                  label: Text('$quante'),
                  backgroundColor: Colori.accento,
                  child: const Icon(Icons.more_horiz),
                ),
              ),
              label: context.l.schedaAltro,
            ),
          ],
        ),
      ),
    );
  }
}

class _ElencoContiTelefono extends StatelessWidget {
  const _ElencoContiTelefono();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l.schedaConti,
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        actions: [
          const PulsanteAggiornaBanche(),
          IconButton(
            tooltip: context.l.nuovoConto,
            icon: const Icon(Icons.add),
            onPressed: () => mostraNuovoConto(context),
          ),
        ],
      ),
      body: Osserva<List<SaldoConto>>(
        carica: (db) => db.saldiConti(),
        builder: (context, tutti) {
          final saldi = [
            for (final s in tutti)
              if (!s.conto.fuoriBudget) s,
          ];
          final fuori = [
            for (final s in tutti)
              if (s.conto.fuoriBudget) s,
          ];
          Widget riga(SaldoConto s) => ListTile(
            tileColor: Colori.superficie,
            title: Text(s.conto.nome),
            trailing: PastigliaImporto(
              testo: formattaImporto(s.saldo, conValuta: true),
              centesimi: s.saldo,
            ),
            onTap: () {
              StatoApp.leggi(context).apriConto(s.conto.id);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SchermataTransazioni(),
                ),
              );
            },
          );
          return ListView(
            children: [
              for (final s in saldi) riga(s),
              const Divider(height: 1),
              ListTile(
                tileColor: Colori.superficie,
                title: Text(context.l.totale, style: stile(peso: 600)),
                subtitle: Text(context.l.transazioniTuttiConti),
                trailing: Builder(
                  builder: (context) {
                    final totale = saldi.fold(0, (t, s) => t + s.saldo);
                    return PastigliaImporto(
                      testo: formattaImporto(totale, conValuta: true),
                      centesimi: totale,
                    );
                  },
                ),
                onTap: () {
                  StatoApp.leggi(context).apriTuttiIConti();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SchermataTransazioni(),
                    ),
                  );
                },
              ),
              if (fuori.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: Text(
                    context.l.fuoriBudgetIntestazione,
                    style: stileIntestazione,
                  ),
                ),
                for (final s in fuori) riga(s),
              ],
              const Divider(height: 1),
              ListTile(
                tileColor: Colori.superficie,
                title: Text(context.l.totalissimo, style: stile(peso: 600)),
                trailing: Builder(
                  builder: (context) {
                    final totalissimo = tutti.fold(0, (t, s) => t + s.saldo);
                    return PastigliaImporto(
                      testo: formattaImporto(totalissimo, conValuta: true),
                      centesimi: totalissimo,
                    );
                  },
                ),
              ),
              Osserva<List<SaldoConto>>(
                carica: (db) => db.saldiConti(chiusi: true),
                caricamento: const SizedBox.shrink(),
                builder: (context, chiusi) => chiusi.isEmpty
                    ? const SizedBox.shrink()
                    : ListTile(
                        title: Text(context.l.contiChiusiN(chiusi.length)),
                        onTap: () => mostraContiChiusi(context),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AltroTelefono extends StatelessWidget {
  const _AltroTelefono();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l.schedaAltro,
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        actions: const [PulsanteAggiornaBanche()],
      ),
      body: ListView(
        children: [
          if (StatoApp.di(context).budgetMultipli)
            ListTile(
              title: Text(context.l.iMieiBudget),
              subtitle: Row(
                children: [
                  Flexible(
                    child: Text(StatoApp.di(context).budget?.nome ?? ''),
                  ),
                  const LuceSincronizzazione(),
                ],
              ),
              onTap: () => mostraIMieiBudget(context),
            ),
          if (StatoApp.di(context).budgetMultipli)
            ListTile(
              title: Text(context.l.copieBudget),
              subtitle: Text(context.l.copieBudgetSub),
              onTap: () => mostraCopieBudget(context),
            ),
          ListTile(
            title: Text(context.l.transazioniRicorrenti),
            trailing: Osserva<int>(
              carica: (db) => db.quanteDaConfermare(),
              caricamento: const SizedBox.shrink(),
              builder: (context, quante) => quante == 0
                  ? const SizedBox.shrink()
                  : Text(
                      context.l.nDaConfermare(quante),
                      style: stile(dimensione: 13, colore: Colori.accentoScuro),
                    ),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SchermataRicorrenti(),
              ),
            ),
          ),
          ListTile(
            title: Text(context.l.annullaUltimaModifica),
            onTap: () => GestoreAnnulla.annullaUltima(context),
          ),
          ListTile(
            title: Text(context.l.sezioneSincronizzazione),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SchermataSincronizzazione(),
              ),
            ),
          ),
          ListTile(
            title: Text(context.l.sezioneBanche),
            subtitle: Text(context.l.bancheSub),
            onTap: () => apriBanche(context),
          ),
          ListTile(
            title: Text(context.l.sezioneImporta),
            subtitle: Text(context.l.importaSub),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SchermataImporta()),
            ),
          ),
          ListTile(
            title: Text(context.l.esportaExcel),
            subtitle: Text(context.l.esportaExcelSub),
            onTap: () => mostraEsportaTutto(context),
          ),
          ValueListenableBuilder<String?>(
            valueListenable: ScelteLingua.scelta,
            builder: (context, scelta, _) => ListTile(
              title: Text(context.l.linguaTitolo),
              subtitle: Text(nomeLingua(context.l, scelta)),
              onTap: () => mostraScegliLingua(context),
            ),
          ),
          ListTile(
            title: Text(context.l.aspettoTitolo),
            subtitle: Text(nomeAspetto(context.l, SceltaAspetto.scelta.value)),
            onTap: () => mostraScegliAspetto(context),
          ),
          ListTile(
            title: Text(context.l.licenzeTitolo),
            subtitle: const Text('GPL-3.0-or-later'),
            onTap: () => mostraLicenze(context),
          ),
          const InterruttoreNotifiche(),
          const InterruttoreAggiornamenti(),
        ],
      ),
    );
  }
}

/// Pagina «Licenze» di Flutter: elenca le licenze delle dipendenze.
void mostraLicenze(BuildContext context) => showLicensePage(
  context: context,
  applicationName: 'DuckySaving',
  applicationLegalese: 'GNU GPL v3 or later (GPL-3.0-or-later)',
);

Future<void> _salvaOrdine(BuildContext context, List<String> ids) =>
    StatoApp.leggi(context).db.riordinaConti(ids);

/// Righe dei conti nella barra laterale, riordinabili trascinandole.
class _ElencoRiordinabile extends StatelessWidget {
  const _ElencoRiordinabile({
    required this.righe,
    required this.riga,
    required this.dopoRiordino,
  });

  final List<SaldoConto> righe;
  final Widget Function(SaldoConto) riga;
  final void Function(List<String> ids) dopoRiordino;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) => Material(
        color: Colori.barraBordo,
        borderRadius: BorderRadius.circular(6),
        child: child,
      ),
      onReorderItem: (da, a) {
        final ids = [for (final s in righe) s.conto.id];
        ids.insert(a, ids.removeAt(da));
        dopoRiordino(ids);
      },
      children: [
        for (final (i, s) in righe.indexed)
          ReorderableDragStartListener(
            key: ValueKey('conto-${s.conto.id}'),
            index: i,
            child: riga(s),
          ),
      ],
    );
  }
}
