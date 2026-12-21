// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_transazioni.dart';

/// Il saldo iniziale si cambia da "Modifica conto", non da qui.
bool _modificabile(RigaRegistro r) => !r.transazione.saldoIniziale;

Future<void> _modifica(BuildContext context, RigaRegistro r) =>
    apriNuovaTransazione(context, esistente: r.transazione);

Future<void> _chiediEliminazione(BuildContext context, RigaRegistro r) async {
  final db = StatoApp.leggi(context).db;
  final conferma = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(context.l.eliminareTransazione),
      content: Text(
        r.trasferimento
            ? context.l.trasferimentoEliminato
            : context.l.transazioneEliminata,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(context.l.annulla),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(context.l.elimina),
        ),
      ],
    ),
  );
  if (conferma ?? false) await db.eliminaTransazione(r.transazione.id);
}

/// Beneficiario, con il simbolo della ripetizione se la transazione è stata
/// inserita da una ricorrenza.
/// Riga staccata dalle altre, per gli aspetti a schede.
Widget _scheda(Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Material(
    color: Colori.superficie,
    shape: RoundedRectangleBorder(
      side: BorderSide(color: Colori.bordo),
      borderRadius: BorderRadius.circular(Colori.raggioCarta),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  ),
);

/// Iniziale del beneficiario (aspetto Paperella).
class _Avatar extends StatelessWidget {
  const _Avatar(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 16,
      backgroundColor: Colori.fondoSelezione,
      child: Text(
        testo.characters.take(1).toString().toUpperCase(),
        style: stile(peso: 700, colore: Colori.accentoScuro),
      ),
    ),
  );
}

class _Beneficiario extends StatelessWidget {
  const _Beneficiario({
    required this.testo,
    required this.ricorrente,
    this.trasferimento = false,
    this.banca = false,
  });

  final String testo;
  final bool ricorrente;

  /// Trasferimento tra due conti: un'icona lo distingue da una spesa.
  final bool trasferimento;

  /// Confermata dalla banca: scaricata o abbinata a un movimento della banca.
  final bool banca;

  @override
  Widget build(BuildContext context) {
    final nome = Text(testo, style: stile(peso: 500));
    if (!ricorrente && !trasferimento && !banca) return nome;
    return Row(
      children: [
        if (trasferimento) ...[
          Tooltip(
            message: context.l.trasferimentoTooltip,
            child: Icon(
              Icons.swap_horiz,
              key: Key('icona-trasferimento'),
              size: 16,
              color: Colori.testoTenue,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(child: nome),
        if (ricorrente) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: context.l.inseritaDaRicorrente,
            child: Icon(Icons.repeat, size: 14, color: Colori.testoTenue),
          ),
        ],
        if (banca) ...[
          const SizedBox(width: 6),
          Tooltip(
            message: context.l.confermataDallaBanca,
            child: Icon(
              Icons.account_balance,
              key: Key('icona-banca'),
              size: 14,
              color: Colori.testoTenue,
            ),
          ),
        ],
      ],
    );
  }
}

/// Categoria di una riga; per un'uscita senza categoria ha un'icona di
/// avviso e una lettura a voce che lo dice.
class _Categoria extends StatelessWidget {
  const _Categoria({required this.testo, required this.senza});

  final String testo;
  final bool senza;

  @override
  Widget build(BuildContext context) {
    if (!senza) return Text(testo);
    return Semantics(
      label: context.l.uscitaSenzaCategoria,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: Colori.attenzione),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              testo,
              style: stile(peso: 600, colore: Colori.attenzione),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Le parti di una transazione divisa, sotto la sua riga: categoria e
/// importo, con il segno rispetto al totale.
class _PartiRiga extends StatelessWidget {
  const _PartiRiga(this.riga);

  final RigaRegistro riga;

  @override
  Widget build(BuildContext context) {
    final segno = riga.transazione.importo < 0 ? -1 : 1;
    final tenue = stile(dimensione: 12, colore: Colori.testoTenue, cifre: true);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final v in riga.voci)
          Text(
            '${riga.nomiParti[v.categoriaId] ?? context.l.senzaCategoria} · '
            '${formattaImporto(segno * v.importo, conValuta: true)}',
            style: tenue,
          ),
      ],
    );
  }
}
