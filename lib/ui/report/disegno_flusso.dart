// SPDX-License-Identifier: GPL-3.0-or-later
part of 'grafici_report.dart';

/// Larghezza minima del diagramma; sotto si scorre di lato.
const larghezzaMinimaFlusso = 760.0;

class _Banda {
  _Banda(this.percorso, this.colore, this.descrizione);
  final Path percorso;
  final Color colore;
  final String descrizione;
}

class _Etichetta {
  _Etichetta(this.posizione, this.nome, this.importo, [this.su]);
  final Offset posizione;
  final String nome;
  final int importo;

  /// Totale su cui calcolare la percentuale; null se non va mostrata.
  final int? su;

  String get cifre => euroConQuota(importo, su);
}

class _Nodo {
  _Nodo(this.rett, this.colore);
  final Rect rett;
  final Color colore;
}

/// Forma del flusso calcolata per una larghezza.
class _Disegno {
  _Disegno(this.altezza, this.bande, this.nodi, this.etichette);
  final double altezza;
  final List<_Banda> bande;
  final List<_Nodo> nodi;
  final List<_Etichetta> etichette;

  static const _spessoreNodo = 12.0;
  static const _minimo = 18.0;
  static const _spazio = 12.0;

  /// Diagramma a tre colonne: [sorgenti] → [gruppi] → voci dei gruppi.
  /// [collegamenti] dice quanto va da ogni sorgente a ogni gruppo (indici
  /// nelle due liste). Gruppi e voci mostrano la percentuale su
  /// [totaleQuote]; [resto] è l'indice del gruppo che non ne fa parte.
  factory _Disegno.calcola({
    required List<({String nome, int importo, Color colore})> sorgenti,
    required List<
      ({
        String nome,
        Color colore,
        int totale,
        List<({String nome, int importo})> voci,
      })
    >
    gruppi,
    required List<({int sorgente, int gruppo, int importo})> collegamenti,
    required double larghezza,
    required int totaleQuote,
    int? resto,
    String? radice,
    bool quoteSorgenti = false,
  }) {
    // Con [radice] c'è una colonna in più a sinistra: un solo nodo che si
    // divide nelle sorgenti. [quoteSorgenti] mostra la percentuale delle
    // sorgenti sul totale.
    final xs = radice == null ? 0.0 : larghezza * 0.25 - _spessoreNodo / 2;
    final x1 = larghezza * (radice == null ? 0.33 : 0.5);
    final x2 = larghezza * (radice == null ? 0.66 : 0.75);
    final totaleSorgenti = sorgenti.fold(0, (t, s) => t + s.importo);
    final totaleGruppi = gruppi.fold(0, (t, g) => t + g.totale);
    final scala = math.max(totaleSorgenti, totaleGruppi);
    // Pixel per centesimo: le voci insieme occupano circa 420 pixel.
    final k = scala == 0 ? 0.0 : 420 / scala;

    final bande = <_Banda>[];
    final nodi = <_Nodo>[];
    final etichette = <_Etichetta>[];

    Path banda(double xa, double ya, double xb, double yb, double h) {
      final m = (xa + xb) / 2;
      return Path()
        ..moveTo(xa, ya)
        ..cubicTo(m, ya, m, yb, xb, yb)
        ..lineTo(xb, yb + h)
        ..cubicTo(m, yb + h, m, ya + h, xa, ya + h)
        ..close();
    }

    // Posizioni verticali di gruppi e voci.
    var y = 0.0;
    final posizioni =
        <({double y, double h, List<({double y, double h})> voci})>[];
    for (final g in gruppi) {
      final h = g.totale * k;
      var vy = y;
      final voci = <({double y, double h})>[];
      for (final v in g.voci) {
        final vh = v.importo * k;
        voci.add((y: vy, h: vh));
        vy += math.max(vh, _minimo);
      }
      posizioni.add((y: y, h: h, voci: voci));
      y += math.max(math.max(vy - y, h), _minimo) + _spazio;
    }
    final altezzaGruppi = y - _spazio;

    // Sorgenti impilate, centrate rispetto ai gruppi.
    final altezzeSorgenti = [
      for (final s in sorgenti) math.max(s.importo * k, 1.0),
    ];
    final altezzaSorgenti =
        altezzeSorgenti.fold(0.0, (t, h) => t + math.max(h, _minimo)) +
        _spazio * (sorgenti.length - 1);
    final altezza = math.max(altezzaGruppi, altezzaSorgenti);
    final ySorgenti = <double>[];
    var sy = (altezza - altezzaSorgenti) / 2;
    for (final h in altezzeSorgenti) {
      ySorgenti.add(sy);
      sy += math.max(h, _minimo) + _spazio;
    }
    final scostamentoGruppi = (altezza - altezzaGruppi) / 2;

    // Collegamenti sorgente → gruppo: in uscita nell'ordine dei gruppi, in
    // entrata nell'ordine delle sorgenti, così le bande si incrociano poco.
    final uscita = [...ySorgenti];
    final ordinatiPerSorgente = [...collegamenti]
      ..sort(
        (a, b) => a.sorgente != b.sorgente
            ? a.sorgente.compareTo(b.sorgente)
            : a.gruppo.compareTo(b.gruppo),
      );
    final partenze = <({int sorgente, int gruppo, int importo}), double>{};
    for (final c in ordinatiPerSorgente) {
      partenze[c] = uscita[c.sorgente];
      uscita[c.sorgente] += c.importo * k;
    }
    final arrivo = [for (final p in posizioni) p.y + scostamentoGruppi];
    final ordinatiPerGruppo = [...collegamenti]
      ..sort(
        (a, b) => a.gruppo != b.gruppo
            ? a.gruppo.compareTo(b.gruppo)
            : a.sorgente.compareTo(b.sorgente),
      );
    for (final c in ordinatiPerGruppo) {
      final g = gruppi[c.gruppo];
      bande.add(
        _Banda(
          banda(
            xs + _spessoreNodo,
            partenze[c]!,
            x1,
            arrivo[c.gruppo],
            c.importo * k,
          ),
          g.colore,
          sorgenti.length > 1
              ? '${sorgenti[c.sorgente].nome} → ${g.nome}: ${euro(c.importo)}'
              : '${g.nome}: ${euroConQuota(c.importo, c.gruppo == resto ? null : totaleQuote)}',
        ),
      );
      arrivo[c.gruppo] += c.importo * k;
    }

    for (final (i, g) in gruppi.indexed) {
      final p = posizioni[i];
      final gy = p.y + scostamentoGruppi;
      var cy = gy;
      for (final (j, v) in g.voci.indexed) {
        final pv = p.voci[j];
        final vy = pv.y + scostamentoGruppi;
        bande.add(
          _Banda(
            banda(x1 + _spessoreNodo, cy, x2, vy, pv.h),
            g.colore,
            '${v.nome}: ${euroConQuota(v.importo, totaleQuote)}',
          ),
        );
        cy += pv.h;
        nodi.add(
          _Nodo(
            Rect.fromLTWH(x2, vy, _spessoreNodo, math.max(pv.h, 1)),
            g.colore,
          ),
        );
        etichette.add(
          _Etichetta(
            Offset(x2 + _spessoreNodo + 8, vy + math.max(pv.h / 2, 7)),
            v.nome,
            v.importo,
            totaleQuote,
          ),
        );
      }
      nodi.add(
        _Nodo(Rect.fromLTWH(x1, gy, _spessoreNodo, math.max(p.h, 1)), g.colore),
      );
      etichette.add(
        _Etichetta(
          Offset(x1 + _spessoreNodo + 8, gy + math.max(p.h / 2, 7)),
          g.nome,
          g.totale,
          i == resto ? null : totaleQuote,
        ),
      );
    }
    for (final (i, s) in sorgenti.indexed) {
      nodi.add(
        _Nodo(
          Rect.fromLTWH(xs, ySorgenti[i], _spessoreNodo, altezzeSorgenti[i]),
          s.colore,
        ),
      );
      etichette.add(
        _Etichetta(
          Offset(
            xs + _spessoreNodo + 8,
            ySorgenti[i] + math.max(altezzeSorgenti[i] / 2, 7),
          ),
          s.nome,
          s.importo,
          quoteSorgenti ? totaleSorgenti : null,
        ),
      );
    }
    if (radice != null && sorgenti.isNotEmpty) {
      final hr = math.max(totaleSorgenti * k, 1.0);
      var ry = math.min(ySorgenti.first, (altezza - hr) / 2);
      if (ry < 0) ry = 0;
      var cy = ry;
      for (final (i, s) in sorgenti.indexed) {
        final h = s.importo * k;
        bande.add(
          _Banda(
            banda(_spessoreNodo, cy, xs, ySorgenti[i], h),
            Colori.testoTenue,
            '$radice → ${s.nome}: ${euroConQuota(s.importo, totaleSorgenti)}',
          ),
        );
        cy += h;
      }
      nodi.add(
        _Nodo(Rect.fromLTWH(0, ry, _spessoreNodo, hr), Colori.testoTenue),
      );
      etichette.add(
        _Etichetta(
          Offset(_spessoreNodo + 8, ry + math.max(hr / 2, 7)),
          radice,
          totaleSorgenti,
        ),
      );
    }
    return _Disegno(altezza, bande, nodi, etichette);
  }

