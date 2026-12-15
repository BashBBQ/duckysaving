/// Finestra di attesa mentre si cercano i budget in una cartella condivisa.
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/sincronizzazione.dart';
import 'scarico_budget.dart';

/// Cerca i budget condivisi con [cerca] mostrando una finestra con
/// l'indicatore di caricamento e [cartella] (il nome della cartella). Se la
/// ricerca fallisce o non trova niente, la finestra lo dice e offre
/// "Riprova" e "Chiudi". Restituisce i budget trovati, o `null` se
/// l'utente chiude senza risultati.
Future<List<BudgetCondiviso>?> cercaBudgetCondivisi(
  BuildContext context, {
  required String cartella,
  required Future<List<BudgetCondiviso>> Function() cerca,
}) => showDialog<List<BudgetCondiviso>>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _DialogoRicerca(cartella: cartella, cerca: cerca),
);

class _DialogoRicerca extends StatefulWidget {
  const _DialogoRicerca({required this.cartella, required this.cerca});

  final String cartella;
  final Future<List<BudgetCondiviso>> Function() cerca;

  @override
  State<_DialogoRicerca> createState() => _DialogoRicercaState();
}

class _DialogoRicercaState extends State<_DialogoRicerca> {
  bool _inCorso = true;
  Object? _errore;
  int _tentativo = 0;

  @override
  void initState() {
    super.initState();
    _avvia();
  }

  Future<void> _avvia() async {
    final mio = ++_tentativo;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      final trovati = await widget.cerca();
      if (!mounted || mio != _tentativo) return;
      if (trovati.isNotEmpty) {
        Navigator.of(context).pop(trovati);
        return;
      }
      setState(() => _inCorso = false);
    } catch (e) {
      if (!mounted || mio != _tentativo) return;
      setState(() {
        _inCorso = false;
        _errore = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String testo;
    if (_inCorso) {
      testo = 'Cerco i budget nella cartella «${widget.cartella}»…';
    } else if (_errore != null && erroreDiRete(_errore!)) {
      testo = messaggioErroreScarico(_errore!);
    } else if (_errore != null) {
      testo =
          'Non riesco a leggere la cartella «${widget.cartella}»: '
          '$_errore';
    } else {
      testo =
          'In «${widget.cartella}» non ci sono budget condivisi. '
          'Controlla il nome della cartella.';
    }
    return AlertDialog(
      content: Row(
        children: [
          if (_inCorso)
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                semanticsLabel: 'Caricamento in corso',
              ),
            )
          else
            Icon(
              _errore != null ? Icons.error_outline : Icons.search_off,
              color: _errore != null ? const Color(0xFFB3261E) : null,
              semanticLabel: _errore != null ? 'Errore' : 'Nessun risultato',
            ),
          const SizedBox(width: 20),
          Flexible(child: Text(testo)),
        ],
      ),
      actions: [
        if (!_inCorso) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Chiudi'),
          ),
          FilledButton(onPressed: _avvia, child: const Text('Riprova')),
        ],
      ],
    );
  }
}
