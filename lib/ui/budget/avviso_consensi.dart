/// Avviso nel Budget quando il consenso di una banca collegata è scaduto o sta
/// per scadere: porta alla schermata Banche, dove c'è «Rinnova».
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../../core/consenso_banca.dart';
import '../../l10n/contesto.dart';
import '../banche/aggiorna_banche.dart' show apriBanche;
import '../stato_app.dart';
import '../tema.dart';

class AvvisoConsensi extends StatelessWidget {
  const AvvisoConsensi({super.key, this.telefono = false});

  final bool telefono;

  void _apri(BuildContext context) {
    apriBanche(context);
  }

  @override
  Widget build(BuildContext context) {
    // Su Android le banche non sono supportate (DECISIONI 42).
    if (defaultTargetPlatform == TargetPlatform.android ||
        StatoApp.di(context).avvisoConsensiNascosto) {
      return const SizedBox.shrink();
    }
    final l = context.l;
    return Osserva<String?>(
      carica: (db) async => testoAvvisoConsensi(l, [
        for (final c in await db.elencoCollegamentiBanca())
          (banca: c.banca, scadenza: c.scadenzaConsenso),
      ], DateTime.now()),
      caricamento: const SizedBox.shrink(),
      builder: (context, testo) {
        if (testo == null) return const SizedBox.shrink();
        return Padding(
          padding: telefono
              ? const EdgeInsets.fromLTRB(12, 10, 12, 2)
              : const EdgeInsets.only(top: 16),
          child: Material(
            key: const Key('avviso-consensi'),
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Colori.errore.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(Colori.raggio + 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _apri(context),
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 4),
                child: Row(
                  children: [
                    Icon(Icons.link_off, size: 20, color: Colori.errore),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        testo,
                        style: stile(peso: 600, colore: Colori.errore),
                      ),
                    ),
                    IconButton(
                      tooltip: context.l.nascondiAvvisoConsensi,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () =>
                          StatoApp.leggi(context).nascondiAvvisoConsensi(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
