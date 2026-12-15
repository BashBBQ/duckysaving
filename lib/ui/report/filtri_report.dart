/// Barra dei filtri del Report: conti, categorie e beneficiari.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/filtro_report.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Una voce scelta nei filtri; [gruppo] raggruppa le categorie.
typedef VoceFiltro = ({String id, String nome, String? gruppo});

/// Tre pulsanti (Conti, Categorie, Beneficiari) che aprono la scelta, e
/// "Azzera" quando c'è almeno un filtro. Valgono per tutte le schede.
class BarraFiltri extends StatelessWidget {
  const BarraFiltri({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final filtro = stato.filtroReport;

    String testo(String nome, Set<String>? scelti, String tutti) =>
        scelti == null ? '$nome: $tutti' : '$nome: ${scelti.length}';

    Future<void> scegli({
      required String titolo,
      required Future<List<VoceFiltro>> Function() voci,
      required Set<String>? scelti,
      required FiltroReport Function(Set<String>?) applica,
      bool ricerca = false,
    }) async {
      final elenco = await voci();
      if (!context.mounted) return;
      final risultato = await mostraSceltaFiltro(
        context,
        titolo: titolo,
        voci: elenco,
        scelti: scelti,
        ricerca: ricerca,
      );
      if (risultato == null || !context.mounted) return;
      StatoApp.leggi(context).filtroReport = applica(risultato.$1);
    }

    Widget pulsante(String etichetta, bool attivo, VoidCallback azione) {
      return OutlinedButton.icon(
        style: attivo
            ? OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFDCE8FB),
                foregroundColor: Colori.accentoScuro,
                side: const BorderSide(color: Colori.accento),
              )
            : null,
        onPressed: azione,
        icon: const Icon(Icons.filter_list, size: 18),
        label: Text(etichetta),
      );
    }

    final db = stato.db;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        pulsante(
          testo('Conti', filtro.conti, 'tutti'),
          filtro.conti != null,
          () => scegli(
            titolo: 'Conti',
            scelti: filtro.conti,
            voci: () async => [
              for (final s in await db.saldiConti())
                (id: s.conto.id, nome: s.conto.nome, gruppo: null),
            ],
            applica: (v) => filtro.copiaCon(conti: () => v),
          ),
        ),
        pulsante(
          testo('Categorie', filtro.categorie, 'tutte'),
          filtro.categorie != null,
          () => scegli(
            titolo: 'Categorie',
            scelti: filtro.categorie,
            ricerca: true,
            voci: () async => [
              for (final (g, c) in await db.categorieOrdinate())
                (id: c.id, nome: c.nome, gruppo: g.nome),
            ],
            applica: (v) => filtro.copiaCon(categorie: () => v),
          ),
        ),
        pulsante(
          testo('Beneficiari', filtro.beneficiari, 'tutti'),
          filtro.beneficiari != null,
          () => scegli(
            titolo: 'Beneficiari',
            scelti: filtro.beneficiari,
            ricerca: true,
            voci: () async => [
              for (final b in await db.beneficiariNoti())
                (id: b.chiave, nome: b.nome, gruppo: null),
            ],
            applica: (v) => filtro.copiaCon(beneficiari: () => v),
          ),
        ),
        if (!filtro.vuoto)
          TextButton.icon(
            onPressed: () =>
                StatoApp.leggi(context).filtroReport = const FiltroReport(),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Azzera filtri'),
          ),
      ],
    );
  }
}

/// Nota sotto la barra quando un filtro cambia il significato dei numeri.
class NotaFiltri extends StatelessWidget {
  const NotaFiltri({super.key});

  @override
  Widget build(BuildContext context) {
    final filtro = StatoApp.di(context).filtroReport;
    if (filtro.vuoto) return const SizedBox.shrink();
    final parti = [
      'Contano solo le transazioni che passano i filtri.',
      if (filtro.categorie != null)
        'Con il filtro sulle categorie restano fuori le entrate da assegnare '
            'e le uscite senza categoria; l\'assegnato è solo quello delle '
            'categorie scelte.',
      if (filtro.conti != null || filtro.beneficiari != null)
        'L\'assegnato non dipende da conti e beneficiari.',
      'Il patrimonio dipende solo dai conti.',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        parti.join(' '),
        style: stile(dimensione: 12, colore: Colori.testoTenue),
      ),
    );
  }
}

