// SPDX-License-Identifier: GPL-3.0-or-later
/// L'avviso di un budget condiviso eliminato da un altro dispositivo.
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/sincronizzazione.dart';
import '../../l10n/contesto.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Dice che il budget aperto non è più nella cartella condivisa e permette
/// di condividerlo di nuovo o di toglierne la copia da questo dispositivo.
class AvvisoBudgetEliminato extends StatelessWidget {
  const AvvisoBudgetEliminato({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.l.sncEliminatoDaAltro,
          textAlign: TextAlign.center,
          style: stile(dimensione: 13, colore: Colori.errore),
        ),
        TextButton(
          onPressed: () => _condividi(context),
          child: Text(context.l.sncCondividiDiNuovo),
        ),
        if (stato.budgetMultipli)
          TextButton(
            onPressed: () => _chiedi(context),
            child: Text(context.l.sncEliminaDaQuesto),
          ),
      ],
    );
  }

  Future<void> _condividi(BuildContext context) async {
    final stato = StatoApp.leggi(context);
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l.sncCondividereTitolo),
        content: Text(c.l.sncCondividereTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l.sncCondividi),
          ),
        ],
      ),
    );
    if (!(conferma ?? false)) return;
    await stato.fermaSinc();
    await RegistroSinc(stato.db).ricomincia();
    await stato.avviaSinc();
  }

  Future<void> _chiedi(BuildContext context) async {
    final stato = StatoApp.leggi(context);
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l.sncEliminareBudgetTitolo(stato.budget!.nome)),
        content: Text(c.l.sncEliminareBudgetTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l.annulla),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colori.errore),
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l.elimina),
          ),
        ],
      ),
    );
    if (conferma ?? false) await stato.eliminaBudgetAperto();
  }
}
