// SPDX-License-Identifier: GPL-3.0-or-later
part of 'grafici_report.dart';

/// Diagramma a flusso: entrate → gruppi → categorie, con lo spessore
/// proporzionale agli euro. Passando sopra una banda se ne vede l'importo.
class FlussoEntrate extends StatelessWidget {
  const FlussoEntrate({
    super.key,
    required this.dati,
    required this.distribuzione,
    required this.misura,
  });

  final DatiReport dati;
  final Distribuzione distribuzione;
  final MisuraReport misura;

  @override
  Widget build(BuildContext context) => _Flusso(
    vuoto: distribuzione.gruppi.isEmpty,
    disegna: (larghezza) =>
        _Disegno.entrate(context.l, dati, distribuzione, misura, larghezza),
  );
}

/// Diagramma a flusso delle uscite: conti → gruppi → categorie.
class FlussoUsciteConti extends StatelessWidget {
  const FlussoUsciteConti({super.key, required this.dati});

  final DatiReport dati;

  @override
  Widget build(BuildContext context) {
    final flusso = dati.flussoUscite;
    return _Flusso(
      vuoto: flusso.conti.isEmpty,
      disegna: (larghezza) =>
          _Disegno.uscite(context.l, dati, flusso, larghezza),
    );
  }
}

/// Larghezza con cui il diagramma si disegna a tutto schermo: abbastanza
/// larga perché le etichette non si taglino; poi lo si ingrandisce con le dita.
const larghezzaFlussoPienoSchermo = 900.0;

/// Pulsante, da mettere vicino a un diagramma a flusso, che lo apre a tutto
/// schermo con zoom e spostamento a due dita.
class PulsanteFlussoPienoSchermo extends StatelessWidget {
  const PulsanteFlussoPienoSchermo({
    super.key,
    required this.titolo,
    required this.diagramma,
  });

  final String titolo;
  final Widget diagramma;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) =>
            PaginaFlussoPienoSchermo(titolo: titolo, diagramma: diagramma),
      ),
    ),
    icon: const Icon(Icons.fullscreen),
    label: Text(context.l.rpSchermoIntero),
  );
}

/// Un diagramma a flusso a tutto schermo. In verticale il diagramma si
/// ruota di un quarto di giro, così sfrutta l'altezza del telefono; il
/// pulsante nella barra lo rimette dritto.
class PaginaFlussoPienoSchermo extends StatefulWidget {
  const PaginaFlussoPienoSchermo({
    super.key,
    required this.titolo,
    required this.diagramma,
  });

  final String titolo;
  final Widget diagramma;

  @override
  State<PaginaFlussoPienoSchermo> createState() =>
      _PaginaFlussoPienoSchermoState();
}

class _PaginaFlussoPienoSchermoState extends State<PaginaFlussoPienoSchermo> {
  int? _giri;

