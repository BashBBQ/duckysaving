// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_budget.dart';

class _TabellaBudget extends StatelessWidget {
  const _TabellaBudget({required this.mesi, this.nascosteAperte = false});

  /// Mesi da mostrare; con più di uno ogni mese ha le sue tre colonne.
  final List<DatiBudget> mesi;

  /// Mostra sotto la tabella le categorie nascoste, con i loro importi.
  final bool nascosteAperte;

  /// Altezza dell'intestazione fissa: la riga dei mesi (se affiancati) e
  /// quella delle colonne.
  double get altezzaIntestazione => (affiancati ? 100 : 40) + _altezzaTotale;

  /// Altezza della riga TOTALE, fissa sotto i nomi delle colonne.
  static const _altezzaTotale = 40.0;

  DatiBudget get dati => mesi.first;
  bool get affiancati => mesi.length > 1;

  static const _colonne = [130.0, 130.0, 150.0];
  static const _colonneAffiancate = [88.0, 88.0, 108.0];

  /// Le tre celle (assegnato, speso, disponibile) di un mese.
  Widget _celle(List<Widget> valori) {
    if (!affiancati) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < valori.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: SizedBox(
                width: _colonne[i],
                child: Align(
                  alignment: Alignment.centerRight,
                  child: valori[i],
                ),
              ),
            ),
        ],
      );
    }
    return Container(
      width: larghezzaMeseAffiancato,
      padding: const EdgeInsets.only(left: 12, right: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: Colori.bordoLeggero)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < valori.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            SizedBox(
              width: _colonneAffiancate[i],
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: valori[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _riga({
    Key? key,
    required Widget nome,
    required List<Widget> blocchi,
    Widget? maniglia,
    Color? fondo,
    double altezzaMinima = 0,
    bool bordo = false,
    VoidCallback? onTap,
    // A carte: arrotonda l'inizio e la fine del riquadro di un gruppo.
    bool primaDiCarta = false,
    bool ultimaDiCarta = false,
  }) {
    final contenuto = Container(
      constraints: BoxConstraints(minHeight: altezzaMinima),
      padding: const EdgeInsets.fromLTRB(4, 6, 20, 6),
      decoration: BoxDecoration(
        color: fondo,
        border: bordo
            ? Border(top: BorderSide(color: Colori.bordoLeggero))
            : null,
      ),
      child: Row(
        children: [
          SizedBox(width: 28, child: maniglia),
          Expanded(child: nome),
          ...blocchi,
        ],
      ),
    );
    var riga = onTap == null
        ? contenuto
        : Material(
            color: Colori.superficie,
            child: InkWell(onTap: onTap, child: contenuto),
          );
    if (primaDiCarta || ultimaDiCarta) {
      final angolo = Radius.circular(Colori.raggioCarta);
      riga = Padding(
        padding: EdgeInsets.only(top: primaDiCarta ? 12 : 0),
        child: ClipRRect(
          borderRadius: BorderRadius.vertical(
            top: primaDiCarta ? angolo : Radius.zero,
            bottom: ultimaDiCarta ? angolo : Radius.zero,
          ),
          child: riga,
        ),
      );
    }
    return KeyedSubtree(key: key, child: riga);
  }

  /// Intestazione di un mese quando i mesi sono affiancati: nome, "Da
  /// assegnare" e le azioni per assegnare in quel mese.
  Widget _intestazioneMese(BuildContext context, DatiBudget d) {
    final r = d.riepilogo;
    final negativo = r.daAssegnare < 0;
    return Container(
      width: larghezzaMeseAffiancato,
      padding: const EdgeInsets.only(left: 12, right: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: Colori.bordoLeggero)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titoloMese(r.mese),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: stile(peso: 600),
                ),
                Text(
                  '${negativo ? context.l.assegnatoInEccesso : context.l.daAssegnare} '
                  '${euro(r.daAssegnare)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: stile(
                    dimensione: 12,
                    peso: 600,
                    cifre: true,
                    colore: negativo ? Colori.avviso : Colori.accentoScuro,
                  ),
                ),
              ],
            ),
          ),
          if (d.tutte.isNotEmpty) ...[
            if (negativo)
              IconButton(
                tooltip: context.l.copriEccesso,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.swap_vert, size: 20, color: Colori.avviso),
                onPressed: () => mostraCopriEccesso(context, r),
              ),
            IconButton(
              tooltip: context.l.assegnaAMese(r.mese.nome),
              icon: Icon(
                Icons.add_circle_outline,
                size: 20,
                color: Colori.accento,
              ),
              onPressed: () => mostraAssegna(context, r, d.tutteConGruppo),
            ),
            MenuStorico(
              categorie: d.tutte,
              ambito: context.l.ambitoTutteCategorie,
              mesi: [r.mese],
            ),
          ],
        ],
      ),
    );
  }

  /// Righe d'intestazione: mesi (se affiancati) e nomi delle colonne.
  Widget intestazione(BuildContext context) {
    final etichette = _celle([
      Text(context.l.colAssegnato.toUpperCase(), style: stileIntestazione),
      Text(context.l.colSpeso.toUpperCase(), style: stileIntestazione),
      Text(context.l.colDisponibile.toUpperCase(), style: stileIntestazione),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (affiancati)
          _riga(
            nome: const SizedBox(),
            blocchi: [for (final d in mesi) _intestazioneMese(context, d)],
            altezzaMinima: 60,
          ),
        _riga(
          nome: Text(
            context.l.categoria.toUpperCase(),
            style: stileIntestazione,
          ),
          blocchi: [for (final _ in mesi) etichette],
          altezzaMinima: 40,
        ),
        _riga(
          key: const ValueKey('riga-totale'),
          fondo: Colori.fondoTotale,
          altezzaMinima: _altezzaTotale,
          bordo: true,
          nome: Text(context.l.totale.toUpperCase(), style: stile(peso: 700)),
          blocchi: [
            for (final d in mesi)
              _celle([
                for (final (i, campo) in _campiTotale.indexed)
                  Padding(
                    padding: EdgeInsets.only(right: i == 2 ? 10 : 0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        euro(d.somma(d.tutte, campo)),
                        maxLines: 1,
                        style: stile(peso: 700, cifre: true),
                      ),
                    ),
                  ),
              ]),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = dati.riepilogo;
    final cifre = stile(cifre: true);
    final cifreTenui = stile(cifre: true, colore: Colori.testoTenue);
    final gruppo = stile(peso: 600, cifre: true);
    final nomeGruppo = stile(dimensione: 17, peso: 700);
    final mesiMostrati = [for (final d in mesi) d.riepilogo.mese];

    if (dati.gruppi.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          context.l.nessunaCategoriaAncora,
          style: stile(colore: Colori.testoTenue),
        ),
      );
    }

    final elementi = _elementi(dati);
    final carte = Colori.disposizione == Disposizione.carte;
    int indiceGruppo(String id) =>
        dati.gruppi.indexWhere((g) => g.gruppo.id == id);
    Widget elemento(int indice) {
      final e = elementi[indice];
      final chiave = _chiaveElemento(e);
      switch (e) {
        case _ElementoGruppo(gruppo: final g, :final categorie):
          return _riga(
            key: chiave,
            fondo: Colori.fondoGruppo,
            altezzaMinima: 44,
            primaDiCarta: carte,
            ultimaDiCarta: carte && categorie.isEmpty,
            maniglia: ReorderableDragStartListener(
              index: indice,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Tooltip(
                  message: context.l.trascinaSpostaGruppo,
                  child: Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: Colori.bordoCampo,
                  ),
                ),
              ),
            ),
            nome: Row(
              children: [
                if (!_classica) _Segno(indiceGruppo(g.id)),
                Flexible(child: Text(g.nome, style: nomeGruppo)),
                _quotaGruppo(categorie, dati, r, 13),
                MenuStorico(
                  categorie: categorie,
                  ambito: context.l.ambitoGruppo(g.nome),
                  mesi: affiancati ? mesiMostrati : null,
                ),
                MenuGruppo(gruppo: g),
              ],
            ),
            blocchi: [
              for (final d in mesi)
                _celle([
                  MenuAssegnato(
                    key: affiancati
                        ? ValueKey(
                            'assegnato-${g.id}-${d.riepilogo.mese.chiave}',
                          )
                        : ValueKey('assegnato-${g.id}'),
                    categorie: categorie,
                    riepilogo: d.riepilogo,
                    ambito: context.l.ambitoGruppo(g.nome),
                    child: Text(
                      euro(d.somma(categorie, (v) => v.assegnato)),
                      style: gruppo,
                    ),
                  ),
                  Text(euro(d.somma(categorie, (v) => v.speso)), style: gruppo),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      euro(d.somma(categorie, (v) => v.disponibile)),
                      style: gruppo,
                    ),
                  ),
                ]),
            ],
          );
        case _ElementoCategoria(categoria: final c):
          final v = r.voce(c.id)!;
          Widget celleCategoria(DatiBudget d) {
            final voce = d.riepilogo.voce(c.id)!;
            final celle = _celle([
              MenuAssegnato(
                key: affiancati
                    ? ValueKey('assegnato-${c.id}-${d.riepilogo.mese.chiave}')
                    : ValueKey('assegnato-${c.id}'),
                categorie: [c],
                riepilogo: d.riepilogo,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(euro(voce.assegnato), style: cifre),
                ),
              ),
              _CifraSpeso(
                testo: euro(voce.speso),
                stile: stileSpeso(voce, cifreTenui),
                onTap: () => mostraSpeseCategoria(context, c, d.riepilogo.mese),
              ),
              DisponibileConFreccia(
                categoria: c,
                child: PastigliaImporto(
                  testo: euro(voce.disponibile),
                  centesimi: voce.disponibile,
                ),
              ),
            ]);
            if (!affiancati) return celle;
            // Ogni mese si tocca a sé: si cambia l'assegnato di quel mese.
            return Tooltip(
              message: '${c.nome}, ${d.riepilogo.mese.nome}',
              waitDuration: const Duration(milliseconds: 600),
              child: InkWell(
                onTap: () => mostraAzioniCategoria(
                  context,
                  c,
                  voce,
                  meseScelto: d.riepilogo.mese,
                ),
                child: celle,
              ),
            );
          }

          final gruppoIndice = indiceGruppo(c.gruppoId);
          // La barra sta a metà riga a carte, sotto il nome negli altri
          // aspetti; il Classico ha solo quella dell'obiettivo.
          final barraAccanto = carte && !affiancati;
          return _riga(
            key: chiave,
            bordo: true,
            altezzaMinima: 48,
            ultimaDiCarta:
                carte &&
                (indice == elementi.length - 1 ||
                    elementi[indice + 1] is _ElementoGruppo),
            onTap: () =>
                mostraAzioniCategoria(context, c, v, meseScelto: r.mese),
            maniglia: ReorderableDragStartListener(
              index: indice,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Tooltip(
                  message: context.l.trascinaSposta,
                  child: Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: Colori.bordoCampo,
                  ),
                ),
              ),
            ),
            nome: () {
              final testi = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(c.nome, style: stile(dimensione: 14)),
                      ),
                      if (c.sforamento == GestioneSforamento.categoria)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Tooltip(
                            message: context.l.sforamentoPassaTooltip,
                            child: Icon(
                              Icons.redo,
                              size: 14,
                              color: Colori.testoTenue,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (!_classica) ...[
                    if (!barraAccanto) ...[
                      const SizedBox(height: 4),
                      SizedBox(
                        width: affiancati ? 90 : 180,
                        child: _Barra(v, gruppoIndice),
                      ),
                    ],
                    if (v.obiettivo != null)
                      Text(
                        testoObiettivo(context.l, v, r.mese),
                        maxLines: affiancati ? 1 : null,
                        overflow: affiancati ? TextOverflow.ellipsis : null,
                        style: stile(dimensione: 12, colore: Colori.testoTenue),
                      ),
                  ],
                  if (_classica && v.obiettivo != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: SizedBox(
                            width: affiancati ? 90 : 140,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: v.obiettivo!.percentuale / 100,
                                minHeight: 6,
                                backgroundColor: Colori.bordo,
                                color: Colori.accento,
                                semanticsLabel: context.l.avanzamentoObiettivo,
                                semanticsValue: '${v.obiettivo!.percentuale}%',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            testoObiettivo(context.l, v, r.mese),
                            maxLines: affiancati ? 1 : null,
                            overflow: affiancati ? TextOverflow.ellipsis : null,
                            style: stile(
                              dimensione: 12,
                              colore: Colori.testoTenue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
              if (!barraAccanto) return testi;
              return Row(
                children: [
                  Expanded(flex: 2, child: testi),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: _Barra(v, gruppoIndice)),
                ],
              );
            }(),
            blocchi: [for (final d in mesi) celleCategoria(d)],
          );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          proxyDecorator: _decoraTrascinamento,
          itemCount: elementi.length,
          itemBuilder: (context, i) => elemento(i),
          onReorderStart: (_) {
            AutoscorrimentoTrascinamento.di(context)?.value = true;
          },
          onReorderEnd: (_) {
            AutoscorrimentoTrascinamento.di(context)?.value = false;
          },
          onReorderItem: (da, a) => _spostaElemento(context, elementi, da, a),
        ),
        if (nascosteAperte) ..._righeNascoste(context),
      ],
    );
  }

  /// Categorie nascoste, sotto il budget: gli stessi importi delle altre
  /// categorie, e il tasto per ripristinarle.
  List<Widget> _righeNascoste(BuildContext context) {
    final cifre = stile(cifre: true);
    final cifreTenui = stile(cifre: true, colore: Colori.testoTenue);
    return [
      _riga(
        fondo: Colori.fondoGruppo,
        altezzaMinima: 40,
        bordo: true,
        nome: Text(
          context.l.categorieNascoste.toUpperCase(),
          style: stileIntestazione,
        ),
        blocchi: const [],
      ),
      for (final (g, c) in dati.nascoste)
        _riga(
          key: ValueKey('nascosta-${c.id}'),
          bordo: true,
          altezzaMinima: 48,
          nome: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nome, style: stile(dimensione: 14)),
                    Text(
                      g.nome,
                      style: stile(dimensione: 12, colore: Colori.testoTenue),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () =>
                    StatoApp.leggi(context).db.impostaNascosta(c.id, false),
                child: Text(context.l.ripristina),
              ),
            ],
          ),
          blocchi: [
            for (final d in mesi)
              () {
                final voce = d.voceNascosta(c.id);
                return _celle([
                  Text(euro(voce?.assegnato ?? 0), style: cifre),
                  Text(
                    euro(voce?.speso ?? 0),
                    style: voce == null
                        ? cifreTenui
                        : stileSpeso(voce, cifreTenui),
                  ),
                  PastigliaImporto(
                    testo: euro(voce?.disponibile ?? 0),
                    centesimi: voce?.disponibile ?? 0,
                  ),
                ]);
              }(),
          ],
        ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Telefono
