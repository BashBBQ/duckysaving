// SPDX-License-Identifier: GPL-3.0-or-later
/// La lingua scelta dall'utente, salvata sul dispositivo.
///
/// `null` vuol dire «quella del sistema»: se il sistema è in italiano l'app è
/// in italiano, in ogni altro caso in inglese.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, debugPrint;
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../core/lingua.dart';

/// La scelta in uso: `null` = lingua del sistema, altrimenti `it` o `en`.
/// L'app ascolta questo valore e ridisegna tutto quando cambia.
class ScelteLingua {
  ScelteLingua._();

  static final ValueNotifier<String?> scelta = ValueNotifier<String?>(null);
  static bool _soloMemoria = false;

  static Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/lingua.json');

  /// Legge la scelta salvata, da fare prima di avviare l'app.
  static Future<void> carica() async {
    if (_soloMemoria) return;
    try {
      final f = await _file();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString());
        final codice = j is Map ? j['codice'] : null;
        scelta.value = codice is String && lingueSupportate.contains(codice)
            ? codice
            : null;
      }
    } catch (e) {
      debugPrint('Lingua scelta non leggibile: $e');
    }
  }

  /// Cambia la lingua e la ricorda.
  static Future<void> imposta(String? codice) async {
    scelta.value = codice;
    if (_soloMemoria) return;
    try {
      await (await _file()).writeAsString(jsonEncode({'codice': codice}));
    } catch (e) {
      debugPrint('Lingua scelta non salvata: $e');
    }
  }

  /// Solo per i test: niente file sul disco.
  static void provaSoloMemoria() => _soloMemoria = true;
}

/// Lingua di un sistema: italiano se è italiano, altrimenti inglese.
Locale lingueDelSistema(Locale? sistema, Iterable<Locale> supportate) =>
    Locale(sistema?.languageCode == 'it' ? 'it' : 'en');

/// Costruisce l'app con la lingua scelta in [scelta]. Senza [scelta] la
/// lingua è fissa in italiano (così nei test).
class LinguaApp extends StatelessWidget {
  const LinguaApp({super.key, this.scelta, required this.costruisci});

  final ValueListenable<String?>? scelta;
  final Widget Function(
    Locale? locale,
    Locale? Function(Locale?, Iterable<Locale>)? risolvi,
  )
  costruisci;

  @override
  Widget build(BuildContext context) {
    final s = scelta;
    if (s == null) return costruisci(const Locale('it'), null);
    return ValueListenableBuilder<String?>(
      valueListenable: s,
      builder: (context, codice, _) =>
          costruisci(codice == null ? null : Locale(codice), lingueDelSistema),
    );
  }
}