  @override
  Widget build(BuildContext context) {
    final verticale = MediaQuery.orientationOf(context) == Orientation.portrait;
    final giri = _giri ?? (verticale ? 1 : 0);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titolo),
        actions: [
          IconButton(
            tooltip: giri == 0
                ? context.l.rpRuotaVerticale
                : context.l.rpRaddrizza,
            icon: const Icon(Icons.screen_rotation_alt),
            onPressed: () => setState(() => _giri = giri == 0 ? 1 : 0),
          ),
        ],
      ),
      body: SafeArea(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: RotatedBox(
                quarterTurns: giri,
                child: SizedBox(
                  width: larghezzaFlussoPienoSchermo,
                  child: widget.diagramma,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Flusso extends StatefulWidget {
  const _Flusso({required this.vuoto, required this.disegna});

  final bool vuoto;
  final _Disegno Function(double larghezza) disegna;

  @override
  State<_Flusso> createState() => _FlussoEntrateState();
}

class _FlussoEntrateState extends State<_Flusso> {
  int? _evidenziata;
  Offset _puntatore = Offset.zero;

  @override
  Widget build(BuildContext context) {
    if (widget.vuoto) {
      return Text(
        context.l.rpNessunImporto,
        style: stile(colore: Colori.testoTenue),
      );
    }
    return LayoutBuilder(
      builder: (context, vincoli) {
        final larghezza = math.max(vincoli.maxWidth, larghezzaMinimaFlusso);
        final disegno = widget.disegna(larghezza);
        final evidenziata = _evidenziata;
        final grafico = MouseRegion(
          onHover: (e) {
            int? trovata;
            for (var i = disegno.bande.length - 1; i >= 0; i--) {
              if (disegno.bande[i].percorso.contains(e.localPosition)) {
                trovata = i;
                break;
              }
            }
            setState(() {
              _evidenziata = trovata;
              _puntatore = e.localPosition;
            });
          },
          onExit: (_) => setState(() => _evidenziata = null),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: Size(larghezza, disegno.altezza),
                painter: _PittoreFlusso(disegno, evidenziata),
              ),
              if (evidenziata != null && evidenziata < disegno.bande.length)
                Positioned(
                  left: math.min(_puntatore.dx + 12, larghezza - 220),
                  top: math.max(_puntatore.dy - 36, 0),
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colori.testo,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        disegno.bande[evidenziata].descrizione,
                        style: stile(
                          dimensione: 13,
                          colore: Colori.superficie,
                          cifre: true,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        final etichetta = context.l.rpDiagrammaFlusso(
          disegno.etichette.map((e) => '${e.nome} ${e.cifre}').join(', '),
        );
        return Semantics(
          label: etichetta,
          child: larghezza > vincoli.maxWidth
              // Troppo largo per lo schermo: si riduce invece di scorrere.
              ? FittedBox(
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: larghezza,
                    height: disegno.altezza,
                    child: grafico,
                  ),
                )
              : grafico,
        );
      },
    );
  }
}

class _PittoreFlusso extends CustomPainter {
  _PittoreFlusso(this.disegno, this.evidenziata);

  final _Disegno disegno;
  final int? evidenziata;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, b) in disegno.bande.indexed) {
      canvas.drawPath(
        b.percorso,
        Paint()
          ..color = b.colore.withValues(alpha: i == evidenziata ? 0.6 : 0.3),
      );
    }
    for (final n in disegno.nodi) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(n.rett, const Radius.circular(2)),
        Paint()..color = n.colore,
      );
    }
    for (final e in disegno.etichette) {
      final larghezza = size.width * 0.33 - 28;
      TextPainter scrivi(TextSpan testo, double massimo) => TextPainter(
        text: testo,
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: massimo);
      // Prima le cifre: se manca spazio si accorcia il nome, non importo e
      // percentuale.
      final cifre = scrivi(
        TextSpan(
          text: e.cifre,
          style: stile(dimensione: 12, colore: Colori.testoTenue, cifre: true),
        ),
        larghezza,
      );
      final nome = scrivi(
        TextSpan(
          text: '${e.nome}  ',
          style: stile(dimensione: 13, colore: Colori.testo),
        ),
        math.max(larghezza - cifre.width, 0),
      );
      final misura = Size(
        nome.width + cifre.width,
        math.max(nome.height, cifre.height),
      );
      final punto = e.posizione - Offset(0, misura.height / 2);
      // Fondo chiaro dietro il testo, così resta leggibile sopra le bande.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (punto & misura).inflate(2),
          const Radius.circular(3),
        ),
        Paint()..color = Colori.superficie.withValues(alpha: 0.85),
      );
      nome.paint(canvas, punto);
      // Le cifre, più piccole, poggiano sulla stessa linea di base del nome.
      double base(TextPainter t) =>
          t.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      cifre.paint(canvas, punto + Offset(nome.width, base(nome) - base(cifre)));
    }
  }

  @override
  bool shouldRepaint(_PittoreFlusso vecchio) =>
      vecchio.disegno != disegno || vecchio.evidenziata != evidenziata;
}

// ---------------------------------------------------------------------------
// Voce per voce
