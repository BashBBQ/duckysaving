// SPDX-License-Identifier: GPL-3.0-or-later
/// Sblocco con l'impronta dei budget protetti, su Android (DECISIONI.md,
/// voce 82).
///
/// La chiave dei dati del budget si cifra con una chiave del Keystore che il
/// telefono lascia usare solo dopo un'impronta riconosciuta: senza impronta
/// il file salvato non si decifra, nemmeno dall'app. La password resta
/// l'unica protezione vera del budget e funziona sempre.
library;

import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget.dart';
import '../l10n/contesto.dart';

/// L'impronta salvata non apre più il budget: serve la password.
class ImprontaNonPiuValida implements Exception {
  const ImprontaNonPiuValida();
}

/// La lettura non è riuscita (troppi tentativi, sensore occupato…).
/// [messaggio] viene dal telefono, già nella sua lingua.
class ErroreImpronta implements Exception {
  const ErroreImpronta(this.messaggio);

  final String messaggio;

  @override
  String toString() => messaggio;
}

/// I testi della finestra di sistema che chiede l'impronta.
typedef TestiImpronta = ({String titolo, String budget, String annulla});

/// Tiene le chiavi dei budget (per id) dietro l'impronta.
abstract class SbloccoImpronta {
  /// Vero se il telefono ha un lettore adatto e almeno un'impronta.
  Future<bool> disponibile();

  /// Vero se per il budget [id] l'impronta è attiva e si può usare ora.
  Future<bool> attiva(String id);

  /// Chiede l'impronta e salva [chiave]. Falso se si annulla; può lanciare
  /// [ErroreImpronta].
  Future<bool> salva(String id, Uint8List chiave, TestiImpronta testi);

  /// Chiede l'impronta e restituisce la chiave; `null` se si annulla. Può
  /// lanciare [ImprontaNonPiuValida] o [ErroreImpronta].
  Future<Uint8List?> leggi(String id, TestiImpronta testi);

  /// Dimentica la chiave del budget [id].
  Future<void> togli(String id);
}

/// Dove non c'è (desktop, test): mai disponibile.
class SbloccoImprontaNullo implements SbloccoImpronta {
  const SbloccoImprontaNullo();

  @override
  Future<bool> disponibile() async => false;

  @override
  Future<bool> attiva(String id) async => false;

  @override
  Future<bool> salva(String id, Uint8List chiave, TestiImpronta testi) async =>
      false;

  @override
  Future<Uint8List?> leggi(String id, TestiImpronta testi) async => null;

  @override
  Future<void> togli(String id) async {}
}

/// Parla con `SbloccoImpronta.kt` tramite un canale della piattaforma.
class SbloccoImprontaAndroid implements SbloccoImpronta {
  const SbloccoImprontaAndroid();

  static const _canale = MethodChannel(
    'io.github.bashbbq.duckysaving/impronta',
  );

  @override
  Future<bool> disponibile() => _domanda('disponibile');

  @override
  Future<bool> attiva(String id) => _domanda('attiva', {'id': id});

  Future<bool> _domanda(String metodo, [Object? argomenti]) async {
    try {
      return await _canale.invokeMethod<bool>(metodo, argomenti) ?? false;
    } on PlatformException {
      // Senza impronta resta la password.
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> salva(String id, Uint8List chiave, TestiImpronta testi) async =>
      await _chiedi('salva', id, testi, {'chiave': chiave}) != null;

  @override
  Future<Uint8List?> leggi(String id, TestiImpronta testi) =>
      _chiedi('leggi', id, testi);

  /// `null` se l'utente annulla.
  Future<Uint8List?> _chiedi(
    String metodo,
    String id,
    TestiImpronta testi, [
    Map<String, Object?> altro = const {},
  ]) async {
    try {
      return await _canale.invokeMethod<Uint8List>(metodo, {
        'id': id,
        'titolo': testi.titolo,
        'budget': testi.budget,
        'annulla': testi.annulla,
        ...altro,
      });
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'annullata':
          return null;
        case 'nonValida':
          throw const ImprontaNonPiuValida();
        default:
          throw ErroreImpronta(e.message ?? e.code);
      }
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> togli(String id) async {
    try {
      await _canale.invokeMethod<void>('togli', {'id': id});
    } on PlatformException {
      // Una chiave rimasta non apre niente: vale solo per quel budget.
    } on MissingPluginException {
      // Piattaforma senza il canale.
    }
  }
}

/// Quello giusto per la piattaforma corrente; nei test si sostituisce.
SbloccoImpronta sbloccoImpronta = Platform.isAndroid
    ? const SbloccoImprontaAndroid()
    : const SbloccoImprontaNullo();

/// Chiede l'impronta e restituisce la chiave di [voce], controllata con la
/// firma della protezione: dopo una password tolta e rimessa la chiave è
/// un'altra e quella salvata si butta ([ImprontaNonPiuValida]). `null` se si
/// annulla.
Future<Uint8List?> chiaveConImpronta(
  BuildContext context,
  ArchivioBudget archivio,
  VoceBudget voce,
) async {
  final chiave = await sbloccoImpronta.leggi(voce.id, (
    titolo: context.l.improntaSblocca,
    budget: voce.nome,
    annulla: context.l.improntaUsaPassword,
  ));
  if (chiave == null) return null;
  final protezione = archivio.protezione(voce);
  if (protezione != null && await protezione.firmataCon(chiave)) return chiave;
  await sbloccoImpronta.togli(voce.id);
  throw const ImprontaNonPiuValida();
}

/// Il pulsante "Usa l'impronta" delle finestre di sblocco. Compare solo se
/// l'impronta è attiva per [voce]; in quel caso la chiede subito, una volta.
/// Per un altro budget va ricreato (con una chiave diversa).
class PulsanteImpronta extends StatefulWidget {
  const PulsanteImpronta({
    super.key,
    required this.archivio,
    required this.voce,
    required this.abilitato,
    required this.onChiave,
    required this.onErrore,
  });

  final ArchivioBudget archivio;
  final VoceBudget voce;
  final bool abilitato;

  /// L'impronta è giusta: la chiave dei dati del budget.
  final ValueChanged<Uint8List> onChiave;

  /// Messaggio da mostrare sotto il campo della password.
  final ValueChanged<Messaggio> onErrore;

  @override
  State<PulsanteImpronta> createState() => _PulsanteImprontaState();
}

class _PulsanteImprontaState extends State<PulsanteImpronta> {
  bool _attiva = false;
  bool _inCorso = false;

  @override
  void initState() {
    super.initState();
    sbloccoImpronta.attiva(widget.voce.id).then((attiva) {
      if (!mounted || !attiva) return;
      setState(() => _attiva = true);
      _chiedi();
    });
  }

  Future<void> _chiedi() async {
    if (_inCorso || !widget.abilitato) return;
    setState(() => _inCorso = true);
    try {
      final chiave = await chiaveConImpronta(
        context,
        widget.archivio,
        widget.voce,
      );
      if (mounted && chiave != null) widget.onChiave(chiave);
    } on ImprontaNonPiuValida {
      if (!mounted) return;
      setState(() => _attiva = false);
      widget.onErrore((l) => l.improntaNonPiuValida);
    } catch (e) {
      if (mounted) widget.onErrore((l) => l.improntaErrore('$e'));
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) => _attiva
      ? Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: widget.abilitato && !_inCorso ? _chiedi : null,
            icon: const Icon(Icons.fingerprint),
            label: Text(context.l.improntaUsa),
          ),
        )
      : const SizedBox.shrink();
}
