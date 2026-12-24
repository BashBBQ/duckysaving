// SPDX-License-Identifier: GPL-3.0-or-later
/// Avviso nel Budget quando, con i movimenti già programmati, un conto va
/// sotto zero entro la fine del mese prossimo: porta alla Previsione.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/previsione.dart';
import '../../dati/database.dart';
import '../../l10n/contesto.dart';
import '../formati.dart';
import '../guscio.dart' show larghezzaDesktop;
import '../report/grafici_report.dart';
import '../report/report_mensili.dart' show SchermataPrevisione;
import '../stato_app.dart';
import '../tema.dart';

class AvvisoPrevisione extends StatelessWidget {
  const AvvisoPrevisione({super.key, this.telefono = false, this.oggi});

  final bool telefono;

  /// Solo per i test; di norma adesso.
  final DateTime? oggi;

  void _apri(BuildContext context) {
    // La barra laterale c'è solo nella finestra larga: altrove si apre una
    // schermata a sé.
    if (MediaQuery.sizeOf(context).width >= larghezzaDesktop) {
      StatoApp.leggi(context).apriPrevisione();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SchermataPrevisione()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (StatoApp.di(context).avvisoPrevisioneNascosto) {
      return const SizedBox.shrink();
    }
    return Osserva<List<PrevisioneConto>>(
      // Un conto già sotto zero oggi si vede da sé: l'avviso è per gli altri.
      carica: (db) async => [
        for (final c in (await db.previsioneSaldo(
          quantiMesi: 2,
          oggi: oggi,
        )).sottoZero)
          if (!c.giaSottoZero) c,
      ],
      caricamento: const SizedBox.shrink(),
      builder: (context, conti) {
        if (conti.isEmpty) return const SizedBox.shrink();
        final l = context.l;
        final primo = conti.first;
        final giorno = dataCompleta(primo.sottoZeroDal!);
        return Padding(
          padding: telefono
              ? const EdgeInsets.fromLTRB(12, 10, 12, 2)
              : const EdgeInsets.only(top: 16),
          child: Material(
            key: const Key('avviso-previsione'),
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: Colori.errore.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(Colori.raggio + 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _apri(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                child: Row(
                  children: [
                    Icon(Icons.trending_down, size: 20, color: Colori.errore),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conti.length == 1
                                ? l.prevContoSottoZero(primo.conto.nome, giorno)
                                : l.prevContiSottoZero(conti.length, giorno),
                            style: stile(peso: 600, colore: Colori.errore),
                          ),
                          Text(
                            conti.length == 1
                                ? l.prevArrivaA(
                                    euro(primo.minimo),
                                    dataCompleta(primo.giornoMinimo),
                                  )
                                : [for (final c in conti) c.conto.nome]
                                      .join(', '),
                            style: stile(
                              dimensione: 12,
                              colore: Colori.testoTenue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!telefono)
                      TextButton(
                        onPressed: () => _apri(context),
                        child: Text(l.prevVedi),
                      ),
                    IconButton(
                      tooltip: l.prevNascondi,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () =>
                          StatoApp.leggi(context).nascondiAvvisoPrevisione(),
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
