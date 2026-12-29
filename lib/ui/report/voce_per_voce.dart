// SPDX-License-Identifier: GPL-3.0-or-later
part of 'grafici_report.dart';

/// Una scheda per gruppo con le sue categorie; le barrette sono tutte sulla
/// stessa scala, la voce più grande è il riferimento.
class VocePerVoce extends StatelessWidget {
  const VocePerVoce({
    super.key,
    required this.dati,
    required this.distribuzione,
  });

  final DatiReport dati;
  final Distribuzione distribuzione;

  @override
  Widget build(BuildContext context) {
    final d = distribuzione;
    if (d.gruppi.isEmpty) {
      return Text(
        context.l.rpNessunImporto,
        style: stile(colore: Colori.testoTenue),
      );
    }
    final massimo = d.vocePiuGrande;
    return LayoutBuilder(
      builder: (context, vincoli) {
        final colonne = math.max(1, (vincoli.maxWidth + 16) ~/ (270 + 16));
        final larghezza = (vincoli.maxWidth - 16 * (colonne - 1)) / colonne;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final g in d.gruppi)
              SizedBox(
                width: larghezza,
                child: _SchedaGruppo(
                  dati: dati,
                  gruppo: g,
                  colore: coloreGruppo(d, g),
                  totale: d.totale,
                  massimo: massimo,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SchedaGruppo extends StatelessWidget {
  const _SchedaGruppo({
    required this.dati,
    required this.gruppo,
    required this.colore,
    required this.totale,
    required this.massimo,
  });

  final DatiReport dati;
  final GruppoDistribuzione gruppo;
  final Color colore;

  /// Totale di tutti i gruppi: la base delle percentuali.
  final int totale;
  final int massimo;

  @override
  Widget build(BuildContext context) {
    return Riquadro(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Campione(colore: colore),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dati.nomeGruppo(gruppo.gruppoId, context.l.senzaCategoria),
                    style: stile(peso: 600),
                  ),
                ),
                Text(
                  percentuale(Distribuzione.millesimi(gruppo.totale, totale)),
                  style: stile(
                    dimensione: 12,
                    colore: Colori.testoTenue,
                    cifre: true,
                  ),
                ),
                const SizedBox(width: 8),
                Text(euro(gruppo.totale), style: stile(peso: 600, cifre: true)),
              ],
            ),
            for (final v in gruppo.voci) _voce(context, v),
          ],
        ),
      ),
    );
  }

  /// Una categoria con la sua barretta; toccandola si vedono le transazioni
  /// del periodo.
  Widget _voce(BuildContext context, VoceDistribuzione v) {
    final nome = dati.nomeCategoria(v.categoriaId, context.l.senzaCategoria);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Tooltip(
        message: context.l.vediLeSpese,
        waitDuration: const Duration(milliseconds: 500),
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => mostraSpeseReport(
            context,
            categoriaId: v.categoriaId,
            nome: nome,
            inizio: dati.report.inizio,
            fine: dati.report.fine,
            filtro: StatoApp.leggi(context).filtroReport,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(nome)),
                    const SizedBox(width: 10),
                    Text(
                      percentuale(Distribuzione.millesimi(v.importo, totale)),
                      style: stile(
                        dimensione: 12,
                        colore: Colori.testoTenue,
                        cifre: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      euro(v.importo),
                      style: stile(colore: Colori.testoTenue, cifre: true),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: Colori.bordo),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: massimo == 0
                              ? 0
                              : (v.importo / massimo).clamp(0.0, 1.0),
                          child: ColoredBox(color: colore),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
