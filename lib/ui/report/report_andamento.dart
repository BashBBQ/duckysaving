part of 'report_mensili.dart';

class ReportAndamento extends StatefulWidget {
  const ReportAndamento({
    super.key,
    required this.dati,
    required this.telefono,
  });

  final DatiAndamento dati;
  final bool telefono;

  @override
  State<ReportAndamento> createState() => _ReportAndamentoState();
}

class _ReportAndamentoState extends State<ReportAndamento> {
  int? _scelto;

  @override
  Widget build(BuildContext context) {
    final t = widget.dati.tabella;
    final n = t.mesi.length;
    final scelto = (_scelto ?? n - 1).clamp(0, n - 1);
    final uscite = t.uscite;
    final media = uscite.media;
    var piuCaro = 0;
    for (var i = 1; i < n; i++) {
      if (uscite.valori[i] > uscite.valori[piuCaro]) piuCaro = i;
    }
    final periodo = titoloPeriodo(t.mesi.first, t.mesi.last).toLowerCase();
    final meseScelto = t.mesi[scelto];
    final valoreScelto = uscite.valori[scelto];
    final rispettoMedia = valoreScelto - media;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titolo('Come cambia la spesa', widget.telefono),
        const SizedBox(height: 12),
        Wrap(
          spacing: 40,
          runSpacing: 12,
          children: [
            NumeroReport(
              importo: euro(media),
              etichetta: 'spesa media al mese',
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: euro(uscite.totale),
              etichetta: 'spesa di $periodo',
              telefono: widget.telefono,
            ),
            if (uscite.totale > 0)
              NumeroReport(
                importo: euro(uscite.valori[piuCaro]),
                etichetta: 'il mese più caro, ${t.mesi[piuCaro].nome}',
                telefono: widget.telefono,
              ),
          ],
        ),
        SizedBox(height: widget.telefono ? 16 : 24),
        SezioneReport(
          titolo: 'La spesa mese per mese',
          spiegazione: 'Ogni colonna è la spesa di un mese, divisa per gruppi con gli stessi colori delle altre schede; la linea tratteggiata è la media. Tocca una colonna per vederne il dettaglio.',
          telefono: widget.telefono,
          child: uscite.totale == 0
              ? _vuoto()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GraficoMesi(
                      mesi: t.mesi,
                      scelto: scelto,
                      onScelto: (i) => setState(() => _scelto = i),
                      descrizione: 'Spesa mese per mese',
                      pittore: (area) => _PittoreAndamento(
                        tabella: t,
                        scelto: scelto,
                        area: area,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${titoloMese(meseScelto)}: ${euro(valoreScelto)}',
                          style: stile(peso: 600, cifre: true),
                        ),
                        Text(
                          rispettoMedia == 0
                              ? 'come la media'
                              : '${conSegno(rispettoMedia)} rispetto alla media',
                          style: stile(
                            colore: rispettoMedia > 0
                                ? arancioneTesto
                                : Colori.testoTenue,
                            cifre: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final g in t.gruppi.reversed)
                      if (g.valori[scelto] != 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              _Campione(coloreRiga(g)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(widget.dati.nomeGruppo(g.id)),
                              ),
                              Text(
                                euro(g.valori[scelto]),
                                style: stile(cifre: true),
                              ),
                              SizedBox(
                                width: 110,
                                child: Text(
                                  'media ${euro(g.media)}',
                                  textAlign: TextAlign.right,
                                  style: stile(
                                    dimensione: 12,
                                    colore: Colori.testoTenue,
                                    cifre: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
        ),
        SizedBox(height: widget.telefono ? 16 : 24),
        SezioneReport(
          titolo: 'Mese per mese',
          spiegazione: 'La freccia confronta ogni mese con il precedente: verso l\'alto si è speso di più.',
          telefono: widget.telefono,
          child: Column(
            children: [
              for (var i = n - 1; i >= 0; i--)
                _RigaMese(
                  mese: t.mesi[i],
                  importo: uscite.valori[i],
                  variazione: i == 0
                      ? null
                      : uscite.valori[i] - uscite.valori[i - 1],
                  piuEPeggio: true,
                ),
              _RigaTotale(etichetta: 'Totale', importo: uscite.totale),
            ],
          ),
        ),
      ],
    );
  }
}

class _PittoreAndamento extends CustomPainter {
  _PittoreAndamento({
    required this.tabella,
    required this.scelto,
    required this.area,
  });

  final TabellaMensile tabella;
  final int scelto;
  final Rect Function(Size) area;

  @override
  void paint(Canvas canvas, Size size) {
    final a = area(size);
    final scala = _Scala(0, tabella.meseMassimo);
    _disegnaAssi(canvas, a, scala, tabella.mesi, scelto);
    final colonna = a.width / tabella.mesi.length;
    final larghezza = math.min(colonna * 0.62, 56.0);
    for (var i = 0; i < tabella.mesi.length; i++) {
      final x = a.left + colonna * (i + 0.5) - larghezza / 2;
      var base = 0;
      final opacita = i == scelto ? 1.0 : 0.72;
      for (final g in tabella.gruppi) {
        final v = g.valori[i];
        if (v <= 0) continue;
        final rett = Rect.fromLTRB(
          x,
          scala.y(base + v, a),
          x + larghezza,
          scala.y(base, a),
        );
        canvas.drawRect(
          rett,
          Paint()..color = coloreRiga(g).withValues(alpha: opacita),
        );
        // Una sottile linea bianca separa i gruppi.
        canvas.drawLine(
          rett.topLeft,
          rett.topRight,
          Paint()
            ..color = Colori.bianco
            ..strokeWidth = 1,
        );
        base += v;
      }
      if (i == scelto && base > 0) {
        canvas.drawRect(
          Rect.fromLTRB(x, scala.y(base, a), x + larghezza, scala.y(0, a)),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colori.testo
            ..strokeWidth = 1.5,
        );
      }
    }
    // Media tratteggiata.
    final media = tabella.uscite.media;
    if (media > 0) {
      final y = scala.y(media, a);
      final tratto = Paint()
        ..color = Colori.testo
        ..strokeWidth = 1.5;
      for (var x = a.left; x < a.right; x += 9) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 5, a.right), y),
          tratto,
        );
      }
      final testo = TextPainter(
        text: TextSpan(
          text: 'media ${euro(media)}',
          style: stile(dimensione: 11, peso: 600, colore: Colori.testo),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final sfondo = Rect.fromLTWH(
        a.right - testo.width - 8,
        y - testo.height - 4,
        testo.width + 6,
        testo.height + 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sfondo, const Radius.circular(3)),
        Paint()..color = Colori.bianco.withValues(alpha: 0.85),
      );
      testo.paint(canvas, sfondo.topLeft + const Offset(3, 1));
    }
  }

  @override
  bool shouldRepaint(_PittoreAndamento vecchio) =>
      vecchio.tabella != tabella || vecchio.scelto != scelto;
}

/// Riga dell'elenco dei mesi con l'importo e il confronto con il mese prima.
class _RigaMese extends StatelessWidget {
  const _RigaMese({
    required this.mese,
    required this.importo,
    required this.variazione,
    required this.piuEPeggio,
  });

