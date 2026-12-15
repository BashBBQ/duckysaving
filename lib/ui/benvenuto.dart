/// Primo avvio: un budget vuoto, i dati di esempio oppure l'importazione da
/// YNAB 4.
library;

import 'package:material_ui/material_ui.dart';

import '../dati/dati_esempio.dart';
import '../dati/struttura_iniziale.dart';
import 'i_miei_budget.dart';
import 'importa/schermata_importa.dart';
import 'stato_app.dart';
import 'tema.dart';

class Benvenuto extends StatelessWidget {
  const Benvenuto({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.leggi(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Benvenuto in DuckySaving',
                  style: stile(dimensione: 28, peso: 700, titolo: true),
                ),
                if (stato.budgetMultipli && stato.budget != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Budget "${stato.budget!.nome}"',
                    style: stile(dimensione: 15, peso: 600),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Ogni euro che hai sui conti riceve un compito: lo assegni a '
                  'una categoria finché "Da assegnare" arriva a zero. I dati '
                  'restano su questo dispositivo.',
                  style: stile(dimensione: 15, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: () async {
                    await creaStrutturaIniziale(stato.db);
                  },
                  child: const Text('Inizia da zero'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Crea gruppi e categorie di base; poi aggiungi i tuoi conti.',
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () async {
                    await caricaDatiEsempio(stato.db);
                    stato.mese = meseEsempio;
                  },
                  child: const Text('Prova con i dati di esempio'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Conti e spese inventati di novembre 2026, gli stessi dei mockup.',
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SchermataImporta(),
                    ),
                  ),
                  child: const Text('Importa da YNAB 4'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Conti, categorie, transazioni e importi assegnati dai file '
                  'esportati da YNAB classic.',
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                if (stato.budgetMultipli) ...[
                  const SizedBox(height: 28),
                  TextButton.icon(
                    icon: const Icon(Icons.unfold_more, size: 18),
                    onPressed: () => mostraIMieiBudget(context),
                    label: const Text('I miei budget'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
