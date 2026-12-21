// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_budget.dart';

// I pezzi del Budget che cambiano con l'aspetto. Il Classico non li usa.

bool get _classica => Colori.disposizione == Disposizione.classica;

/// Il colore del gruppo in posizione [i], lo stesso dei grafici.
Color _coloreGruppo(int i) => Colori.attuale.gruppi[i % 8];

/// Quadratino del gruppo davanti al suo nome.
class _Segno extends StatelessWidget {
  const _Segno(this.indice);

  final int indice;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    margin: const EdgeInsets.only(right: 8),
    decoration: BoxDecoration(
      color: _coloreGruppo(indice),
      borderRadius: BorderRadius.circular(Colori.raggio / 3),
    ),
  );
}

/// Quanto è avanzata una categoria: l'obiettivo, o lo speso sull'assegnato.
/// Sforata è piena e del colore di avviso.
class _Barra extends StatelessWidget {
  const _Barra(this.voce, this.indiceGruppo);

  final VoceBudget voce;
  final int indiceGruppo;

  @override
  Widget build(BuildContext context) {
    final v = voce;
    final sforata = v.disponibile < 0;
    final quota = sforata
        ? 1.0
        : v.obiettivo != null
        ? v.obiettivo!.percentuale / 100
        : v.assegnato > 0
        ? (v.speso / v.assegnato).clamp(0.0, 1.0)
        : (v.speso > 0 ? 1.0 : 0.0);
    final altezza = switch (Colori.disposizione) {
      Disposizione.alta => 3.0,
      Disposizione.carte => 9.0,
      _ => 6.0,
    };
    final barra = ClipRRect(
      borderRadius: BorderRadius.circular(altezza / 2),
      child: LinearProgressIndicator(
        value: quota,
        minHeight: altezza,
        backgroundColor: Colori.bordo,
        color: sforata ? Colori.avviso : _coloreGruppo(indiceGruppo),
        semanticsLabel: v.obiettivo == null
            ? context.l.colSpeso
            : context.l.avanzamentoObiettivo,
        semanticsValue: '${(quota * 100).round()}%',
      ),
    );
    return barra;
  }
}

/// Assegnato, speso e disponibile del mese in tre riquadri.
class _RiquadriTotali extends StatelessWidget {
  const _RiquadriTotali({required this.riepilogo});

  final RiepilogoBudget riepilogo;

  @override
  Widget build(BuildContext context) {
    final r = riepilogo;
    Widget riquadro(String etichetta, int importo) => Expanded(
      child: Riquadro(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etichetta,
                style: stile(dimensione: 12, colore: Colori.testoTenue),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  euro(importo),
                  style: stile(dimensione: 20, peso: 800, cifre: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            riquadro(context.l.totaleAssegnatoMese, r.totaleAssegnato),
            const SizedBox(width: 12),
            riquadro(context.l.totaleSpesoMese, r.totaleSpeso),
            const SizedBox(width: 12),
            riquadro(context.l.totaleDisponibileCategorie, r.totaleDisponibile),
          ],
        ),
        SpesePreviste(mese: r.mese),
      ],
    );
  }
}

/// Dove finisce, in [_spostaElemento], l'elemento [da] rilasciato su
/// [bersaglio]: una categoria lasciata su un gruppo entra in quel gruppo.
int _indiceRilascio(List<_Elemento> elementi, int da, int bersaglio) =>
    elementi[da] is _ElementoCategoria &&
        elementi[bersaglio] is _ElementoGruppo &&
        da > bersaglio
    ? bersaglio + 1
    : bersaglio;

/// Il budget di un mese a riquadri: un titolo per gruppo e una tessera per
/// categoria. Si riordina trascinando la maniglia su un'altra tessera o su un
/// gruppo.
class _GrigliaBudget extends StatelessWidget {
  const _GrigliaBudget({required this.dati});

  final DatiBudget dati;

  /// Larghezza minima di una tessera: decide quante ne stanno in una riga.
  static const _larghezzaTessera = 230.0;

