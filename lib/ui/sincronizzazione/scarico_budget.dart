/// Finestra di attesa mentre si scarica un budget condiviso.
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

const _messaggioRete =
    'Non riesco a collegarmi: controlla la connessione a internet e riprova.';

/// Vero se [errore] indica che la rete manca o non risponde.
bool erroreDiRete(Object errore) =>
    errore is SocketException ||
    errore is TimeoutException ||
    errore is HttpException ||
    errore.runtimeType.toString() == 'ClientException';

/// Frase chiara per un errore di lettura della cartella condivisa: dice
/// quando manca la rete, altrimenti riporta l'errore.
String messaggioErroreScarico(Object errore) {
  if (erroreDiRete(errore)) return _messaggioRete;
  return 'Non riesco a scaricare il budget: $errore';
}

/// Esegue [scarica] mostrando una finestra con l'indicatore di caricamento e
/// "Scarico il budget «[nome]»…". Se fallisce, la finestra spiega perché e
/// offre "Riprova" e "Chiudi". Restituisce `true` se il budget è stato
/// scaricato, `false` se l'utente chiude dopo un errore.
Future<bool> scaricaBudgetCondiviso(
  BuildContext context, {
  required String nome,
  required Future<void> Function() scarica,
}) async {
  final esito = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoScarico(nome: nome, scarica: scarica),
  );
  return esito ?? false;
}

class _DialogoScarico extends StatefulWidget {
  const _DialogoScarico({required this.nome, required this.scarica});

  final String nome;
  final Future<void> Function() scarica;

  @override
  State<_DialogoScarico> createState() => _DialogoScaricoState();
}

class _DialogoScaricoState extends State<_DialogoScarico> {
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
      await widget.scarica();
      if (!mounted || mio != _tentativo) return;
      Navigator.of(context).pop(true);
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
    final errore = _errore;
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
            const Icon(
              Icons.error_outline,
              color: Color(0xFFB3261E),
              semanticLabel: 'Errore',
            ),
          const SizedBox(width: 20),
          Flexible(
            child: Text(
              errore == null
                  ? 'Scarico il budget «${widget.nome}»…'
                  : messaggioErroreScarico(errore),
            ),
          ),
        ],
      ),
      actions: [
        if (!_inCorso) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Chiudi'),
          ),
          FilledButton(onPressed: _avvia, child: const Text('Riprova')),
        ],
      ],
    );
  }
}
