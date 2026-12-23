// SPDX-License-Identifier: GPL-3.0-or-later
/// Scelta del mese mostrato: frecce, titolo e calendario dei mesi. È la
/// stessa in Budget e Report.
library;

import '../dati/database.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';

import 'package:material_ui/material_ui.dart';

import '../core/importo.dart';
import '../core/mese.dart';
import '../core/semaforo.dart';
import 'formati.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Segno di un mese nel calendario: il semaforo, un testo breve (es.
/// "92%") e una descrizione per il tooltip e la lettura a voce.
class IndicatoreMese {
  const IndicatoreMese({
    required this.semaforo,
    required this.testo,
    required this.descrizione,
  });

  final Semaforo semaforo;
  final String testo;
  final String descrizione;
}

/// Carica gli indicatori dei mesi di un anno.
typedef IndicatoriMesi = Future<Map<Mese, IndicatoreMese>> Function(int anno);

/// Colori del semaforo: fondo e testo, con contrasto sufficiente.
({Color fondo, Color testo}) coloriSemaforo(Semaforo s) => switch (s) {
  Semaforo.verde => (fondo: Colori.fondoPositivo, testo: Colori.positivo),
  Semaforo.giallo => (fondo: Colori.fondoGiallo, testo: Colori.testoGiallo),
  Semaforo.rosso => (fondo: Colori.fondoNegativo, testo: Colori.avviso),
};

/// Indicatore di un mese dallo speso nelle categorie e dall'assegnato (vedi
/// [semaforoMese]); `null` per un mese senza né l'uno né l'altro.
IndicatoreMese? indicatoreMese(
  AppLocalizations l, {
  required int assegnato,
  required int speso,
}) {
  final semaforo = semaforoMese(assegnato: assegnato, speso: speso);
  if (semaforo == null) return null;
  final quota = percentualeSpeso(assegnato: assegnato, speso: speso);
  return IndicatoreMese(
    semaforo: semaforo,
    testo: quota == null ? l.oltre : '$quota%',
    descrizione: l.spesoDiAssegnati(
      formattaImporto(speso, conValuta: true),
      formattaImporto(assegnato, conValuta: true),
    ),
  );
}

/// Semaforo dei mesi letto dal database.
IndicatoriMesi indicatoriDalDatabase(BuildContext context) {
  final db = StatoApp.leggi(context).db;
  final l = context.l;
  return (anno) async {
    final dati = await db.spesaPerMese(anno);
    return {
      for (final MapEntry(key: m, value: v) in dati.entries)
        m: ?indicatoreMese(l, assegnato: v.assegnato, speso: v.speso),
    };
  };
}

/// Larghezza che basta al titolo di un periodo di [mesi] mesi qualsiasi
/// ("Settembre 2026", o "Settembre 2026 – Novembre 2027" tra due anni): serve
/// a tenere ferme le frecce cambiando mese.
double larghezzaTitoloMese(
  BuildContext context,
  TextStyle stile, {
  int mesi = 1,
}) {
  var massima = 0.0;
  final scala = MediaQuery.textScalerOf(context);
  // 24 inizi: coprono un anno e il passaggio all'anno dopo.
  var inizio = const Mese(2026, 1);
  for (var i = 0; i < 24; i++, inizio = inizio.successivo) {
    var fine = inizio;
    for (var k = 1; k < mesi; k++) {
      fine = fine.successivo;
    }
    final pennello = TextPainter(
      text: TextSpan(text: titoloPeriodo(inizio, fine), style: stile),
      textDirection: TextDirection.ltr,
      textScaler: scala,
    )..layout();
    if (pennello.width > massima) massima = pennello.width;
  }
  return massima.ceilToDouble() + 4;
}

/// Frecce per il mese precedente e successivo, il titolo del periodo e il
/// pulsante del calendario. Cambia il mese di [StatoApp].
class SelettoreMese extends StatelessWidget {
  const SelettoreMese({
    super.key,
    required this.mese,
    this.inizio,
    this.fine,
    this.chiaro = false,
    this.dimensione = 26,
    this.indicatori,
    this.titoloFisso = false,
  });

  /// Il mese di [StatoApp], quello che le frecce e il calendario cambiano.
  final Mese mese;

  /// Primo e ultimo mese del titolo, se il periodo mostrato è più lungo.
  final Mese? inizio;
  final Mese? fine;

  /// Su fondo scuro (intestazione del Budget sul telefono): occupa tutta la
  /// larghezza.
  final bool chiaro;
  final double dimensione;

  /// Il titolo di un solo mese ha sempre la stessa larghezza (quella del mese
  /// più lungo), così le frecce restano ferme. Solo dove c'è spazio.
  final bool titoloFisso;

  /// Semaforo dei mesi nel calendario; di norma quello del database.
  final IndicatoriMesi? indicatori;

