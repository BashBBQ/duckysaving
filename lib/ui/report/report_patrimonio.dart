part of 'report_mensili.dart';

class ReportPatrimonio extends StatefulWidget {
  const ReportPatrimonio({
    super.key,
    required this.dati,
    required this.telefono,
  });

  final DatiAndamento dati;
  final bool telefono;

  @override
  State<ReportPatrimonio> createState() => _ReportPatrimonioState();
}

class _ReportPatrimonioState extends State<ReportPatrimonio> {
  int? _scelto;

  @override
  Widget build(BuildContext context) {
    final p = widget.dati.patrimonio;
    final n = p.length;
    final scelto = (_scelto ?? n - 1).clamp(0, n - 1);
    final s = p[scelto];
    final nelPeriodo = p.fold(0, (t, m) => t + m.variazione);
    // Il patrimonio di partenza è quello alla fine del mese prima, più i
    // saldi iniziali datati nel primo mese: soldi che c'erano già.
    final iniziale = p.first.netto - p.first.variazione;
    // Saldi iniziali dei conti aggiunti nei mesi successivi.
    final aggiunti = p.skip(1).fold(0, (t, m) => t + m.saldiIniziali);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titolo('Quanto hai', widget.telefono),
        const SizedBox(height: 12),
        Wrap(
          spacing: 40,
          runSpacing: 12,
          children: [
            NumeroReport(
              importo: euro(s.netto),
              etichetta: 'patrimonio a fine ${s.mese.nome}',
              colore: s.netto < 0 ? arancioneTesto : null,
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: euro(s.attivita),
              etichetta: 'conti in attivo',
              telefono: widget.telefono,
            ),
            NumeroReport(
              importo: euro(s.debiti),
              etichetta: 'debiti e carte',
              colore: s.debiti < 0 ? arancioneTesto : null,
              telefono: widget.telefono,
            ),
            NumeroReport(
              key: const Key('patrimonio-iniziale'),
              importo: euro(iniziale),
              etichetta: 'a inizio ${p.first.mese.nome}',
              colore: iniziale < 0 ? arancioneTesto : null,
              telefono: widget.telefono,
            ),
            if (aggiunti != 0)
              NumeroReport(
                key: const Key('patrimonio-conti-aggiunti'),
                importo: conSegno(aggiunti),
                etichetta: 'saldi iniziali di conti aggiunti',
                telefono: widget.telefono,
              ),
            NumeroReport(
              importo: conSegno(nelPeriodo),
              etichetta:
                  'nel periodo ${titoloPeriodo(p.first.mese, p.last.mese).toLowerCase()}',
              colore: _coloreSegno(nelPeriodo),
              telefono: widget.telefono,
            ),
          ],
        ),
        SizedBox(height: widget.telefono ? 16 : 24),
        SezioneReport(
          titolo: 'Il patrimonio a fine mese',
          spiegazione: 'La somma dei saldi di tutti i conti, anche quelli fuori budget, alla fine di ogni mese. Sopra lo zero i conti in attivo, sotto i debiti; la linea è il patrimonio netto e parte, sul bordo sinistro, dal patrimonio al primo giorno del periodo. Tocca una colonna per scegliere il mese.',
          telefono: widget.telefono,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GraficoMesi(
                mesi: [for (final m in p) m.mese],
                scelto: scelto,
                onScelto: (i) => setState(() => _scelto = i),
                descrizione: 'Patrimonio a fine mese',
                pittore: (area) => _PittorePatrimonio(
                  patrimonio: p,
                  iniziale: iniziale,
                  scelto: scelto,
                  area: area,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 20,
                runSpacing: 6,
                children: [
                  _Legenda(_azzurroAttivita, 'Conti in attivo'),
                  _Legenda(_arancioneDebiti, 'Debiti'),
                  _Legenda(
                    Colori.accentoScuro,
                    'Patrimonio netto',
                    linea: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: widget.telefono ? 16 : 24),
        SezioneReport(
          titolo: 'Mese per mese',
          spiegazione: 'La freccia dice quanto è cambiato il patrimonio nel mese, senza contare i saldi iniziali dei conti.',
          telefono: widget.telefono,
          child: Column(
            children: [
              for (var i = n - 1; i >= 0; i--)
                _RigaMese(
                  mese: p[i].mese,
                  importo: p[i].netto,
                  variazione: p[i].variazione,
                  piuEPeggio: false,
                ),
              _RigaInizio(mese: p.first.mese, importo: iniziale),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ultima riga di "Mese per mese": il patrimonio al primo giorno del periodo.
class _RigaInizio extends StatelessWidget {
  const _RigaInizio({required this.mese, required this.importo});

  final Mese mese;
  final int importo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        const SizedBox(width: 24),
        Expanded(
          child: Text(
            'Inizio ${mese.nome}',
            style: stile(colore: Colori.testoTenue),
          ),
        ),
        SizedBox(
          width: 120,
          child: Text(
            euro(importo),
            textAlign: TextAlign.right,
            style: stile(cifre: true, colore: Colori.testoTenue),
          ),
        ),
      ],
    ),
  );
}

class _Legenda extends StatelessWidget {
  const _Legenda(this.colore, this.testo, {this.linea = false});

  final Color colore;
  final String testo;
  final bool linea;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (linea)
        Container(width: 14, height: 3, color: colore)
      else
        _Campione(colore),
      const SizedBox(width: 6),
      Text(testo, style: stile(dimensione: 13, colore: Colori.testoTenue)),
    ],
  );
}

class _PittorePatrimonio extends CustomPainter {
  _PittorePatrimonio({
    required this.patrimonio,
    required this.iniziale,
    required this.scelto,
    required this.area,
  });

  final List<PatrimonioMese> patrimonio;

  /// Patrimonio al primo giorno del periodo, da cui parte la linea.
  final int iniziale;
  final int scelto;
  final Rect Function(Size) area;

  @override
  void paint(Canvas canvas, Size size) {
    final a = area(size);
    var minimo = math.min(0, iniziale);
    var massimo = math.max(0, iniziale);
    for (final m in patrimonio) {
      minimo = math.min(minimo, math.min(m.debiti, m.netto));
      massimo = math.max(massimo, math.max(m.attivita, m.netto));
    }
    final scala = _Scala(minimo, massimo);
    final mesi = [for (final m in patrimonio) m.mese];
    _disegnaAssi(canvas, a, scala, mesi, scelto);
    final colonna = a.width / mesi.length;
    final larghezza = math.min(colonna * 0.55, 48.0);
    final zero = scala.y(0, a);
    for (final (i, m) in patrimonio.indexed) {
      final x = a.left + colonna * (i + 0.5) - larghezza / 2;
      final opacita = i == scelto ? 1.0 : 0.75;
      if (m.attivita > 0) {
        canvas.drawRect(
          Rect.fromLTRB(x, scala.y(m.attivita, a), x + larghezza, zero),
          Paint()..color = _azzurroAttivita.withValues(alpha: opacita),
        );
      }
      if (m.debiti < 0) {
        canvas.drawRect(
          Rect.fromLTRB(x, zero, x + larghezza, scala.y(m.debiti, a)),
          Paint()..color = _arancioneDebiti.withValues(alpha: opacita),
        );
      }
      if (i == scelto) {
        canvas.drawRect(
          Rect.fromLTRB(
            x,
            scala.y(math.max(m.attivita, 0), a),
            x + larghezza,
            scala.y(math.min(m.debiti, 0), a),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colori.testo
            ..strokeWidth = 1.5,
        );
      }
    }
    // Linea del patrimonio netto con un punto per mese; parte dal bordo
    // sinistro con il patrimonio al primo giorno del periodo.
    final partenza = Offset(a.left, scala.y(iniziale, a));
    final punti = [
      for (final (i, m) in patrimonio.indexed)
        Offset(a.left + colonna * (i + 0.5), scala.y(m.netto, a)),
    ];
    final linea = Paint()
      ..color = Colori.accentoScuro
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..addPolygon([partenza, ...punti], false), linea);
    canvas.drawCircle(partenza, 3, Paint()..color = Colori.accentoScuro);
    for (final (i, p) in punti.indexed) {
      canvas.drawCircle(
        p,
        i == scelto ? 5 : 3.5,
        Paint()..color = Colori.bianco,
      );
      canvas.drawCircle(
        p,
        i == scelto ? 5 : 3.5,
        Paint()
          ..color = Colori.accentoScuro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_PittorePatrimonio vecchio) =>
      vecchio.patrimonio != patrimonio ||
      vecchio.iniziale != iniziale ||
      vecchio.scelto != scelto;
}
