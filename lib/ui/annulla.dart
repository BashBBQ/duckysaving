// SPDX-License-Identifier: GPL-3.0-or-later
/// Pulsante "Annulla" dopo ogni modifica ai dati, e Ctrl+Z su desktop.
library;

import 'dart:async';

import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/database.dart';
import '../l10n/contesto.dart';

class GestoreAnnulla extends StatefulWidget {
  const GestoreAnnulla({super.key, required this.db, required this.child});

  final DatabaseDuckySaving db;
  final Widget child;

  /// Annulla l'ultima modifica: usato dal menu Altro del telefono.
  static Future<void> annullaUltima(BuildContext context) async {
    final stato = context.findAncestorStateOfType<_GestoreAnnullaState>();
    await stato?.annulla();
  }

  @override
  State<GestoreAnnulla> createState() => _GestoreAnnullaState();
}

class _GestoreAnnullaState extends State<GestoreAnnulla> {
  StreamSubscription<Set<TableUpdate>>? _ascolto;
  Timer? _attesa;
  Timer? _chiusura;
  static const _durataAvviso = Duration(seconds: 4);
  int _visto = 0;
  bool _annullando = false;

  @override
  void initState() {
    super.initState();
    _inizia();
    // Ctrl+Z vale in tutta la schermata, senza bisogno di un campo a fuoco.
    HardwareKeyboard.instance.addHandler(_tasto);
  }

  bool _tasto(KeyEvent evento) {
    if (evento is! KeyDownEvent ||
        evento.logicalKey != LogicalKeyboardKey.keyZ ||
        !HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isShiftPressed ||
        !mounted) {
      return false;
    }
    // Con una finestra aperta Ctrl+Z non tocca i dati dietro di essa.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    // In un campo di testo Ctrl+Z annulla la scrittura.
    final fuoco = FocusManager.instance.primaryFocus?.context;
    if (fuoco != null &&
        (fuoco.widget is EditableText ||
            fuoco.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return false;
    }
    annulla();
    return true;
  }

  Future<void> _inizia() async {
    final registro = widget.db.annulla;
    // Quello che c'è già (dati d'esempio, ricorrenti) non si annulla.
    await registro.dimentica();
    _visto = await registro.ultimo();
    if (!mounted) return;
    _ascolto = widget.db.tableUpdates().listen((_) {
      if (_annullando) return;
      _attesa?.cancel();
      // Si aspetta che l'operazione finisca prima di proporre l'annulla.
      _attesa = Timer(const Duration(milliseconds: 600), _controlla);
    });
  }

  Future<void> _controlla() async {
    final registro = widget.db.annulla;
    final ultimo = await registro.ultimo();
    if (!mounted || ultimo <= _visto) return;
    _visto = ultimo;
    await registro.pota();
    if (!mounted) return;
    final m = ScaffoldMessenger.maybeOf(context);
    // In basso a sinistra: i pulsanti di conferma stanno al centro o a destra.
    final larghezza = MediaQuery.sizeOf(context).width;
    m?.hideCurrentSnackBar();
    _chiusura?.cancel();
    final avviso = m?.showSnackBar(
      SnackBar(
        content: Text(context.l.modificaSalvata),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
          left: 16,
          bottom: 16,
          right: (larghezza - 356).clamp(16.0, double.infinity),
        ),
        duration: _durataAvviso,
        // Con un'azione il SnackBar resta fisso se non si dice altrimenti.
        persist: false,
        action: SnackBarAction(
          label: context.l.annullaModifica,
          onPressed: annulla,
        ),
      ),
    );
    // Il timer dello Scaffold parte solo se la sua pagina è in primo piano:
    // con una finestra di dialogo aperta (desktop) l'avviso restava a lungo.
    _chiusura = Timer(_durataAvviso, () => avviso?.close());
  }

  Future<void> annulla() async {
    if (_annullando) return;
    _annullando = true;
    final m = ScaffoldMessenger.maybeOf(context);
    final l = context.l;
    try {
      final fatto = await widget.db.annulla.annulla();
      _visto = await widget.db.annulla.ultimo();
      m
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(fatto ? l.annullato : l.nienteDaAnnullare),
            duration: const Duration(seconds: 2),
          ),
        );
    } finally {
      _annullando = false;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_tasto);
    _attesa?.cancel();
    _chiusura?.cancel();
    _ascolto?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
