// SPDX-License-Identifier: GPL-3.0-or-later
/// Notifiche di Android per ricorrenti da confermare e consensi delle banche
/// (DECISIONI.md, voce 83).
///
/// L'app non lavora in background: mentre è aperta consegna al telefono i
/// promemoria dei prossimi giorni, e `Notifiche.kt` li mostra all'ora giusta.
/// Sui computer non ci sono: lì bastano gli avvisi nel Budget.
library;

import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/promemoria.dart';
import '../dati/database.dart';
import '../l10n/contesto.dart';
import 'formati.dart';
import 'stato_app.dart';

/// Consegna i promemoria al sistema.
abstract class Notifiche {
  /// Falso dove non esistono (desktop, test).
  bool get supportate;

  /// Vero se accese nell'app e permesse dal telefono.
  Future<bool> attive();

  /// Le accende, chiedendo il permesso se serve. Falso se è negato.
  Future<bool> accendi();

  /// Le spegne e dimentica tutti i promemoria.
  Future<void> spegni();

  /// Sostituisce i promemoria del budget [budgetId].
  Future<void> pianifica(
    String budgetId,
    List<Promemoria> promemoria, {
    required String canale,
    required String budget,
  });

  /// Dimentica i promemoria del budget [budgetId].
  Future<void> togli(String budgetId);
}

class NotificheNulle implements Notifiche {
  const NotificheNulle();

  @override
  bool get supportate => false;

  @override
  Future<bool> attive() async => false;

  @override
  Future<bool> accendi() async => false;

  @override
  Future<void> spegni() async {}

  @override
  Future<void> pianifica(
    String budgetId,
    List<Promemoria> promemoria, {
    required String canale,
    required String budget,
  }) async {}

  @override
  Future<void> togli(String budgetId) async {}
}

/// Parla con `Notifiche.kt` tramite un canale della piattaforma.
class NotificheAndroid implements Notifiche {
  const NotificheAndroid();

  static const _canale = MethodChannel(
    'io.github.bashbbq.duckysaving/notifiche',
  );

  @override
  bool get supportate => true;

  @override
  Future<bool> attive() async => await _chiama<bool>('attive') ?? false;

  @override
  Future<bool> accendi() async => await _chiama<bool>('accendi') ?? false;

  @override
  Future<void> spegni() => _chiama<void>('spegni');

  @override
  Future<void> pianifica(
    String budgetId,
    List<Promemoria> promemoria, {
    required String canale,
    required String budget,
  }) => _chiama<void>('pianifica', {
    'id': budgetId,
    'canale': canale,
    'budget': budget,
    'promemoria': [
      for (final p in promemoria)
        {
          'chiave': p.chiave,
          'quando': p.quando.millisecondsSinceEpoch,
          'titolo': p.titolo,
          'testo': p.testo,
        },
    ],
  });

  @override
  Future<void> togli(String budgetId) =>
      _chiama<void>('togli', {'id': budgetId});

  Future<T?> _chiama<T>(String metodo, [Object? argomenti]) async {
    try {
      return await _canale.invokeMethod<T>(metodo, argomenti);
    } on PlatformException catch (e) {
      // Un promemoria mancato non deve fermare l'app.
      debugPrint('Notifiche: $metodo: $e');
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Quelle della piattaforma corrente; i test le sostituiscono.
Notifiche notifiche = Platform.isAndroid
    ? const NotificheAndroid()
    : const NotificheNulle();

/// Ricalcola i promemoria del budget aperto in [stato]. Un errore non ferma
/// l'app: restano quelli di prima.
Future<void> aggiornaPromemoria(StatoApp stato, {DateTime? adesso}) async {
  final budget = stato.budget;
  if (!notifiche.supportate || budget == null) return;
  try {
    if (!await notifiche.attive()) return;
    final DatabaseDuckySaving db = stato.db;
    final ora = adesso ?? DateTime.now();
    final l = lCorrente;
    await notifiche.pianifica(
      budget.id,
      calcolaPromemoria(
        l,
        adesso: ora,
        volte: await db.volteDaConfermare(oggi: ora, giorni: giorniPromemoria),
        consensi: [
          for (final c in await db.elencoCollegamentiBanca())
            (banca: c.banca, scadenza: c.scadenzaConsenso),
        ],
        data: dataCompleta,
        riservato: stato.protetto,
      ),
      canale: l.notTitolo,
      budget: budget.nome,
    );
  } catch (e) {
    debugPrint('Promemoria non aggiornati: $e');
  }
}

/// La voce «Notifiche» nella scheda Altro del telefono; niente dove non ci
/// sono.
class InterruttoreNotifiche extends StatefulWidget {
  const InterruttoreNotifiche({super.key});

  @override
  State<InterruttoreNotifiche> createState() => _InterruttoreNotificheState();
}

class _InterruttoreNotificheState extends State<InterruttoreNotifiche> {
  bool _attive = false;

  @override
  void initState() {
    super.initState();
    notifiche.attive().then((a) {
      if (mounted) setState(() => _attive = a);
    });
  }

  Future<void> _cambia(bool valore) async {
    final stato = StatoApp.leggi(context);
    final messaggi = ScaffoldMessenger.of(context);
    final negate = context.l.notNegate;
    if (!valore) {
      await notifiche.spegni();
      if (mounted) setState(() => _attive = false);
      return;
    }
    final permesse = await notifiche.accendi();
    if (mounted) setState(() => _attive = permesse);
    if (permesse) {
      await aggiornaPromemoria(stato);
    } else {
      messaggi.showSnackBar(SnackBar(content: Text(negate)));
    }
  }

  @override
  Widget build(BuildContext context) => notifiche.supportate
      ? SwitchListTile(
          key: const Key('interruttore-notifiche'),
          title: Text(context.l.notTitolo),
          subtitle: Text(context.l.notSub),
          value: _attive,
          onChanged: _cambia,
        )
      : const SizedBox.shrink();
}
