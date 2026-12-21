// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermo protetto su Android (DECISIONI.md, voce 59): mentre è aperto un
/// budget con password, l'anteprima nelle app recenti e gli screenshot non
/// mostrano gli importi.
library;

import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Attiva o toglie la protezione dello schermo (`FLAG_SECURE` su Android).
abstract class SchermoProtetto {
  Future<void> imposta(bool attivo);
}

/// Dove non serve (desktop, test): non fa nulla.
class SchermoProtettoNullo implements SchermoProtetto {
  const SchermoProtettoNullo();

  @override
  Future<void> imposta(bool attivo) async {}
}

/// Parla con `MainActivity` tramite un canale della piattaforma.
class SchermoProtettoAndroid implements SchermoProtetto {
  const SchermoProtettoAndroid();

  static const _canale = MethodChannel('io.github.bashbbq.duckysaving/schermo');

  @override
  Future<void> imposta(bool attivo) async {
    try {
      await _canale.invokeMethod<void>('protetto', attivo);
    } on PlatformException {
      // La protezione è un di più: l'app funziona anche senza.
    } on MissingPluginException {
      // Piattaforma senza il canale.
    }
  }
}

/// Quello giusto per la piattaforma corrente.
SchermoProtetto schermoProtettoPredefinito() => Platform.isAndroid
    ? const SchermoProtettoAndroid()
    : const SchermoProtettoNullo();
