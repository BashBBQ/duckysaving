// SPDX-License-Identifier: GPL-3.0-or-later
import '../l10n/contesto.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/importo.dart';

/// Inserisce [simbolo] al posto della selezione di [controller] (in coda se
/// il cursore non è nel testo) e mette il cursore dopo il simbolo.
void inserisciSimbolo(TextEditingController controller, String simbolo) {
  final testo = controller.text;
  final sel = controller.selection;
  final inizio = sel.isValid ? sel.start : testo.length;
  final fine = sel.isValid ? sel.end : testo.length;
  controller.value = TextEditingValue(
    text: testo.replaceRange(inizio, fine, simbolo),
    selection: TextSelection.collapsed(offset: inizio + simbolo.length),
  );
}

/// Se il testo del campo è un'espressione (per esempio "1 + 1"), lo sostituisce
/// con il risultato in formato importo. Un testo già valido o non valido resta
/// com'è: l'errore lo segnala il validatore del modulo. Con
/// [parteDalValore] anche un `-` iniziale parte da un importo di base.
void calcolaNelCampo(
  TextEditingController controller, {
  bool parteDalValore = false,
}) {
  final testo = controller.text.trim();
  // Un solo numero (anche negativo) non è un'espressione. Un testo che
  // comincia con un operatore parte da un importo di base: lo gestisce chi
  // conferma, non il campo.
  if (!RegExp(r'[+\-−*/×÷x:()]')
      .hasMatch(testo.replaceFirst(RegExp(r'^[-−]'), ''))) {
    return;
  }
  if (RegExp(r'^[+*/×÷x:]').hasMatch(testo)) return;
  if (parteDalValore && testo.startsWith('-')) return;
  try {
    controller.text = formattaImporto(calcolaImporto(testo));
  } on ImportoNonValido {
    // Lasciato com'è.
  } on FormatException {
    // Lasciato com'è.
  }
}

/// Cancella la selezione di [controller] o, senza selezione, il carattere
/// prima del cursore (in coda se il cursore non è nel testo).
void cancellaIndietro(TextEditingController controller) {
  final testo = controller.text;
  final sel = controller.selection;
  var inizio = sel.isValid ? sel.start : testo.length;
  final fine = sel.isValid ? sel.end : testo.length;
  if (inizio == fine) {
    if (inizio == 0) return;
    inizio -= 1;
  }
  controller.value = TextEditingValue(
    text: testo.replaceRange(inizio, fine, ''),
    selection: TextSelection.collapsed(offset: inizio),
  );
}

/// Su Android la tastiera numerica di sistema non ha gli operatori: accanto al
/// campo c'è un tasto che apre, sotto la cifra, un tastierino dell'app con
/// cifre, virgola, + − × ÷ ( ), cancella e «=». Con il tastierino aperto la
/// tastiera di sistema resta chiusa; i tasti non rubano il focus. Su desktop e
/// iOS mostra solo il campo. [sempre] forza il tastierino su ogni piattaforma
/// (per i test).
///
/// [builder] costruisce il campo con il tipo di tastiera da usare:
/// `TextInputType.none` quando il tastierino è aperto.
class CampoConOperatori extends StatefulWidget {
  const CampoConOperatori({
    super.key,
    required this.controller,
    required this.builder,
    this.sempre = false,
    this.parteDalValore = false,
  });

  final TextEditingController controller;
  final Widget Function(TextInputType tastiera) builder;
  final bool sempre;

  /// Vero se chi conferma fa partire il calcolo dal valore attuale.
  final bool parteDalValore;

  @override
  State<CampoConOperatori> createState() => _CampoConOperatoriState();
}

class _CampoConOperatoriState extends State<CampoConOperatori> {
  bool _aperto = false;

  static const _decimale = TextInputType.numberWithOptions(decimal: true);

  bool get _attiva =>
      widget.sempre || defaultTargetPlatform == TargetPlatform.android;

  /// Al focus seleziona tutto il testo, così scrivere un numero sostituisce la
  /// cifra; alla perdita del focus calcola un'eventuale espressione e chiude
  /// il tastierino.
  void _cambioFocus(bool f) {
    if (!f) {
      _calcola();
      if (_aperto) setState(() => _aperto = false);
      return;
    }
    final c = widget.controller;
    c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
  }

  void _calcola() =>
      calcolaNelCampo(widget.controller, parteDalValore: widget.parteDalValore);

  Widget _tasto(String etichetta, VoidCallback azione, {Key? chiave}) {
    return Expanded(
      child: TextButton(
        key: chiave,
        onPressed: azione,
        child: Text(etichetta, style: const TextStyle(fontSize: 22)),
      ),
    );
  }

  Widget _riga(List<Widget> tasti) => Row(children: tasti);

  Widget _tastierino() {
    final c = widget.controller;
    // Il tasto «−» scrive il trattino, come la tastiera: il segno «−» è
    // riservato agli importi scritti dall'app.
    Widget simbolo(String s) => _tasto(
      s,
      () => inserisciSimbolo(c, s == segnoMeno ? '-' : s),
      chiave: Key('tasto-$s'),
    );
    return ExcludeFocus(
      child: Column(
        key: const Key('tastierino'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _riga([simbolo('7'), simbolo('8'), simbolo('9'), simbolo('÷')]),
          _riga([simbolo('4'), simbolo('5'), simbolo('6'), simbolo('×')]),
          _riga([simbolo('1'), simbolo('2'), simbolo('3'), simbolo('−')]),
          _riga([
            simbolo(','),
            simbolo('0'),
            _tasto(
              '⌫',
              () => cancellaIndietro(c),
              chiave: const Key('tasto-⌫'),
            ),
            simbolo('+'),
          ]),
          _riga([
            simbolo('('),
            simbolo(')'),
            _tasto('=', _calcola, chiave: const Key('tasto-=')),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final campo = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _cambioFocus,
      child: widget.builder(_aperto ? TextInputType.none : _decimale),
    );
    if (!_attiva) return campo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: campo),
            ExcludeFocus(
              child: IconButton(
                key: const Key('tasto-tastierino'),
                tooltip: _aperto
                    ? context.l.chiudiTastierino
                    : context.l.tastierino,
                isSelected: _aperto,
                icon: const Icon(Icons.calculate_outlined),
                selectedIcon: const Icon(Icons.calculate),
                onPressed: () => setState(() => _aperto = !_aperto),
              ),
            ),
          ],
        ),
        if (_aperto) _tastierino(),
      ],
    );
  }
}
