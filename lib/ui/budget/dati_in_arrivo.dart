/// Cosa mostra il Budget mentre si allinea con gli altri dispositivi.
library;

import 'package:material_ui/material_ui.dart';

import '../sincronizzazione/avviso_eliminato.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Al posto del budget all'apertura: righe grigie, senza importi.
class BudgetInArrivo extends StatelessWidget {
  const BudgetInArrivo({super.key});

  @override
  Widget build(BuildContext context) {
    Widget blocco(double altezza, [double? larghezza]) => Container(
      height: altezza,
      width: larghezza,
      decoration: BoxDecoration(
        color: Colori.testoTenue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return SafeArea(
      key: const Key('budget-in-arrivo'),
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Aggiornamento dei dati in corso…',
              style: stile(colore: Colori.testoTenue),
            ),
            const SizedBox(height: 24),
            Align(alignment: Alignment.centerLeft, child: blocco(56, 240)),
            const SizedBox(height: 24),
            for (var i = 0; i < 8; i++) ...[
              blocco(36),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// [child] con lo stato dell'allineamento: una barra sottile mentre è in
/// corso e un avviso se l'apertura è in ritardo o non è riuscita.
class ConStatoAggiornamento extends StatelessWidget {
  const ConStatoAggiornamento({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final sinc = stato.sinc;
    return ListenableBuilder(
      listenable: Listenable.merge([sinc?.stato]),
      builder: (context, _) {
        final String? testo;
        final eliminato = sinc?.stato.eliminato ?? false;
        if (eliminato) {
          testo = null;
        } else if (stato.aperturaInRitardo) {
          testo =
              'Sto ancora scaricando le modifiche degli altri dispositivi: '
              'gli importi possono cambiare.';
        } else if (!stato.aggiornamentoInCorso &&
            sinc != null &&
            sinc.stato.errore != null &&
            sinc.stato.ultima == null) {
          testo =
              'Non è stato possibile controllare gli altri dispositivi: '
              'questi sono i dati salvati qui.';
        } else {
          testo = null;
        }
        // La struttura non cambia con l'avviso, così il budget sotto non
        // riparte da capo.
        return Stack(
          children: [
            Column(
              children: [
                if (eliminato)
                  const SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: AvvisoBudgetEliminato(),
                    ),
                  )
                else if (testo == null)
                  const SizedBox.shrink()
                else
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        testo,
                        textAlign: TextAlign.center,
                        style: stile(dimensione: 13, colore: Colori.testoTenue),
                      ),
                    ),
                  ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: eliminato || testo != null,
                    child: child,
                  ),
                ),
              ],
            ),
            // Sopra il contenuto, per non spostarlo.
            if (stato.aggiornamentoInCorso)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: LinearProgressIndicator(
                    semanticsLabel: 'Aggiornamento dei dati in corso',
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
