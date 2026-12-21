// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_transazioni.dart';

/// L'elenco del registro sul telefono: `riga` costruisce una voce della lista
/// pigra.
class _Elenco {
  const _Elenco({this.conConto = false});

  final bool conConto;

  Widget riga(BuildContext context, RigaRegistro r, int i) {
    return Builder(
      builder: (context) {
        final t = r.transazione;
        final testi = testiRiga(context.l, r);
        final sottotitolo = [
          dataBreve(t.data),
          if (conConto) r.conto,
          r.divisa ? context.l.divisaBreve : testi.categoria,
          if ((t.nota ?? '').isNotEmpty) t.nota!,
        ].join(' · ');
        final schede =
            Colori.disposizione == Disposizione.carte ||
            Colori.disposizione == Disposizione.icone;
        final beneficiario = testi.beneficiario.isEmpty
            ? testi.categoria
            : testi.beneficiario;
        final voce = Container(
          decoration: i == 0 || schede
              ? null
              : BoxDecoration(
                  border: Border(top: BorderSide(color: Colori.bordoLeggero)),
                ),
          child: ListTile(
            onTap: _modificabile(r) ? () => _modifica(context, r) : null,
            onLongPress: () => _chiediEliminazione(context, r),
            contentPadding: const EdgeInsets.only(left: 16, right: 4),
            leading: Colori.disposizione == Disposizione.carte
                ? _Avatar(beneficiario)
                : null,
            title: _Beneficiario(
              testo: beneficiario,
              ricorrente: t.ricorrenzaId != null,
              trasferimento: r.trasferimento,
              banca: t.idEsterno != null,
            ),
            subtitle: !r.divisa
                ? _sottotitolo(context, r, sottotitolo)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sottotitolo(context, r, sottotitolo),
                      _PartiRiga(r),
                    ],
                  ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  // Senza importo: un promemoria.
                  t.importo == 0
                      ? '—'
                      : formattaImporto(t.importo, conValuta: true),
                  style: stile(
                    peso: 600,
                    cifre: true,
                    colore: t.importo > 0 ? Colori.accentoScuro : Colori.testo,
                  ),
                ),
                _Stato(transazione: t),
              ],
            ),
          ),
        );
        return schede ? _scheda(voce) : voce;
      },
    );
  }

  Widget _sottotitolo(
    BuildContext context,
    RigaRegistro r,
    String sottotitolo,
  ) {
    return eUscitaSenzaCategoria(r)
        ? Semantics(
            label: context.l.uscitaSenzaCategoriaSottotitolo(sottotitolo),
            excludeSemantics: true,
            child: Text.rich(
              TextSpan(
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 14,
                      color: Colori.attenzione,
                    ),
                  ),
                  TextSpan(
                    text: ' $sottotitolo',
                    style: stile(
                      dimensione: 12,
                      peso: 600,
                      colore: Colori.attenzione,
                    ),
                  ),
                ],
              ),
            ),
          )
        : Text(
            sottotitolo,
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          );
  }
}