  @override
  Widget build(BuildContext context) {
    void vai(Mese m) => StatoApp.leggi(context).mese = m;

    Widget pulsante(IconData icona, String etichetta, VoidCallback azione) {
      return SizedBox(
        width: 44,
        height: 44,
        child: chiaro
            ? IconButton.filled(
                tooltip: etichetta,
                style: IconButton.styleFrom(
                  backgroundColor: Colori.barraSelezione,
                  foregroundColor: Colori.barraTitolo,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Colori.raggio),
                  ),
                ),
                onPressed: azione,
                icon: Icon(icona, size: 20),
              )
            : Tooltip(
                message: etichetta,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: azione,
                  child: Icon(icona, size: 20, semanticLabel: etichetta),
                ),
              ),
      );
    }

    Future<void> apriCalendario() async {
      final scelto = await mostraSceltaMese(
        context,
        iniziale: mese,
        indicatori: indicatori ?? indicatoriDalDatabase(context),
      );
      if (scelto != null && context.mounted) vai(scelto);
    }

    final titolo = Text(
      titoloPeriodo(inizio ?? mese, fine ?? mese),
      style: stile(
        dimensione: dimensione,
        peso: 700,
        titolo: true,
        colore: chiaro ? Colori.barraTitolo : Colori.testo,
      ),
    );
    final periodoLungo = (inizio ?? mese) != (fine ?? mese);
    // Anche il titolo apre il calendario.
    Widget cliccabile(Widget contenuto) => InkWell(
      borderRadius: BorderRadius.circular(Colori.raggio),
      onTap: apriCalendario,
      child: contenuto,
    );
    final testoTitolo = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      // Su desktop il titolo ha sempre la stessa larghezza, così le frecce
      // non si spostano cambiando mese.
      child: chiaro || !titoloFisso
          ? cliccabile(FittedBox(fit: BoxFit.scaleDown, child: titolo))
          : SizedBox(
              width: larghezzaTitoloMese(
                context,
                titolo.style!,
                mesi: periodoLungo
                    ? (inizio ?? mese).mesiFinoA(fine ?? mese) + 1
                    : 1,
              ),
              child: cliccabile(
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: titolo,
                ),
              ),
            ),
    );
    final calendario = pulsante(
      Icons.calendar_month_outlined,
      context.l.scegliMese,
      apriCalendario,
    );
    return Row(
      mainAxisSize: chiaro ? MainAxisSize.max : MainAxisSize.min,
      children: [
        pulsante(
          Icons.chevron_left,
          context.l.mesePrecedente,
          () => vai(mese.precedente),
        ),
        if (chiaro)
          Expanded(child: Center(child: testoTitolo))
        else
          Flexible(child: testoTitolo),
        calendario,
        const SizedBox(width: 6),
        pulsante(
          Icons.chevron_right,
          context.l.meseSuccessivo,
          () => vai(mese.successivo),
        ),
      ],
    );
  }
}

const _abbreviazioni = [
  'gen', 'feb', 'mar', 'apr', 'mag', 'giu', //
  'lug', 'ago', 'set', 'ott', 'nov', 'dic',
];

/// Calendario dei mesi: un anno alla volta, con le frecce per cambiarlo e,
/// se ci sono [indicatori], il semaforo di ogni mese. Restituisce il mese
/// scelto, oppure `null` se si annulla.
Future<Mese?> mostraSceltaMese(
  BuildContext context, {
  required Mese iniziale,
  IndicatoriMesi? indicatori,
  String? didascalia,
}) {
  var anno = iniziale.anno;
  final oggi = Mese.di(DateTime.now());
  final caricati = <int, Future<Map<Mese, IndicatoreMese>>>{};
  return showDialog<Mese>(
    context: context,
    builder: (contesto) => StatefulBuilder(
      builder: (contesto, aggiorna) {
        Widget casella(int numero, Map<Mese, IndicatoreMese> segni) {
          final m = Mese(anno, numero);
          final scelto = m == iniziale;
          final segno = segni[m];
          final colori = segno == null ? null : coloriSemaforo(segno.semaforo);
          final testo = scelto
              ? Colori.suAccento
              : (colori?.testo ?? Colori.testo);
          return Tooltip(
            message: segno == null
                ? titoloMese(m)
                : '${titoloMese(m)}: ${segno.descrizione}',
            child: Material(
              color: scelto
                  ? Colori.accento
                  : (colori?.fondo ?? Colori.superficie),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Colori.raggio),
                side: BorderSide(
                  color: m == oggi && !scelto ? Colori.accento : Colori.bordo,
                  width: m == oggi && !scelto ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(Colori.raggio),
                onTap: () => Navigator.of(contesto).pop(m),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _abbreviazioni[numero - 1],
                      semanticsLabel: segno == null
                          ? titoloMese(m)
                          : '${titoloMese(m)}, ${segno.descrizione}',
                      style: stile(peso: scelto ? 700 : 500, colore: testo),
                    ),
                    if (segno != null)
                      ExcludeSemantics(
                        child: Text(
                          segno.testo,
                          style: stile(
                            dimensione: 11,
                            peso: 600,
                            colore: testo,
                            cifre: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        final futuro = indicatori == null
            ? Future.value(const <Mese, IndicatoreMese>{})
            : caricati.putIfAbsent(anno, () => indicatori(anno));
        return AlertDialog(
          title: Row(
            children: [
              IconButton(
                tooltip: contesto.l.annoPrecedente,
                onPressed: () => aggiorna(() => anno--),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '$anno',
                  textAlign: TextAlign.center,
                  style: stile(dimensione: 20, peso: 700, titolo: true),
                ),
              ),
              IconButton(
                tooltip: contesto.l.annoSuccessivo,
                onPressed: () => aggiorna(() => anno++),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          content: SizedBox(
            width: 340,
            child: FutureBuilder<Map<Mese, IndicatoreMese>>(
              future: futuro,
              builder: (context, istantanea) {
                final segni = istantanea.data ?? const {};
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (didascalia != null) ...[
                      Text(didascalia, style: stile(peso: 600)),
                      const SizedBox(height: 12),
                    ],
                    GridView.count(
                      shrinkWrap: true,
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.8,
                      children: [
                        for (var n = 1; n <= 12; n++) casella(n, segni),
                      ],
                    ),
                    if (indicatori != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        contesto.l.legendaSemaforo,
                        style: stile(dimensione: 12, colore: Colori.testoTenue),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contesto).pop(oggi),
              child: Text(contesto.l.meseCorrente),
            ),
            TextButton(
              onPressed: () => Navigator.of(contesto).pop(),
              child: Text(contesto.l.annulla),
            ),
          ],
        );
      },
    ),
  );
}
