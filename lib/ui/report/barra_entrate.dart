// SPDX-License-Identifier: GPL-3.0-or-later
part of 'grafici_report.dart';

/// Barra unica larga quanto le entrate (o il totale, se è più grande): un
/// blocco per gruppo e, a righe, il resto delle entrate.
class BarraEntrate extends StatelessWidget {
  const BarraEntrate({
    super.key,
    required this.dati,
    required this.distribuzione,
    required this.misura,
  });

  final DatiReport dati;
  final Distribuzione distribuzione;
  final MisuraReport misura;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final d = distribuzione;
    final scala = math.max(d.disponibili, d.totale);
    final conGia = d.giaDisponibili != 0;
    if (scala <= 0) {
      return Text(l.rpNessunImporto, style: stile(colore: Colori.testoTenue));
    }
    // Il segno tratteggiato separa ciò che sta nelle entrate da ciò che
    // avanza (o che le supera).
    final confine = d.resto >= 0 ? d.totale : d.disponibili;
    final etichettaConfine = d.resto >= 0
        ? '${misura.etichetta(l).toLowerCase()} ${euro(d.totale)}'
        : '${conGia ? l.rpDisponibili.toLowerCase() : l.rpEntrate.toLowerCase()} ${euro(d.disponibili)}';

    String quota(int importo) => d.disponibili > 0
        ? ' (${percentuale(Distribuzione.millesimi(importo, d.disponibili))} ${conGia ? l.rpDeiSoldiDisponibili : l.rpDelleEntrate})'
        : '';

    final blocchi = <Widget>[
      for (final g in d.gruppi)
        _Blocco(
          flex: g.totale,
          colore: coloreGruppo(d, g),
          descrizione:
              '${dati.nomeGruppo(g.gruppoId, l.senzaCategoria)}: ${euro(g.totale)}${quota(g.totale)}',
        ),
      if (d.resto > 0)
        _Blocco(
          flex: d.resto,
          righe: true,
          descrizione:
              '${nomeResto(l, misura, d)}: ${euro(d.resto)}${quota(d.resto)}',
        ),
    ];

    // Nella legenda la percentuale è sul totale dei gruppi; il resto non ne
    // fa parte.
    final legenda = <(Color?, String, int, int?)>[
      for (final g in d.gruppi)
        (
          coloreGruppo(d, g),
          dati.nomeGruppo(g.gruppoId, l.senzaCategoria),
          g.totale,
          Distribuzione.millesimi(g.totale, d.totale),
        ),
      if (d.resto != 0) (null, nomeResto(l, misura, d), d.resto, null),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        LayoutBuilder(
          builder: (context, vincoli) {
            final x = vincoli.maxWidth * confine / scala;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  height: switch (Colori.disposizione) {
                    Disposizione.alta => 14,
                    Disposizione.icone => 30,
                    _ => 44,
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      Colori.disposizione == Disposizione.classica
                          ? 0
                          : Colori.raggio,
                    ),
                    child: Row(
                      children: [
                        for (final (i, b) in blocchi.indexed) ...[
                          if (i > 0) const SizedBox(width: 2),
                          b,
                        ],
                      ],
                    ),
                  ),
                ),
                if (confine > 0 && confine < scala)
                  Positioned(
                    left: x - 1,
                    top: -6,
                    bottom: -6,
                    child: const _Tratteggio(),
                  ),
                if (confine > 0 && confine < scala)
                  Positioned(
                    top: -24,
                    right: math.max(vincoli.maxWidth - x + 6, 0),
                    child: Text(
                      etichettaConfine,
                      style: stile(
                        dimensione: 12,
                        colore: Colori.testoTenue,
                        cifre: true,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              '0 €',
              style: stile(dimensione: 12, colore: Colori.testoTenue),
            ),
            const Spacer(),
            Text(
              euro(scala),
              style: stile(
                dimensione: 12,
                colore: Colori.testoTenue,
                cifre: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, vincoli) {
            final colonne = math.max(1, (vincoli.maxWidth + 20) ~/ 280);
            final larghezza = (vincoli.maxWidth - 20 * (colonne - 1)) / colonne;
            return Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                for (final (colore, nome, importo, millesimi) in legenda)
                  SizedBox(
                    width: larghezza,
                    child: Row(
                      children: [
                        _Campione(colore: colore),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (millesimi != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            percentuale(millesimi),
                            style: stile(
                              dimensione: 12,
                              colore: Colori.testoTenue,
                              cifre: true,
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          euro(importo),
                          style: stile(colore: Colori.testoTenue, cifre: true),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Blocco extends StatelessWidget {
  const _Blocco({
    required this.flex,
    required this.descrizione,
    this.colore,
    this.righe = false,
  });

  final int flex;
  final String descrizione;
  final Color? colore;
  final bool righe;

  @override
  Widget build(BuildContext context) {
    // Flex intero: gli importi in centesimi vanno ridotti per stare negli int
    // usati dal layout senza perdere le proporzioni utili.
    return Expanded(
      flex: math.max(1, flex ~/ 100),
      child: Tooltip(
        message: descrizione,
        child: Semantics(
          label: descrizione,
          child: righe
              ? CustomPaint(painter: _Righe(), child: const SizedBox.expand())
              : ColoredBox(color: colore!, child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

/// Righe diagonali grigie con il bordo, per il resto delle entrate.
class _Righe extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rett = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rett);
    final penna = Paint()
      ..color = coloreNeutro
      ..strokeWidth = 4;
    for (var x = -size.height; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        penna,
      );
    }
    canvas.restore();
    canvas.drawRect(
      rett.deflate(0.5),
      Paint()
        ..color = coloreNeutro
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_Righe vecchio) => false;
}

class _Tratteggio extends StatelessWidget {
  const _Tratteggio();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _TratteggioPittore(), size: const Size(2, 0));
}

class _TratteggioPittore extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final penna = Paint()
      ..color = Colori.testoTenue
      ..strokeWidth = 2;
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(1, y),
        Offset(1, math.min(y + 4, size.height)),
        penna,
      );
    }
  }

  @override
  bool shouldRepaint(_TratteggioPittore vecchio) => false;
}

class _Campione extends StatelessWidget {
  const _Campione({this.colore});

  /// `null`: a righe, come il resto delle entrate.
  final Color? colore;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      height: 12,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: colore == null
            ? CustomPaint(painter: _Righe())
            : ColoredBox(color: colore!),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Flusso (diagramma di Sankey)
