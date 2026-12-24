// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_budget.dart';

/// "Assegnato nel mese · Speso nel mese · Disponibile nelle categorie" di un
/// mese; con più mesi affiancati ogni riga comincia dal nome del mese.
class _RigaTotaliMese extends StatelessWidget {
  const _RigaTotaliMese({required this.riepilogo, required this.conNomeMese});

  final RiepilogoBudget riepilogo;
  final bool conNomeMese;

  @override
  Widget build(BuildContext context) {
    final r = riepilogo;
    final tenue = stile(colore: Colori.testoTenue);
    final forte = stile(peso: 600, cifre: true);
    Widget voce(String etichetta, int importo) => Text.rich(
      TextSpan(
        style: tenue,
        children: [
          TextSpan(text: '$etichetta '),
          TextSpan(text: euro(importo), style: forte),
        ],
      ),
    );
    return Wrap(
      spacing: 24,
      runSpacing: 8,
      children: [
        if (conNomeMese) Text(titoloMese(r.mese), style: stile(peso: 600)),
        voce(context.l.totaleAssegnatoMese, r.totaleAssegnato),
        voce(context.l.totaleSpesoMese, r.totaleSpeso),
        SpesePreviste(mese: r.mese),
        voce(context.l.totaleDisponibileCategorie, r.totaleDisponibile),
      ],
    );
  }
}

class _BudgetDesktop extends StatefulWidget {
  const _BudgetDesktop({required this.mesi, required this.massimoMesi});

  /// Mesi mostrati, consecutivi: il primo è quello scelto con le frecce.
  final List<DatiBudget> mesi;

  /// Quanti mesi affiancati entrano nella finestra.
  final int massimoMesi;

  @override
  State<_BudgetDesktop> createState() => _BudgetDesktopState();
}

class _BudgetDesktopState extends State<_BudgetDesktop> {
  bool _nascosteAperte = false;
  final _scorrimento = ScrollController();

  @override
  void dispose() {
    _scorrimento.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mesi = widget.mesi;
    final massimoMesi = widget.massimoMesi;
    final dati = mesi.first;
    final affiancati = mesi.length > 1;
    final r = dati.riepilogo;
    final nascosteAperte = _nascosteAperte && dati.nascoste.isNotEmpty;
    final tabella = _TabellaBudget(mesi: mesi, nascosteAperte: nascosteAperte);
    // I riquadri valgono per un mese solo: con più mesi resta la tabella.
    final griglia =
        Colori.disposizione == Disposizione.icone &&
        !affiancati &&
        dati.gruppi.isNotEmpty;
    final conRiquadri =
        !affiancati &&
        (Colori.disposizione == Disposizione.icone ||
            Colori.disposizione == Disposizione.carte);
    final conIntestazione = dati.gruppi.isNotEmpty && !griglia;
    return AutoscorrimentoTrascinamento(
      controller: _scorrimento,
      margineSuperiore: conIntestazione ? tabella.altezzaIntestazione : 0,
      child: CustomScrollView(
        controller: _scorrimento,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        runSpacing: 12,
                        children: [
                          SelettoreMese(
                            mese: r.mese,
                            fine: mesi.last.riepilogo.mese,
                            titoloFisso: true,
                          ),
                          if (massimoMesi > 1)
                            _SceltaMesi(
                              massimo: massimoMesi,
                              mostrati: mesi.length,
                            ),
                        ],
                      ),
                      if (!affiancati) _RiquadroDaAssegnare(dati: dati),
                    ],
                  ),
                  const SizedBox(height: 20),
                  for (final d in mesi)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (conRiquadri)
                            _RiquadriTotali(riepilogo: d.riepilogo)
                          else
                            _RigaTotaliMese(
                              riepilogo: d.riepilogo,
                              conNomeMese: affiancati,
                            ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < mesi.length; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: ContoDaAssegnare(
                              riepilogo: mesi[i].riepilogo,
                              conNomeMese: affiancati,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const AvvisoConsensi(),
                  const AvvisoPrevisione(),
                  const AvvisoRicorrenti(),
                  const AvvisoDivisioni(),
                  PromemoriaFineMese(riepilogo: r),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (conIntestazione)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              sliver: SliverPersistentHeader(
                pinned: true,
                delegate: _IntestazioneFissa(
                  tabella: tabella,
                  altezza: tabella.altezzaIntestazione,
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (griglia) ...[
                    _GrigliaBudget(dati: dati),
                    if (nascosteAperte) ...[
                      const SizedBox(height: 12),
                      Riquadro(
                        child: Column(
                          children: tabella._righeNascoste(context),
                        ),
                      ),
                    ],
                  ] else if (!conIntestazione)
                    Riquadro(child: tabella)
                  // A carte ogni gruppo ha già il suo riquadro.
                  else if (Colori.disposizione == Disposizione.carte)
                    tabella
                  else
                    _CorpoTabella(child: tabella),
                  const SizedBox(height: 12),
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            mostraNuovaCategoria(context, dati.gruppi),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(context.l.nuovaCategoria),
                      ),
                      if (dati.nascoste.isNotEmpty)
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _nascosteAperte = !_nascosteAperte,
                          ),
                          icon: Icon(
                            nascosteAperte
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          label: Text(
                            nascosteAperte
                                ? context.l.nascondiCategorieNascoste(
                                    dati.nascoste.length,
                                  )
                                : context.l.mostraCategorieNascoste(
                                    dati.nascoste.length,
                                  ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campi sommati dalla riga TOTALE: assegnato, speso, disponibile.
final List<int Function(VoceBudget)> _campiTotale = [
  (v) => v.assegnato,
  (v) => v.speso,
  (v) => v.disponibile,
];

/// Riga TOTALE del telefono: somma delle categorie visibili del mese, sempre
/// visibile sopra l'elenco.
class _TotaleTelefono extends StatelessWidget {
  const _TotaleTelefono({required this.dati});

  final DatiBudget dati;

  @override
  Widget build(BuildContext context) {
    Widget colonna(String etichetta, int Function(VoceBudget) campo) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                etichetta,
                style: stile(dimensione: 10, colore: Colori.testoTenue),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  euro(dati.somma(dati.tutte, campo)),
                  style: stile(dimensione: 14, peso: 700, cifre: true),
                ),
              ),
            ],
          ),
        );
    return Container(
      key: const ValueKey('riga-totale'),
      color: Colori.fondoTotale,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Text(
            context.l.totale.toUpperCase(),
            style: stile(dimensione: 13, peso: 700),
          ),
          const SizedBox(width: 8),
          colonna(context.l.colAssegnato, _campiTotale[0]),
          const SizedBox(width: 8),
          colonna(context.l.colSpeso, _campiTotale[1]),
          const SizedBox(width: 8),
          colonna(context.l.colDisponibile, _campiTotale[2]),
        ],
      ),
    );
  }
}

