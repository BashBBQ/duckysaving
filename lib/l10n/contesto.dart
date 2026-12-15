import 'package:flutter/widgets.dart';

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
