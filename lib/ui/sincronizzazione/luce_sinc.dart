// SPDX-License-Identifier: GPL-3.0-or-later
/// Luce a semaforo della sincronizzazione, accanto al nome del budget.
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/sincronizzazione.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../stato_app.dart';
import 'schermata_sincronizzazione.dart';

enum LuceSinc {
  aggiornato(Color(0xFF2E9E5B)),
  inAttesa(Color(0xFFE5A100)),
  errore(Color(0xFFD64525));

  const LuceSinc(this.colore);
  final Color colore;

  String descrizione(AppLocalizations l) => switch (this) {
    aggiornato => l.sncLuceAggiornato,
    inAttesa => l.sncLuceInAttesa,
    errore => l.sncLuceErrore,
  };
}

/// Rossa se l'ultimo giro è fallito; gialla finché non è finito il primo
/// giro o ci sono modifiche da inviare; verde altrimenti.
LuceSinc luceDi(StatoSinc stato) {
  if (stato.errore != null) return LuceSinc.errore;
  if (stato.ultima == null || stato.inAttesa) return LuceSinc.inAttesa;
  return LuceSinc.aggiornato;
}

/// Il pallino; non c'è se il budget non è condiviso. Toccandolo si apre la
/// schermata Sincronizzazione.
class LuceSincronizzazione extends StatelessWidget {
  const LuceSincronizzazione({super.key});

  @override
  Widget build(BuildContext context) {
    final sinc = StatoApp.di(context).sinc;
    if (sinc == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: sinc.stato,
      builder: (context, _) {
        final luce = luceDi(sinc.stato);
        return Tooltip(
          message: context.l.sncTooltipLuce(luce.descrizione(context.l)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _apri(context),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(Icons.circle, size: 10, color: luce.colore),
            ),
          ),
        );
      },
    );
  }

  /// Su desktop è una sezione, sul telefono una pagina a sé.
  void _apri(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 800) {
      StatoApp.leggi(context).sezione = Sezione.sincronizzazione;
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const SchermataSincronizzazione(),
        ),
      );
    }
  }
}
