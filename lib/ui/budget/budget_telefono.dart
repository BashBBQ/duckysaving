// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_budget.dart';

class _BudgetTelefono extends StatefulWidget {
  const _BudgetTelefono({required this.dati});

  final DatiBudget dati;

  @override
  State<_BudgetTelefono> createState() => _BudgetTelefonoState();
}

/// Spostamento orizzontale che basta, da solo, a cambiare mese.
const _distanzaCambioMese = 80.0;

/// Con un gesto rapido basta uno spostamento più corto.
const _distanzaScattoMese = 30.0;
const _velocitaScattoMese = 400.0;

class _BudgetTelefonoState extends State<_BudgetTelefono>
    with SingleTickerProviderStateMixin {
  bool _nascosteAperte = false;

  late final _scorrimento = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  double _spostamento = 0;

  /// Il mese chiesto con lo scorrimento, finché non arrivano i suoi dati.
  Mese? _meseInArrivo;

  /// Da che lato entra il mese nuovo: 1 da destra, -1 da sinistra.
  double _lato = 1;

  @override
  void didUpdateWidget(_BudgetTelefono precedente) {
    super.didUpdateWidget(precedente);
    if (dati.riepilogo.mese == _meseInArrivo) {
      _meseInArrivo = null;
      _scorrimento.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _scorrimento.dispose();
    super.dispose();
  }

  /// Verso destra il mese precedente, verso sinistra il successivo.
  void _fineScorrimento(DragEndDetails fine) {
    final dx = _spostamento;
    final velocita = fine.primaryVelocity ?? 0;
    final rapido = velocita.abs() >= _velocitaScattoMese;
    // Un gesto rapido all'indietro annulla.
    if (rapido && velocita.sign != dx.sign) return;
    final soglia = rapido ? _distanzaScattoMese : _distanzaCambioMese;
    if (dx.abs() < soglia) return;
    final stato = StatoApp.leggi(context);
    _lato = dx < 0 ? 1 : -1;
    final nuovo = dx < 0 ? stato.mese.successivo : stato.mese.precedente;
    _meseInArrivo = nuovo;
    stato.mese = nuovo;
  }

  DatiBudget get dati => widget.dati;

  String _dettaglio(BuildContext context, VoceBudget v, Mese mese) {
    final l = context.l;
    if (v.obiettivo != null) return testoObiettivo(l, v, mese);
    return l.budgetSpesoDi(
      formattaImporto(v.speso, conValuta: Lingua.inglese),
      formattaImporto(v.assegnato, conValuta: Lingua.inglese),
    );
  }

  /// Tasto "categorie nascoste" e, aperto, l'elenco con gli importi.
  Widget _nascoste(BuildContext context) {
    if (dati.nascoste.isEmpty) return const SizedBox.shrink();
    final aperte = _nascosteAperte;
    final mese = dati.riepilogo.mese;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TextButton.icon(
              onPressed: () => setState(() => _nascosteAperte = !aperte),
              icon: Icon(
                aperte
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              label: Text(
                aperte
                    ? context.l.nascondiCategorieNascoste(dati.nascoste.length)
                    : context.l.mostraCategorieNascoste(dati.nascoste.length),
              ),
            ),
          ),
        ),
        if (aperte)
          for (final (g, c) in dati.nascoste)
            Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colori.bordoLeggero)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.nome, style: stile(dimensione: 15)),
                        Text(
                          g.nome,
                          style: stile(
                            dimensione: 12,
                            colore: Colori.testoTenue,
                          ),
                        ),
                        if (dati.voceNascosta(c.id) case final v?)
                          Text(
                            _dettaglio(context, v, mese),
                            style: stileSpeso(
                              v,
                              stile(dimensione: 12, colore: Colori.testoTenue),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  PastigliaImporto(
                    testo: euro(dati.voceNascosta(c.id)?.disponibile ?? 0),
                    centesimi: dati.voceNascosta(c.id)?.disponibile ?? 0,
                  ),
                  IconButton(
                    tooltip: context.l.ripristinaNome(c.nome),
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                    onPressed: () =>
                        StatoApp.leggi(context).db.impostaNascosta(c.id, false),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = dati.riepilogo;
    final elementi = _elementi(dati);
    final carte = Colori.disposizione == Disposizione.carte;
    final tessere = Colori.disposizione == Disposizione.icone;
    int indiceGruppo(String id) =>
        dati.gruppi.indexWhere((g) => g.gruppo.id == id);

    Widget elemento(int indice) {
      final e = elementi[indice];
      final chiave = _chiaveElemento(e);
      switch (e) {
        case _ElementoGruppo(gruppo: final g, :final categorie):
          // Anche il gruppo si trascina dopo una pressione lunga.
          return ReorderableDelayedDragStartListener(
            key: chiave,
            index: indice,
            child: Container(
              margin: carte
                  ? const EdgeInsets.fromLTRB(10, 12, 10, 0)
                  : EdgeInsets.zero,
              decoration: BoxDecoration(
                // A riquadri il titolo del gruppo sta sul fondo.
                color: tessere ? null : Colori.fondoGruppoTelefono,
                borderRadius: carte
                    ? BorderRadius.vertical(
                        top: Radius.circular(Colori.raggioCarta),
                        bottom: categorie.isEmpty
                            ? Radius.circular(Colori.raggioCarta)
                            : Radius.zero,
                      )
                    : null,
              ),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  // Expanded, senza Spacer: al nome va tutto lo spazio libero,
                  // non la metà, e non si spezza a metà parola.
                  Expanded(
                    child: Row(
                      children: [
                        if (!_classica) _Segno(indiceGruppo(g.id)),
                        Flexible(
                          child: Text(
                            g.nome,
                            style: stile(dimensione: 17, peso: 700),
                          ),
                        ),
                        MenuStorico(
                          categorie: categorie,
                          ambito: context.l.ambitoGruppo(g.nome),
                        ),
                        MenuGruppo(gruppo: g),
                      ],
                    ),
                  ),
                  _quotaGruppo(categorie, dati, r, 11),
                  MenuAssegnato(
                    key: ValueKey('assegnato-${g.id}'),
                    categorie: categorie,
                    riepilogo: r,
                    ambito: context.l.ambitoGruppo(g.nome),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 12,
                      ),
                      child: Text(
                        euro(dati.somma(categorie, (v) => v.disponibile)),
                        style: stile(dimensione: 13, peso: 600, cifre: true),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        case _ElementoCategoria(categoria: final c):
          final v = r.voce(c.id)!;
          final ultima =
              indice == elementi.length - 1 ||
              elementi[indice + 1] is _ElementoGruppo;
          final angoli = tessere
              ? BorderRadius.circular(Colori.raggioCarta)
              : carte && ultima
              ? BorderRadius.vertical(
                  bottom: Radius.circular(Colori.raggioCarta),
                )
              : BorderRadius.zero;
          // Sul telefono si trascina dopo una pressione lunga.
          return ReorderableDelayedDragStartListener(
            key: chiave,
            index: indice,
            child: Padding(
              padding: tessere
                  ? const EdgeInsets.fromLTRB(12, 0, 12, 8)
                  : carte
                  ? const EdgeInsets.symmetric(horizontal: 10)
                  : EdgeInsets.zero,
              child: Material(
                color: Colori.superficie,
                borderRadius: angoli,
                clipBehavior: _classica ? Clip.none : Clip.antiAlias,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  decoration: tessere
                      ? null
                      : BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Colori.bordoLeggero),
                          ),
                        ),
                  child: Row(
                    children: [
                      // Il nome mostra le spese del mese che formano lo speso.
                      Expanded(
                        child: InkWell(
                          onTap: () => mostraSpeseCategoria(context, c, r.mese),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.nome, style: stile(dimensione: 15)),
                                Text(
                                  _dettaglio(context, v, r.mese),
                                  style: v.obiettivo == null
                                      ? stileSpeso(
                                          v,
                                          stile(
                                            dimensione: 12,
                                            colore: Colori.testoTenue,
                                          ),
                                        )
                                      : stile(
                                          dimensione: 12,
                                          colore: Colori.testoTenue,
                                        ),
                                ),
                                if (!_classica) ...[
                                  const SizedBox(height: 6),
                                  _Barra(v, indiceGruppo(c.gruppoId)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      // La parte con il disponibile apre la modifica.
                      // Con una pressione lunga, il menu dell'assegnato.
                      InkWell(
                        onTap: () => mostraAzioniCategoria(context, c, v),
                        child: MenuAssegnato(
                          key: ValueKey('assegnato-${c.id}'),
                          categorie: [c],
                          riepilogo: r,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Center(
                              widthFactor: 1,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  6,
                                  16,
                                  6,
                                ),
                                child: DisponibileConFreccia(
                                  categoria: c,
                                  child: PastigliaImporto(
                                    testo: euro(v.disponibile),
                                    centesimi: v.disponibile,
                                  ),
                                ),
                              ),
                            ),
                          ),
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

    final intestazione = Container(
      color: _classica ? Colori.barra : Colori.fondo,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 16,
        16,
        14,
      ),
      child: Column(
        children: [
          // Il tasto banche ha il suo posto a destra del selettore (che
          // occupa il resto): così non copre la freccia del mese
          // successivo sugli schermi stretti.
          Row(
            children: [
              Expanded(
                child: SelettoreMese(
                  mese: r.mese,
                  chiaro: _classica,
                  dimensione: 20,
                ),
              ),
              PulsanteAggiornaBanche(chiaro: _classica),
            ],
          ),
          const SizedBox(height: 12),
          _RiquadroDaAssegnare(dati: dati, esteso: true),
        ],
      ),
    );

    final contenuto = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: ContoDaAssegnareATendina(riepilogo: r),
        ),
        SpesePreviste(mese: r.mese, telefono: true),
        const AvvisoConsensi(telefono: true),
        const AvvisoPrevisione(telefono: true),
        const AvvisoRicorrenti(telefono: true),
        const AvvisoDivisioni(),
        PromemoriaFineMese(riepilogo: r, telefono: true),
        if (dati.gruppi.isNotEmpty) _TotaleTelefono(dati: dati),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            footer: _nascoste(context),
            buildDefaultDragHandles: false,
            proxyDecorator: _decoraTrascinamento,
            itemCount: elementi.length,
            itemBuilder: (context, i) => elemento(i),
            onReorderItem: (da, a) => _spostaElemento(context, elementi, da, a),
          ),
        ),
      ],
    );

    // Solo col dito o la penna: col mouse, in una finestra stretta, non
    // cambia nulla. Lo scorrimento verticale e il trascinamento dopo una
    // pressione lunga restano alla lista.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      supportedDevices: const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
      },
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (_) => _spostamento = 0,
      onHorizontalDragUpdate: (d) => _spostamento += d.primaryDelta ?? 0,
      onHorizontalDragEnd: _fineScorrimento,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          intestazione,
          Expanded(
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _scorrimento,
                builder: (context, figlio) {
                  final resto =
                      1 - Curves.easeOut.transform(_scorrimento.value);
                  return FractionalTranslation(
                    translation: Offset(_lato * 0.35 * resto, 0),
                    child: Opacity(opacity: 1 - resto, child: figlio),
                  );
                },
                child: contenuto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Il disponibile di una categoria con, a sinistra, la freccia «lo
/// sforamento passa alla categoria del mese successivo» quando la categoria
/// è impostata così. Nelle colonne strette si rimpicciolisce invece di
/// uscire dalla cella.
class DisponibileConFreccia extends StatelessWidget {
  const DisponibileConFreccia({
    super.key,
    required this.categoria,
    required this.child,
  });

  final Categoria categoria;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (categoria.sforamento != GestioneSforamento.categoria) return child;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: context.l.sforamentoPassaTooltip,
            child: Icon(
              Icons.redo,
              key: Key('freccia-sforamento-disponibile'),
              size: 14,
              color: Colori.testoTenue,
            ),
          ),
          const SizedBox(width: 4),
          child,
        ],
      ),
    );
  }
}