  /// Entrate → gruppi → categorie; il resto delle entrate è un gruppo grigio
  /// senza voci.
  factory _Disegno.entrate(
    AppLocalizations l,
    DatiReport dati,
    Distribuzione d,
    MisuraReport misura,
    double larghezza,
  ) {
    final gruppi = [
      for (final g in d.gruppi)
        (
          nome: dati.nomeGruppo(g.gruppoId, l.senzaCategoria),
          colore: coloreGruppo(d, g),
          totale: g.totale,
          voci: [
            for (final v in g.voci)
              (
                nome: dati.nomeCategoria(v.categoriaId, l.senzaCategoria),
                importo: v.importo,
              ),
          ],
        ),
      if (d.resto > 0)
        (
          nome: nomeResto(l, misura, d),
          colore: coloreNeutro,
          totale: d.resto,
          voci: <({String nome, int importo})>[],
        ),
    ];
    return _Disegno.calcola(
      sorgenti: [
        (
          nome: d.resto < 0
              ? misura.etichetta(l)
              : d.giaDisponibili != 0
              ? l.rpDisponibili
              : l.rpEntrate,
          importo: d.resto >= 0 ? d.disponibili : d.totale,
          colore: Colori.testoTenue,
        ),
      ],
      gruppi: gruppi,
      totaleQuote: d.totale,
      resto: d.resto > 0 ? d.gruppi.length : null,
      collegamenti: [
        for (final (i, g) in gruppi.indexed)
          (sorgente: 0, gruppo: i, importo: g.totale),
      ],
      larghezza: larghezza,
    );
  }

