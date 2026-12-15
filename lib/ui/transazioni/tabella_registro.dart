part of 'schermata_transazioni.dart';

/// Le colonne del registro su desktop: `intestazione` e `riga` costruiscono
/// le singole voci della lista pigra.
class _Tabella {
  const _Tabella({
    required this.ordine,
    required this.crescente,
    required this.onOrdina,
    this.conColonnaConto = false,
  });

  final bool conColonnaConto;
  final OrdinePer ordine;
  final bool crescente;
  final ValueChanged<OrdinePer> onOrdina;

  Widget _intestazione(BuildContext context, OrdinePer colonna) {
    final attiva = colonna == ordine;
    return InkWell(
      onTap: () => onOrdina(colonna),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                colonna.etichetta(context.l).toUpperCase(),
                style: attiva
                    ? stileIntestazione.copyWith(color: Colori.testo)
                    : stileIntestazione,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (attiva)
              Icon(
                crescente ? Icons.arrow_upward : Icons.arrow_downward,
                size: 14,
                color: Colori.testo,
                semanticLabel: crescente
                    ? context.l.crescente
                    : context.l.decrescente,
              ),
          ],
        ),
      ),
    );
  }

  /// Larghezza minima della schermata (colonne e margini): sotto, scorre in
  /// orizzontale.
  static const larghezzaMinima = 820.0 + 64;

  Widget _riga(List<Widget> celle, {bool intestazione = false}) {
    // Data, [conto], beneficiario, categoria, nota, uscita, entrata, stato.
    final flessi = [0, if (conColonnaConto) 9, 12, 10, 10, 0, 0, 0];
    final fissi = [
      70.0,
      if (conColonnaConto) 0.0,
      0.0,
      0.0,
      0.0,
      100.0,
      100.0,
      44.0,
    ];
    final primaColonnaImporti = conColonnaConto ? 5 : 4;
    final colonnaStato = flessi.length - 1;
    return Container(
      constraints: BoxConstraints(minHeight: intestazione ? 40 : 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      decoration: intestazione
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: Colori.bordoLeggero)),
            ),
      child: Row(
        children: [
          for (var i = 0; i < celle.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            if (flessi[i] > 0)
              Expanded(flex: flessi[i], child: celle[i])
            else
              SizedBox(
                width: fissi[i],
                child: Align(
                  alignment: i >= primaColonnaImporti
                      ? (i == colonnaStato
                            ? Alignment.center
                            : Alignment.centerRight)
                      : Alignment.centerLeft,
                  child: celle[i],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget intestazione(BuildContext context) => _riga(intestazione: true, [
    for (final o in OrdinePer.values)
      if (o != OrdinePer.conto || conColonnaConto) _intestazione(context, o),
  ]);

  Widget riga(BuildContext context, RigaRegistro r) {
    final cifre = stile(cifre: true);
    return InkWell(
      onTap: _modificabile(r) ? () => _modifica(context, r) : null,
      onLongPress: () => _chiediEliminazione(context, r),
      onSecondaryTap: () => _chiediEliminazione(context, r),
      child: Builder(
        builder: (context) {
          final t = r.transazione;
          final testi = testiRiga(context.l, r);
          return _riga([
            Text(
              dataBreve(t.data),
              style: cifre.copyWith(color: Colori.testoTenue),
            ),
            if (conColonnaConto) Text(r.conto),
            _Beneficiario(
              testo: testi.beneficiario,
              ricorrente: t.ricorrenzaId != null,
              trasferimento: r.trasferimento,
              banca: t.idEsterno != null,
            ),
            r.divisa
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Categoria(
                        testo: context.l.divisaBreve,
                        senza: eUscitaSenzaCategoria(r),
                      ),
                      _PartiRiga(r),
                    ],
                  )
                : _Categoria(
                    testo: testi.categoria,
                    senza: eUscitaSenzaCategoria(r),
                  ),
            Text(t.nota ?? '', style: stile(colore: Colori.testoTenue)),
            Text(
              t.importo < 0 ? formattaImporto(-t.importo, conValuta: true) : '',
              style: cifre,
            ),
            Text(
              t.importo > 0 ? formattaImporto(t.importo, conValuta: true) : '',
              style: stile(peso: 600, cifre: true, colore: Colori.accentoScuro),
            ),
            _Stato(transazione: t),
          ]);
        },
      ),
    );
  }
}