/// Scelta multipla per un filtro. Restituisce `null` se si annulla, altrimenti
/// un record con le voci scelte: `null` dentro il record vuol dire "tutte".
Future<(Set<String>?,)?> mostraSceltaFiltro(
  BuildContext context, {
  required String titolo,
  required List<VoceFiltro> voci,
  required Set<String>? scelti,
  bool ricerca = false,
}) {
  final tutti = {for (final v in voci) v.id};
  final selezione = {...(scelti ?? tutti)}..retainAll(tutti);
  var cerca = '';
  return showDialog<(Set<String>?,)>(
    context: context,
    builder: (contesto) => StatefulBuilder(
      builder: (contesto, aggiorna) {
        final visibili = [
          for (final v in voci)
            // Per le categorie vale anche il nome del gruppo.
            if (cerca.isEmpty ||
                v.nome.toLowerCase().contains(cerca) ||
                (v.gruppo?.toLowerCase().contains(cerca) ?? false))
              v,
        ];
        final righe = <Widget>[];
        String? gruppoCorrente;
        for (final v in visibili) {
          if (v.gruppo != null && v.gruppo != gruppoCorrente) {
            gruppoCorrente = v.gruppo;
            final delGruppo = {
              for (final w in voci)
                if (w.gruppo == v.gruppo) w.id,
            };
            final quanti = delGruppo.where(selezione.contains).length;
            righe.add(
              CheckboxListTile(
                dense: true,
                tristate: true,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(v.gruppo!, style: stile(peso: 600)),
                value: quanti == 0
                    ? false
                    : quanti == delGruppo.length
                    ? true
                    : null,
                onChanged: (_) => aggiorna(() {
                  if (quanti == delGruppo.length) {
                    selezione.removeAll(delGruppo);
                  } else {
                    selezione.addAll(delGruppo);
                  }
                }),
              ),
            );
          }
          righe.add(
            CheckboxListTile(
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.only(left: v.gruppo == null ? 0 : 24),
              title: Text(v.nome),
              value: selezione.contains(v.id),
              onChanged: (s) => aggiorna(() {
                if (s ?? false) {
                  selezione.add(v.id);
                } else {
                  selezione.remove(v.id);
                }
              }),
            ),
          );
        }
        final dialogo = AlertDialog(
          title: Text(
            titolo,
            style: stile(dimensione: 20, peso: 700, titolo: true),
          ),
          content: SizedBox(
            width: 420,
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ricerca) ...[
                  TextField(
                    key: const Key('cerca-filtro'),
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Cerca',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (t) =>
                        aggiorna(() => cerca = t.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    TextButton(
                      onPressed: () => aggiorna(() => selezione.addAll(tutti)),
                      child: const Text('Tutti'),
                    ),
                    TextButton(
                      onPressed: () => aggiorna(selezione.clear),
                      child: const Text('Nessuno'),
                    ),
                    const Spacer(),
                    Text(
                      '${selezione.length} di ${tutti.length}',
                      style: stile(colore: Colori.testoTenue, cifre: true),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(child: ListView(children: righe)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contesto).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              // Senza nessuna voce il Report sarebbe vuoto.
              onPressed: selezione.isEmpty
                  ? null
                  : () => selezione.isEmpty
                        ? null
                        : Navigator.of(contesto).pop((
                            selezione.length == tutti.length
                                ? null
                                : {...selezione},
                          )),
              child: const Text('Applica'),
            ),
          ],
        );
        // Casella vuota con il solo bordo, piena e con il segno se scelta.
        return Theme(
          data: Theme.of(contesto).copyWith(
            checkboxTheme: CheckboxThemeData(
              fillColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.selected)
                    ? Colori.accento
                    : Colors.transparent,
              ),
              checkColor: const WidgetStatePropertyAll(Colori.bianco),
              side: const BorderSide(color: Colori.bordoCampo, width: 2),
            ),
          ),
          child: dialogo,
        );
      },
    ),
  );
}
