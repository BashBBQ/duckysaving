// SPDX-License-Identifier: GPL-3.0-or-later
/// Promemoria discreto negli ultimi giorni del mese: soldi ancora da
/// assegnare e categorie in negativo.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/budget.dart';
import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Vero se [mese] è quello di [oggi] e mancano al più [giorni] giorni,
/// compreso oggi, alla sua fine.
bool ultimiGiorniDelMese(Mese mese, DateTime oggi, {int giorni = 5}) =>
    mese.contiene(oggi) &&
    oggi.day > DateTime(oggi.year, oggi.month + 1, 0).day - giorni;

/// `null` se non c'è niente da ricordare.
String? testoPromemoria(
  AppLocalizations l, {
  required int daAssegnare,
  required int inNegativo,
}) {
  final parti = [
    if (daAssegnare > 0)
      l.promemoriaRestano(formattaImporto(daAssegnare, conValuta: true)),
    if (inNegativo > 0) l.promemoriaNegative(inNegativo),
  ];
  return parti.isEmpty ? null : l.promemoriaTesto(parti.join(l.congiunzioneE));
}

class PromemoriaFineMese extends StatelessWidget {
  const PromemoriaFineMese({
    super.key,
    required this.riepilogo,
    this.telefono = false,
    this.oggi,
  });

  final RiepilogoBudget riepilogo;
  final bool telefono;

  /// Solo per i test; di norma adesso.
  final DateTime? oggi;

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final mese = riepilogo.mese;
    final testo = testoPromemoria(
      context.l,
      daAssegnare: riepilogo.daAssegnare,
      inNegativo: riepilogo.voci.where((v) => v.disponibile < 0).length,
    );
    if (testo == null ||
        !ultimiGiorniDelMese(mese, oggi ?? DateTime.now()) ||
        stato.promemoriaChiuso(mese)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: telefono
          ? const EdgeInsets.fromLTRB(12, 10, 12, 2)
          : const EdgeInsets.only(top: 16),
      child: Container(
        key: const Key('promemoria-fine-mese'),
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: Colori.fondoAvviso,
          border: Border.all(color: Colori.bordoAvviso),
          borderRadius: BorderRadius.circular(Colori.raggio + 2),
        ),
        child: Row(
          children: [
            Icon(Icons.event_note, size: 20, color: Colori.accentoScuro),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                testo,
                style: stile(dimensione: 13, colore: Colori.accentoScuro),
              ),
            ),
            IconButton(
              tooltip: context.l.promemoriaChiudi,
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => stato.chiudiPromemoria(mese),
            ),
          ],
        ),
      ),
    );
  }
}
