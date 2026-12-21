// SPDX-License-Identifier: GPL-3.0-or-later
/// L'aspetto scelto dall'utente, salvato sul dispositivo, e il dialogo per
/// sceglierlo.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'tema.dart';

class SceltaAspetto {
  SceltaAspetto._();

  static final ValueNotifier<Aspetto> scelta = ValueNotifier(Aspetto.classico);
  static bool _soloMemoria = false;

  static Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/aspetto.json');

  /// Legge la scelta salvata, da fare prima di avviare l'app.
  static Future<void> carica() async {
    if (_soloMemoria) return;
    try {
      final f = await _file();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString());
        final nome = j is Map ? j['nome'] : null;
        _applica(Aspetto.values.asNameMap()[nome] ?? Aspetto.classico);
      }
    } catch (e) {
      debugPrint('Aspetto scelto non leggibile: $e');
    }
  }

  /// Cambia l'aspetto, ridisegna l'app e ricorda la scelta.
  static Future<void> imposta(Aspetto aspetto) async {
    _applica(aspetto);
    _ridisegna();
    if (_soloMemoria) return;
    try {
      await (await _file()).writeAsString(jsonEncode({'nome': aspetto.name}));
    } catch (e) {
      debugPrint('Aspetto scelto non salvato: $e');
    }
  }

  static void _applica(Aspetto aspetto) {
    Colori.attuale = aspetto.palette;
    scelta.value = aspetto;
  }

  /// I colori si leggono da [Colori], non dal contesto: per cambiarli va
  /// ricostruito e ridipinto tutto, anche i widget `const` e i pittori.
  static void _ridisegna() {
    void visita(Element e) {
      e.markNeedsBuild();
      if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
      e.visitChildren(visita);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visita);
  }

  /// Solo per i test: niente file sul disco.
  static void provaSoloMemoria() => _soloMemoria = true;
}

/// Icone della barra di stato del telefono leggibili su [sfondo], nelle
/// schermate senza barra del titolo.
Widget conBarraDiStato(Color sfondo, Widget child) {
  final icone = ThemeData.estimateBrightnessForColor(sfondo) == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle(
      statusBarIconBrightness: icone,
      statusBarBrightness: icone == Brightness.light
          ? Brightness.dark
          : Brightness.light,
    ),
    child: child,
  );
}

String nomeAspetto(AppLocalizations l, Aspetto a) => switch (a) {
  Aspetto.classico => l.aspettoClassico,
  Aspetto.paperella => l.aspettoPaperella,
  Aspetto.notte => l.aspettoNotte,
  Aspetto.nebbia => l.aspettoNebbia,
};

/// "Aspetto: Classico", per la voce di menu che apre la scelta.
String voceAspetto(BuildContext context) =>
    context.l.aspettoVoce(nomeAspetto(context.l, SceltaAspetto.scelta.value));

/// Apre la scelta dell'aspetto; l'app cambia subito.
Future<void> mostraScegliAspetto(BuildContext context) {
  final l = context.l;
  final attuale = SceltaAspetto.scelta.value;
  return showDialog<void>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.aspettoTitolo),
      children: [
        for (final a in Aspetto.values)
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(c);
              SceltaAspetto.imposta(a);
            },
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: a == attuale
                      ? const Icon(Icons.check, size: 18)
                      : null,
                ),
                Text(nomeAspetto(l, a)),
              ],
            ),
          ),
      ],
    ),
  );
}
