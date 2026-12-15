part of 'report_mensili.dart';

const _altezzaRiga = 36.0;
const _larghezzaEtichette = 220.0;
const _larghezzaEtichetteTelefono = 140.0;
const _larghezzaColonna = 104.0;

enum _TipoRiga { intestazione, sezione, normale, figlia, totale, netto }

class _Riga {
  const _Riga(this.tipo, this.etichetta, this.valori, {this.id, this.colore});

  final _TipoRiga tipo;
  final String etichetta;

  /// Un valore per mese, poi la media e il totale; vuoto per le sezioni.
  final List<int> valori;

  /// Gruppo da aprire o chiudere toccando la riga.
  final String? id;
  final Color? colore;
}

class ReportEntrateUscite extends StatefulWidget {
  const ReportEntrateUscite({
    super.key,
    required this.dati,
    required this.telefono,
  });

  final DatiAndamento dati;
  final bool telefono;

  @override
  State<ReportEntrateUscite> createState() => _ReportEntrateUsciteState();
}

class _ReportEntrateUsciteState extends State<ReportEntrateUscite> {
  /// Gruppi aperti; la chiave '' è "senza categoria".
  final _aperti = <String>{};

  /// Scorrimento orizzontale dei mesi, con la sua barra.
  final _scorrimento = ScrollController();

  @override
  void dispose() {
    _scorrimento.dispose();
    super.dispose();
  }

  List<int> _valori(RigaMensile r) => [...r.valori, r.media, r.totale];