  Widget _maniglia(BuildContext context, int indice, String nome) {
    final icona = Icon(
      Icons.drag_indicator,
      size: 18,
      color: Colori.testoTenue,
    );
    final trascinando = AutoscorrimentoTrascinamento.di(context);
    return Draggable<int>(
      data: indice,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: () => trascinando?.value = true,
      onDragEnd: (_) => trascinando?.value = false,
      feedback: Material(
        elevation: 4,
        color: Colori.superficie,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(nome, style: stile(peso: 600)),
        ),
      ),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Tooltip(message: context.l.trascinaSposta, child: icona),
      ),
    );
  }

  Widget _bersaglio(
    BuildContext context,
    List<_Elemento> elementi,
    int indice,
    Widget figlio,
  ) => DragTarget<int>(
    // Un gruppo si lascia solo su un altro gruppo.
    onWillAcceptWithDetails: (d) =>
        d.data != indice &&
        (elementi[d.data] is _ElementoCategoria ||
            elementi[indice] is _ElementoGruppo),
    onAcceptWithDetails: (d) => _spostaElemento(
      context,
      elementi,
      d.data,
      _indiceRilascio(elementi, d.data, indice),
    ),
    builder: (context, candidati, _) => DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
        border: candidati.isEmpty
            ? null
            : Border.all(color: Colori.accento, width: 2),
      ),
      child: figlio,
    ),
  );

  Widget _titolo(
    BuildContext context,
    int indiceGruppo,
    GruppoCategorie g,
    List<Categoria> categorie,
    Widget maniglia,
  ) {
    final r = dati.riepilogo;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Row(
        children: [
          maniglia,
          const SizedBox(width: 8),
          _Segno(indiceGruppo),
          Flexible(
            child: Text(g.nome, style: stile(dimensione: 16, peso: 700)),
          ),
          _quotaGruppo(categorie, dati, r, 12),
          MenuStorico(
            categorie: categorie,
            ambito: context.l.ambitoGruppo(g.nome),
          ),
          MenuGruppo(gruppo: g),
          const Spacer(),
          MenuAssegnato(
            key: ValueKey('assegnato-${g.id}'),
            categorie: categorie,
            riepilogo: r,
            ambito: context.l.ambitoGruppo(g.nome),
            child: Text(
              '${context.l.colAssegnato} '
              '${euro(dati.somma(categorie, (v) => v.assegnato))}',
              style: stile(
                dimensione: 13,
                colore: Colori.testoTenue,
                cifre: true,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            euro(dati.somma(categorie, (v) => v.disponibile)),
            style: stile(peso: 700, cifre: true),
          ),
        ],
      ),
    );
  }

  Widget _tessera(
    BuildContext context,
    int indiceGruppo,
    Categoria c,
    Widget maniglia,
  ) {
    final r = dati.riepilogo;
    final v = r.voce(c.id)!;
    final tenue = stile(dimensione: 12, colore: Colori.testoTenue, cifre: true);
    return Riquadro(
      child: InkWell(
        onTap: () => mostraAzioniCategoria(context, c, v, meseScelto: r.mese),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: stile(dimensione: 13, colore: Colori.testoTenue),
                    ),
                  ),
                  if (c.sforamento == GestioneSforamento.categoria)
                    Tooltip(
                      message: context.l.sforamentoPassaTooltip,
                      child: Icon(
                        Icons.redo,
                        size: 14,
                        color: Colori.testoTenue,
                      ),
                    ),
                  maniglia,
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  euro(v.disponibile),
                  style: stile(
                    dimensione: 22,
                    peso: 800,
                    cifre: true,
                    colore: v.disponibile < 0
                        ? Colori.avviso
                        : v.disponibile == 0
                        ? Colori.testoTenue
                        : Colori.testo,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _Barra(v, indiceGruppo),
              const SizedBox(height: 8),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(context.l.colSpeso, style: tenue),
                  _CifraSpeso(
                    testo: euro(v.speso),
                    stile: stileSpeso(v, tenue),
                    onTap: () => mostraSpeseCategoria(context, c, r.mese),
                  ),
                  Text('·', style: tenue),
                  Text(context.l.colAssegnato, style: tenue),
                  MenuAssegnato(
                    key: ValueKey('assegnato-${c.id}'),
                    categorie: [c],
                    riepilogo: r,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(euro(v.assegnato), style: tenue),
                    ),
                  ),
                ],
              ),
              if (v.obiettivo != null)
                Text(testoObiettivo(context.l, v, r.mese), style: tenue),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final elementi = _elementi(dati);
    return LayoutBuilder(
      builder: (context, vincoli) {
        final colonne = (vincoli.maxWidth ~/ _larghezzaTessera).clamp(1, 4);
        final larghezza = (vincoli.maxWidth - 12 * (colonne - 1)) / colonne;
        final pezzi = <Widget>[];
        var tessere = <Widget>[];
        var indiceGruppo = -1;
        void chiudiGruppo() {
          if (tessere.isEmpty) return;
          pezzi.add(Wrap(spacing: 12, runSpacing: 12, children: tessere));
          tessere = [];
        }

        for (final (i, e) in elementi.indexed) {
          switch (e) {
            case _ElementoGruppo(:final gruppo, :final categorie):
              chiudiGruppo();
              indiceGruppo++;
              pezzi.add(
                KeyedSubtree(
                  key: _chiaveElemento(e),
                  child: _bersaglio(
                    context,
                    elementi,
                    i,
                    _titolo(
                      context,
                      indiceGruppo,
                      gruppo,
                      categorie,
                      _maniglia(context, i, gruppo.nome),
                    ),
                  ),
                ),
              );
            case _ElementoCategoria(:final categoria):
              tessere.add(
                SizedBox(
                  key: _chiaveElemento(e),
                  width: larghezza,
                  child: _bersaglio(
                    context,
                    elementi,
                    i,
                    _tessera(
                      context,
                      indiceGruppo,
                      categoria,
                      _maniglia(context, i, categoria.nome),
                    ),
                  ),
                ),
              );
          }
        }
        chiudiGruppo();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: pezzi,
        );
      },
    );
  }
}
