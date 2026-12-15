/// L'avviso di un budget condiviso eliminato da un altro dispositivo.
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/sincronizzazione.dart';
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
          'Questo budget è stato eliminato dalla cartella condivisa da un '
          'altro dispositivo.',
          textAlign: TextAlign.center,
          style: stile(dimensione: 13, colore: Colori.errore),
        ),
        TextButton(
          onPressed: () => _condividi(context),
          child: const Text('Condividi di nuovo'),
        ),
        if (stato.budgetMultipli)
          TextButton(
            onPressed: () => _chiedi(context),
            child: const Text('Elimina da questo dispositivo'),
          ),
      ],
    );
  }

  Future<void> _condividi(BuildContext context) async {
    final stato = StatoApp.leggi(context);
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Condividere di nuovo?'),
        content: const Text(
          'I dati di questo dispositivo tornano nella cartella come un budget '
          'condiviso nuovo. Sugli altri dispositivi va aperto da "Apri un '
          'budget condiviso": fallo da un dispositivo solo, per non creare '
          'doppioni.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Condividi'),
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
        title: Text('Eliminare "${stato.budget!.nome}"?'),
        content: const Text(
          'La copia del budget su questo dispositivo viene cancellata, con i '
          'suoi backup. Non si può annullare.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colori.errore),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma ?? false) await stato.eliminaBudgetAperto();
  }
}
