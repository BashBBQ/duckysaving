// SPDX-License-Identifier: GPL-3.0-or-later
/// Scorrimento automatico della lista durante il trascinamento di una
/// categoria, quando la lista riordinabile è dentro un'altra lista che scorre.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Avvolge una lista che scorre (con il suo [controller]): mentre un elemento
/// viene trascinato e il puntatore è vicino al bordo superiore o inferiore,
/// la lista scorre da sola. Chi avvia il trascinamento segnala inizio e fine
/// con [trascinando] (vedi [di]).
class AutoscorrimentoTrascinamento extends StatefulWidget {
  const AutoscorrimentoTrascinamento({
    super.key,
    required this.controller,
    required this.child,
    this.margineSuperiore = 0,
    this.fascia = 64,
    this.velocitaMassima = 18,
  });

  final ScrollController controller;
  final Widget child;

  /// Altezza di eventuali parti fisse in alto (intestazione bloccata), che
  /// coprono il bordo superiore utile.
  final double margineSuperiore;

  /// Altezza della fascia, ai bordi, in cui parte lo scorrimento.
  final double fascia;

  /// Pixel per passo (circa 60 al secondo) alla massima spinta.
  final double velocitaMassima;

  /// Il segnale di trascinamento in corso, o null fuori da questo widget.
  static ValueNotifier<bool>? di(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Segnale>()?.trascinando;

  @override
  State<AutoscorrimentoTrascinamento> createState() =>
      _AutoscorrimentoTrascinamentoState();
}

class _Segnale extends InheritedWidget {
  const _Segnale({required this.trascinando, required super.child});

  final ValueNotifier<bool> trascinando;

  @override
  bool updateShouldNotify(_Segnale vecchio) => false;
}

class _AutoscorrimentoTrascinamentoState
    extends State<AutoscorrimentoTrascinamento> {
  final _trascinando = ValueNotifier<bool>(false);
  Timer? _timer;
  double? _y;

  @override
  void initState() {
    super.initState();
    _trascinando.addListener(_alCambio);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _trascinando.dispose();
    super.dispose();
  }

  void _alCambio() {
    _timer?.cancel();
    _timer = null;
    if (_trascinando.value) {
      _timer = Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => _passo(),
      );
    }
  }

  void _passo() {
    final y = _y;
    final box = context.findRenderObject();
    if (y == null || box is! RenderBox || !box.hasSize) return;
    final c = widget.controller;
    if (!c.hasClients) return;
    final alto = box.localToGlobal(Offset.zero).dy;
    final basso = alto + box.size.height;
    final cima = alto + widget.margineSuperiore;
    var delta = 0.0;
    if (y < cima + widget.fascia) {
      delta =
          -widget.velocitaMassima *
          ((cima + widget.fascia - y) / widget.fascia).clamp(0.0, 1.0);
    } else if (y > basso - widget.fascia) {
      delta =
          widget.velocitaMassima *
          ((y - (basso - widget.fascia)) / widget.fascia).clamp(0.0, 1.0);
    }
    if (delta == 0) return;
    final p = c.position;
    final nuovo = (p.pixels + delta).clamp(
      p.minScrollExtent,
      p.maxScrollExtent,
    );
    if (nuovo != p.pixels) p.jumpTo(nuovo);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _y = e.position.dy,
      onPointerMove: (e) => _y = e.position.dy,
      child: _Segnale(trascinando: _trascinando, child: widget.child),
    );
  }
}
