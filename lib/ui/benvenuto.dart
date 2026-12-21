// SPDX-License-Identifier: GPL-3.0-or-later
/// Primo avvio: un budget vuoto, i dati di esempio oppure l'importazione da
/// YNAB 4.
library;

import 'package:material_ui/material_ui.dart';

import '../dati/dati_esempio.dart';
import '../dati/struttura_iniziale.dart';
import '../l10n/app_localizations.dart';
import 'i_miei_budget.dart';
import 'importa/schermata_importa.dart';
import 'stato_app.dart';
import 'tema.dart';

class Benvenuto extends StatelessWidget {
  const Benvenuto({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.leggi(context);
    final t = AppLocalizations.of(context);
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
                  t.benvenutoTitolo,
                  style: stile(dimensione: 28, peso: 700, titolo: true),
                ),
                if (stato.budgetMultipli && stato.budget != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    t.benvenutoBudget(stato.budget!.nome),
                    style: stile(dimensione: 15, peso: 600),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  t.benvenutoSpiegazione,
                  style: stile(dimensione: 15, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: () async {
                    await creaStrutturaIniziale(stato.db);
                  },
                  child: Text(t.benvenutoIniziaDaZero),
                ),
                const SizedBox(height: 8),
                Text(
                  t.benvenutoIniziaDaZeroNota,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () async {
                    await caricaDatiEsempio(stato.db);
                    stato.mese = meseEsempio;
                  },
                  child: Text(t.benvenutoProvaEsempio),
                ),
                const SizedBox(height: 8),
                Text(
                  t.benvenutoProvaEsempioNota,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SchermataImporta(),
                    ),
                  ),
                  child: Text(t.benvenutoImportaYnab),
                ),
                const SizedBox(height: 8),
                Text(
                  t.benvenutoImportaYnabNota,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
                if (stato.budgetMultipli) ...[
                  const SizedBox(height: 28),
                  TextButton.icon(
                    icon: const Icon(Icons.unfold_more, size: 18),
                    onPressed: () => mostraIMieiBudget(context),
                    label: Text(t.benvenutoIMieiBudget),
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
