// SPDX-License-Identifier: GPL-3.0-or-later
/// Ordinamento comune degli elenchi di spese nei dettagli (Report e Budget):
/// intestazione con le voci «Data» e «Importo».
library;

import '../l10n/contesto.dart';

import 'package:material_ui/material_ui.dart';

import '../dati/database.dart';
import 'tema.dart';

enum CriterioSpese { data, importo }

/// Criterio e verso scelti. Di partenza: data, dalla più recente.
class OrdineSpese {
  const OrdineSpese({
    this.criterio = CriterioSpese.data,
    this.decrescente = true,
  });

  final CriterioSpese criterio;

  /// Data: dalla più recente. Importo: dalla spesa più alta.
  final bool decrescente;

  /// Un tocco su [scelto]: se è già attivo inverte l'ordine, altrimenti lo
  /// attiva partendo dal più recente / più alto.
  OrdineSpese tocca(CriterioSpese scelto) => scelto == criterio
      ? OrdineSpese(criterio: criterio, decrescente: !decrescente)
      : OrdineSpese(criterio: scelto);

  /// Copia di [righe] ordinata; a parità, la data più recente prima.
  List<RigaRegistro> ordina(List<RigaRegistro> righe) {
    final copia = List.of(righe);
    final verso = decrescente ? 1 : -1;
    copia.sort((a, b) {
      final ta = a.transazione;
      final tb = b.transazione;
      var c = criterio == CriterioSpese.importo
          ? ta.importo.compareTo(tb.importo) // spesa più alta = più negativa
          : tb.data.compareTo(ta.data);
      c *= verso;
      if (c != 0) return c;
      return tb.data.compareTo(ta.data);
    });
    return copia;
  }
}

/// Intestazione con «Data» e «Importo», da mettere sopra l'elenco.
class IntestazioneOrdineSpese extends StatelessWidget {
  const IntestazioneOrdineSpese({
    super.key,
    required this.ordine,
    required this.onCambia,
  });

  final OrdineSpese ordine;
  final ValueChanged<OrdineSpese> onCambia;

  @override
  Widget build(BuildContext context) {
    Widget voce(String testo, CriterioSpese c) {
      final attiva = ordine.criterio == c;
      return Semantics(
        button: true,
        selected: attiva,
        excludeSemantics: true,
        label: attiva
            ? context.l.ordinaPerDirezione(
                testo,
                ordine.decrescente
                    ? context.l.decrescente
                    : context.l.crescente,
              )
            : context.l.ordinaPer(testo),
        onTap: () => onCambia(ordine.tocca(c)),
        child: InkWell(
          onTap: () => onCambia(ordine.tocca(c)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  testo,
                  style: stile(
                    dimensione: 12,
                    peso: attiva ? 700 : 500,
                    colore: attiva ? Colori.accentoScuro : Colori.testoTenue,
                  ),
                ),
                if (attiva)
                  Icon(
                    ordine.decrescente
                        ? Icons.arrow_downward
                        : Icons.arrow_upward,
                    size: 14,
                    color: Colori.accentoScuro,
                    semanticLabel: ordine.decrescente
                        ? context.l.decrescente
                        : context.l.crescente,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 24, 6),
      child: Row(
        children: [
          Text(
            context.l.ordinaPerEtichetta,
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          ),
          const SizedBox(width: 4),
          voce(context.l.data, CriterioSpese.data),
          voce(context.l.importo, CriterioSpese.importo),
        ],
      ),
    );
  }
}
