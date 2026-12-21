// SPDX-License-Identifier: GPL-3.0-or-later
/// Finestra di attesa mentre si scarica un budget condiviso.
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../tema.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';

/// Vero se [errore] indica che la rete manca o non risponde.
bool erroreDiRete(Object errore) =>
    errore is SocketException ||
    errore is TimeoutException ||
    errore is HttpException ||
    errore.runtimeType.toString() == 'ClientException';

/// Frase chiara per un errore di lettura della cartella condivisa: dice
/// quando manca la rete, altrimenti riporta l'errore.
String messaggioErroreScarico(AppLocalizations l, Object errore) {
  if (erroreDiRete(errore)) return l.sncMessaggioRete;
  return l.sncNonRiescoScaricare('$errore');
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
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                semanticsLabel: context.l.caricamentoInCorso,
              ),
            )
          else
            Icon(
              Icons.error_outline,
              color: Colori.errore,
              semanticLabel: context.l.sncErrore,
            ),
          const SizedBox(width: 20),
          Flexible(
            child: Text(
              errore == null
                  ? context.l.sncScaricoBudget(widget.nome)
                  : messaggioErroreScarico(context.l, errore),
            ),
          ),
        ],
      ),
      actions: [
        if (!_inCorso) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l.chiudi),
          ),
          FilledButton(onPressed: _avvia, child: Text(context.l.sncRiprova)),
        ],
      ],
    );
  }
}