/// Intestazione della tabella che resta ferma in alto scorrendo il budget:
/// nomi dei mesi (se affiancati) e colonne Categoria, Assegnato, Speso,
/// Disponibile.
class _IntestazioneFissa extends SliverPersistentHeaderDelegate {
  _IntestazioneFissa({required this.tabella, required this.altezza});

  final _TabellaBudget tabella;
  final double altezza;

  @override
  double get minExtent => altezza;

  @override
  double get maxExtent => altezza;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Colori.superficie,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Colori.raggioCarta),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      elevation: overlapsContent ? 2 : 0,
      child: tabella.intestazione(context),
    );
  }

  @override
  bool shouldRebuild(_IntestazioneFissa vecchio) => true;
}

/// Corpo della tabella sotto l'intestazione fissa: stesso riquadro, senza il
/// bordo in alto.
class _CorpoTabella extends StatelessWidget {
  const _CorpoTabella({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final raggio = BorderRadius.vertical(
      bottom: Radius.circular(Colori.raggioCarta),
    );
    return Material(
      color: Colori.superficie,
      borderRadius: raggio,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: raggio,
          border: Border(
            left: BorderSide(color: Colori.bordo),
            right: BorderSide(color: Colori.bordo),
            bottom: BorderSide(color: Colori.bordo),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Scelta di quanti mesi affiancare; quelli che non entrano nella finestra
/// sono disattivati.
class _SceltaMesi extends StatelessWidget {
  const _SceltaMesi({required this.massimo, required this.mostrati});

  final int massimo;
  final int mostrati;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.l.mesiEtichetta,
          style: stile(peso: 600, colore: Colori.testoTenue),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: context.l.mesiAffiancati,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(44, 44),
              selectedBackgroundColor: Colori.fondoSelezione,
              selectedForegroundColor: Colori.accentoScuro,
            ),
            segments: [
              for (var i = 1; i <= StatoApp.massimoMesiAffiancati; i++)
                ButtonSegment(
                  value: i,
                  label: Text('$i'),
                  enabled: i <= massimo,
                ),
            ],
            selected: {mostrati},
            onSelectionChanged: (scelta) =>
                StatoApp.leggi(context).mesiAffiancati = scelta.first,
          ),
        ),
      ],
    );
  }
}

class _RiquadroDaAssegnare extends StatelessWidget {
  const _RiquadroDaAssegnare({required this.dati, this.esteso = false});

  final DatiBudget dati;
  final bool esteso;

  @override
  Widget build(BuildContext context) {
    final daAssegnare = dati.riepilogo.daAssegnare;
    // Con la barra in alto niente riquadro pieno: il numero parla da sé.
    final leggero = Colori.disposizione == Disposizione.alta;
    final sopra = leggero
        ? (daAssegnare < 0 ? Colori.avviso : Colori.accento)
        : (daAssegnare < 0 ? Colori.suAccento : Colori.suPrimario);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
      decoration: BoxDecoration(
        color: leggero
            ? null
            : (daAssegnare < 0 ? Colori.avviso : Colori.primario),
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
      ),
      child: Row(
        mainAxisSize: esteso ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Flexible(
            fit: esteso ? FlexFit.tight : FlexFit.loose,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  daAssegnare < 0
                      ? context.l.assegnatoInEccesso
                      : context.l.daAssegnare,
                  style: stile(dimensione: 12, peso: 500, colore: sopra),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    euro(daAssegnare),
                    style: stile(
                      dimensione: esteso ? 22 : 24,
                      peso: 700,
                      titolo: true,
                      cifre: true,
                      colore: sopra,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (daAssegnare < 0 && dati.tutte.isNotEmpty) ...[
            IconButton(
              tooltip: context.l.copriEccesso,
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.swap_vert, color: sopra),
              onPressed: () => mostraCopriEccesso(context, dati.riepilogo),
            ),
          ],
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: leggero ? Colori.primario : Colori.superficie,
              foregroundColor: leggero
                  ? Colori.suPrimario
                  : Colori.accentoScuro,
            ),
            onPressed: dati.tutte.isEmpty
                ? null
                : () => mostraAssegna(
                    context,
                    dati.riepilogo,
                    dati.tutteConGruppo,
                  ),
            child: Text(context.l.assegnaTitolo),
          ),
          if (dati.tutte.isNotEmpty)
            MenuRiempi(
              categorie: dati.tutte,
              riepilogo: dati.riepilogo,
              colore: sopra,
            ),
        ],
      ),
    );
  }
}
