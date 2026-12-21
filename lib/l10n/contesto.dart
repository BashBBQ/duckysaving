// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import '../core/lingua.dart';
import 'app_localizations.dart';

/// Scorciatoia: `context.l.testo` al posto di `AppLocalizations.of(context)`.
extension LocalizzazioneContesto on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);
}

/// Un testo che si traduce quando serve: i servizi senza contesto (letture di
/// file, errori) lo restituiscono come funzione e la schermata lo chiama con
/// la propria lingua.
typedef Messaggio = String Function(AppLocalizations l);

/// I testi nella lingua corrente ([Lingua]), per le funzioni senza contesto
/// (nomi generati nei dati, errori dei servizi).
AppLocalizations get lCorrente => lookupAppLocalizations(Locale(Lingua.codice));

/// Imposta [Lingua] dalla lingua con cui l'app sta disegnando [child]: i
/// formati senza contesto (mesi, importi) seguono così quella dei testi.
class AmbitoLingua extends StatelessWidget {
  const AmbitoLingua({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Lingua.imposta(Localizations.localeOf(context).languageCode);
    return child;
  }
}

/// Provvisorio: testi di funzioni senza contesto ancora da migrare (passi
/// 3-7 di `docs/IDEE.md`); restano in italiano finché non ricevono la lingua.
AppLocalizations get lProvvisoria => lookupAppLocalizations(const Locale('it'));

/// I delegati delle traduzioni: i nostri testi più quelli di material_ui e dei
/// widget. Non si usa `AppLocalizations.localizationsDelegates`: il file
/// generato dalle versioni recenti di Flutter punta ai delegati vecchi di
/// `flutter_localizations`, che non servono i widget di material_ui.
const List<LocalizationsDelegate<dynamic>> delegatiLocalizzazione =
    <LocalizationsDelegate<dynamic>>[
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ];