  @override
  Widget build(BuildContext context) {
    final t = widget.dati.tabella;
    final netto = t.netto;
    final positivi = netto.valori.where((v) => v > 0).length;
    final righe = <_Riga>[
      _Riga(_TipoRiga.sezione, 'Entrate', const []),
      _Riga(_TipoRiga.totale, 'Totale entrate', _valori(t.entrate)),
      _Riga(_TipoRiga.sezione, 'Uscite', const []),
      for (final g in t.gruppi) ...[
        _Riga(
          _TipoRiga.normale,
          widget.dati.nomeGruppo(g.id),
          _valori(g),
          id: g.id ?? '',
          colore: coloreRiga(g),
        ),
        if (_aperti.contains(g.id ?? ''))
          for (final c in g.figlie)
            _Riga(
              _TipoRiga.figlia,
              widget.dati.nomeCategoria(c.id),
              _valori(c),
            ),
      ],
      _Riga(_TipoRiga.totale, 'Totale uscite', _valori(t.uscite)),
      _Riga(_TipoRiga.netto, 'Netto', _valori(netto)),
    ];
    final etichette = widget.telefono
        ? _larghezzaEtichetteTelefono
        : _larghezzaEtichette;
    final intestazioni = [
      for (final m in t.mesi) meseBreve(m),
      'Media',
      'Totale',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titolo('Entrate e uscite', widget.telefono),
        const SizedBox(height: 12),
        // Prima i totali del periodo, poi le medie al mese; con un mese solo
        // le medie sarebbero uguali ai totali e non si ripetono.
        Wrap(
          spacing: 40,
          runSpacing: 12,
          children: [
            NumeroReport(
              importo: euro(t.entrate.totale),
              etichetta: 'entrate nel periodo',
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: euro(t.uscite.totale),
              etichetta: 'uscite nel periodo',
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: conSegno(netto.totale),
              etichetta: 'netto nel periodo',
              colore: _coloreSegno(netto.totale),
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: '$positivi su ${t.mesi.length}',
              etichetta: 'mesi chiusi in attivo',
              telefono: widget.telefono,
            ),
          ],
        ),
        if (t.mesi.length > 1) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 40,
            runSpacing: 12,
            children: [
              NumeroReport(
                importo: euro(t.entrate.media),
                etichetta: 'entrate medie al mese',
                telefono: widget.telefono,
              ),
              NumeroReport(
                importo: euro(t.uscite.media),
                etichetta: 'uscite medie al mese',
                telefono: widget.telefono,
              ),
              NumeroReport(
                importo: conSegno(netto.media),
                etichetta: 'netto medio al mese',
                colore: _coloreSegno(netto.media),
                telefono: widget.telefono,
              ),
            ],
          ),
        ],
        SizedBox(height: widget.telefono ? 16 : 24),
        SezioneReport(
          titolo: 'Mese per mese',
          spiegazione: 'Il netto è entrate meno uscite: positivo, il mese ha messo da parte qualcosa. Tocca un gruppo per vederne le categorie.',
          telefono: widget.telefono,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: etichette,
                child: Column(
                  children: [
                    const SizedBox(height: _altezzaRiga),
                    for (final r in righe) _cellaEtichetta(r),
                  ],
                ),
              ),
              Expanded(
                // Si scorre anche trascinando con il mouse, non solo con la
                // rotella o la barra.
                child: LayoutBuilder(
                  builder: (context, vincoli) => ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                    child: Scrollbar(
                      controller: _scorrimento,
                      thumbVisibility: true,
                      trackVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scorrimento,
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        padding: const EdgeInsets.only(bottom: 16),
                        // Con reverse una tabella più stretta dello spazio
                        // finirebbe contro il bordo destro, lontana dai nomi
                        // (succedeva passando a un periodo più corto): la si
                        // allarga fino a riempire lo spazio, con i mesi a
                        // sinistra e le righe che arrivano fino in fondo.
                        child: SizedBox(
                          width: math.max(
                            _larghezzaColonna * intestazioni.length,
                            vincoli.maxWidth,
                          ),
                          child: Column(
                            key: const Key('tabella-entrate-uscite'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: _altezzaRiga,
                                child: Row(
                                  children: [
                                    for (final (i, h) in intestazioni.indexed)
                                      _cella(
                                        Text(
                                          h,
                                          style: stile(
                                            peso: 600,
                                            colore: i >= t.mesi.length
                                                ? Colori.testo
                                                : Colori.testoTenue,
                                          ),
                                        ),
                                        separata: i == t.mesi.length,
                                      ),
                                  ],
                                ),
                              ),
                              for (final r in righe)
                                // Altezza fissa come le etichette, bordi compresi:
                                // così le righe restano allineate.
                                Container(
                                  height: _altezzaRiga,
                                  decoration: _decorazione(r.tipo),
                                  child: Row(
                                    children: [
                                      for (final (i, v) in r.valori.indexed)
                                        _cella(
                                          Text(
                                            r.tipo == _TipoRiga.netto
                                                ? conSegno(v)
                                                : formattaImporto(v),
                                            style: stile(
                                              cifre: true,
                                              peso: _peso(r.tipo),
                                              dimensione:
                                                  r.tipo == _TipoRiga.figlia
                                                  ? 13
                                                  : null,
                                              colore: r.tipo == _TipoRiga.netto
                                                  ? _coloreSegno(v)
                                                  : r.tipo == _TipoRiga.figlia
                                                  ? Colori.testoTenue
                                                  : null,
                                            ),
                                          ),
                                          separata: i == t.mesi.length,
                                        ),
                                    ],
                                  ),
                                ),
                            ],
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
      ],
    );
  }

  int _peso(_TipoRiga tipo) => switch (tipo) {
    _TipoRiga.totale || _TipoRiga.netto => 700,
    _TipoRiga.sezione || _TipoRiga.intestazione => 600,
    _ => 400,
  };

  BoxDecoration _decorazione(_TipoRiga tipo) => BoxDecoration(
    color: tipo == _TipoRiga.sezione ? Colori.fondoGruppo : null,
    border: Border(
      top: tipo == _TipoRiga.netto
          ? const BorderSide(color: Colori.testo, width: 1.5)
          : BorderSide.none,
      bottom: const BorderSide(color: Colori.bordoLeggero),
    ),
  );

  /// Cella larga una colonna e alta quanto la riga che la contiene.
  Widget _cella(Widget figlio, {bool separata = false}) => Container(
    width: _larghezzaColonna,
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: separata
        ? const BoxDecoration(
            border: Border(left: BorderSide(color: Colori.bordo)),
          )
        : null,
    child: FittedBox(fit: BoxFit.scaleDown, child: figlio),
  );

  Widget _cellaEtichetta(_Riga r) {
    final aperto = r.id != null && _aperti.contains(r.id);
    final testo = Text(
      r.etichetta,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: stile(
        peso: _peso(r.tipo),
        dimensione: r.tipo == _TipoRiga.figlia ? 13 : null,
        colore: r.tipo == _TipoRiga.figlia ? Colori.testoTenue : null,
      ),
    );
    final contenuto = Container(
      height: _altezzaRiga,
      decoration: _decorazione(r.tipo),
      padding: EdgeInsets.only(
        left: r.tipo == _TipoRiga.figlia ? 42 : 4,
        right: 8,
      ),
      child: Row(
        children: [
          if (r.id != null) ...[
            Icon(
              aperto ? Icons.expand_more : Icons.chevron_right,
              size: 18,
              color: Colori.testoTenue,
              semanticLabel: aperto ? 'Aperto' : 'Chiuso',
            ),
            const SizedBox(width: 2),
            _Campione(r.colore!),
            const SizedBox(width: 6),
          ],
          Expanded(child: testo),
        ],
      ),
    );
    if (r.id == null) return contenuto;
    return InkWell(
      onTap: () => setState(() {
        if (!_aperti.remove(r.id)) _aperti.add(r.id!);
      }),
      child: contenuto,
    );
  }
}

// ---------------------------------------------------------------------------
// Patrimonio
