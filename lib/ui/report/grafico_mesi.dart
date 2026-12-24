// SPDX-License-Identifier: GPL-3.0-or-later
part of 'report_mensili.dart';

/// Scala verticale con tacche "tonde" (1, 2, 2,5 o 5 per una potenza di
/// dieci, in euro).
class _Scala {
  factory _Scala(int minimo, int massimo) {
    final ampiezza = (massimo > 0 ? massimo : 0) - (minimo < 0 ? minimo : 0);
    final passo = _passo(ampiezza);
    final basso = minimo < 0 ? -((-minimo + passo - 1) ~/ passo) * passo : 0;
    var alto = massimo > 0 ? ((massimo + passo - 1) ~/ passo) * passo : 0;
    if (alto == basso) alto = basso + passo;
    return _Scala._(basso, alto, passo);
  }

  _Scala._(this.basso, this.alto, this.passo);

  final int basso;
  final int alto;
  final int passo;

  static int _passo(int ampiezza) {
    if (ampiezza <= 0) return 10000;
    for (var base = 100; ; base *= 10) {
      for (final p in [base, base * 2, base * 25 ~/ 10, base * 5]) {
        if (p * 4 >= ampiezza) return p;
      }
    }
  }

  List<int> get tacche => [for (var t = basso; t <= alto; t += passo) t];

  double y(int valore, Rect area) =>
      area.bottom - (valore - basso) / (alto - basso) * area.height;
}

const _margineSinistro = 62.0;
const _margineBasso = 40.0;
const _larghezzaMinimaColonna = 24.0;
const _altezzaGrafico = 280.0;

/// Disegna l'area comune: tacche orizzontali con gli importi e i mesi sotto.
void _disegnaAssi(
  Canvas canvas,
  Rect area,
  _Scala scala,
  List<Mese> mesi,
  int? scelto,
) {
  final griglia = Paint()
    ..color = Colori.bordoLeggero
    ..strokeWidth = 1;
  for (final t in scala.tacche) {
    final y = scala.y(t, area);
    canvas.drawLine(
      Offset(area.left, y),
      Offset(area.right, y),
      t == 0 ? (Paint()..color = Colori.bordoCampo) : griglia,
    );
    final testo = TextPainter(
      text: TextSpan(
        text: '${formattaImportoBreve(t ~/ 100 * 100)} €',
        style: stile(dimensione: 11, colore: Colori.testoTenue, cifre: true),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    testo.paint(
      canvas,
      Offset(area.left - testo.width - 8, y - testo.height / 2),
    );
  }
  final colonna = area.width / mesi.length;
  for (final (i, m) in mesi.indexed) {
    final anno = i == 0 || m.numero == 1;
    final testo = TextPainter(
      text: TextSpan(
        text: anno ? '${meseAbbreviato(m)}\n${m.anno}' : meseAbbreviato(m),
        style: stile(
          dimensione: colonna < 36 ? 10.5 : 12,
          peso: i == scelto ? 700 : 400,
          colore: i == scelto ? Colori.testo : Colori.testoTenue,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    testo.paint(
      canvas,
      Offset(
        area.left + colonna * (i + 0.5) - testo.width / 2,
        area.bottom + 6,
      ),
    );
  }
}

/// Grafico con una colonna per mese: si tocca (o si passa sopra) una colonna
/// per sceglierne il mese. Sul telefono, se non c'è spazio, scorre di lato.
class _GraficoMesi extends StatelessWidget {
  const _GraficoMesi({
    required this.mesi,
    required this.scelto,
    required this.onScelto,
    required this.pittore,
    required this.descrizione,
    this.dallInizio = false,
  });

  final List<Mese> mesi;
  final int scelto;
  final ValueChanged<int> onScelto;
  final CustomPainter Function(Rect Function(Size) area) pittore;
  final String descrizione;

  /// Se non ci sta tutto, si parte dal primo mese e non dall'ultimo.
  final bool dallInizio;

  Rect _area(Size s) => Rect.fromLTRB(
    _margineSinistro,
    12,
    s.width - 8,
    s.height - _margineBasso,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, vincoli) {
        final minima =
            _margineSinistro + 8 + mesi.length * _larghezzaMinimaColonna;
        final larghezza = math.max(vincoli.maxWidth, minima);
        void scegli(Offset p) {
          final area = _area(Size(larghezza, _altezzaGrafico));
          if (p.dx < area.left || p.dx > area.right) return;
          final i = ((p.dx - area.left) / area.width * mesi.length)
              .floor()
              .clamp(0, mesi.length - 1);
          if (i != scelto) onScelto(i);
        }

        final grafico = Semantics(
          label: descrizione,
          child: MouseRegion(
            onHover: (e) => scegli(e.localPosition),
            child: GestureDetector(
              onTapUp: (e) => scegli(e.localPosition),
              child: CustomPaint(
                size: Size(larghezza, _altezzaGrafico),
                painter: pittore(_area),
              ),
            ),
          ),
        );
        if (larghezza <= vincoli.maxWidth) return grafico;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: !dallInizio,
          child: grafico,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Andamento della spesa