  /// Conti → gruppi → categorie, con lo speso.
  factory _Disegno.uscite(
    AppLocalizations l,
    DatiReport dati,
    FlussoUscite f,
    double larghezza,
  ) {
    final d = f.distribuzione;
    final indiceGruppo = {for (final (i, g) in d.gruppi.indexed) g.gruppoId: i};
    return _Disegno.calcola(
      sorgenti: [
        for (final c in f.conti)
          (
            nome: dati.nomiConti[c.contoId] ?? l.conto,
            importo: c.totale,
            colore: Colori.testoTenue,
          ),
      ],
      gruppi: [
        for (final g in d.gruppi)
          (
            nome: dati.nomeGruppo(g.gruppoId, l.senzaCategoria),
            colore: coloreGruppo(d, g),
            totale: g.totale,
            voci: [
              for (final v in g.voci)
                (
                  nome: dati.nomeCategoria(v.categoriaId, l.senzaCategoria),
                  importo: v.importo,
                ),
            ],
          ),
      ],
      totaleQuote: d.totale,
      radice: l.rpTotaleUscite,
      quoteSorgenti: true,
      collegamenti: [
        for (final (i, c) in f.conti.indexed)
          for (final MapEntry(key: gruppo, value: importo)
              in c.perGruppo.entries)
            if (indiceGruppo[gruppo] case final g?)
              (sorgente: i, gruppo: g, importo: importo),
      ],
      larghezza: larghezza,
    );
  }
}