  final Mese mese;
  final int importo;
  final int? variazione;

  /// Vero per la spesa (salire è male), falso per il patrimonio.
  final bool piuEPeggio;

  @override
  Widget build(BuildContext context) {
    final v = variazione;
    final peggio = v != null && (piuEPeggio ? v > 0 : v < 0);
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colori.bordoLeggero)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: v == null || v == 0
                ? null
                : Icon(
                    v > 0 ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    size: 20,
                    color: peggio ? arancioneTesto : Colori.accentoScuro,
                    semanticLabel: v > 0 ? 'in aumento' : 'in calo',
                  ),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(titoloMese(mese))),
          if (v != null)
            Text(
              conSegno(v),
              style: stile(
                dimensione: 12,
                colore: Colori.testoTenue,
                cifre: true,
              ),
            ),
          SizedBox(
            width: 120,
            child: Text(
              euro(importo),
              textAlign: TextAlign.right,
              style: stile(cifre: true, peso: 500),
            ),
          ),
        ],
      ),
    );
  }
}

class _RigaTotale extends StatelessWidget {
  const _RigaTotale({required this.etichetta, required this.importo});

  final String etichetta;
  final int importo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        const SizedBox(width: 24),
        Expanded(child: Text(etichetta, style: stile(peso: 600))),
        Text(euro(importo), style: stile(peso: 700, cifre: true)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Entrate e uscite
