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
      title: const Text('Eliminare la transazione?'),
      content: Text(
        r.trasferimento
            ? 'Il trasferimento viene eliminato da entrambi i conti.'
            : 'La transazione viene eliminata definitivamente.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Elimina'),
        ),
      ],
    ),
  );
  if (conferma ?? false) await db.eliminaTransazione(r.transazione.id);
}

/// Beneficiario, con il simbolo della ripetizione se la transazione è stata
/// inserita da una ricorrenza.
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
          const Tooltip(
            message: 'Trasferimento tra conti: non è né entrata né uscita',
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
          const Tooltip(
            message: 'Inserita da una transazione ricorrente',
            child: Icon(Icons.repeat, size: 14, color: Colori.testoTenue),
          ),
        ],
        if (banca) ...[
          const SizedBox(width: 6),
          const Tooltip(
            message: 'Confermata dalla banca',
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
      label: 'Uscita senza categoria',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 16, color: _avviso),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              testo,
              style: stile(peso: 600, colore: _avviso),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Arancio scuro per segnalare una cosa da sistemare (contrasto ≥ 4,5:1 sul bianco).
const _avviso = Color(0xFF9A4A00);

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
            '${riga.nomiParti[v.categoriaId] ?? 'Senza categoria'} · '
            '${formattaImporto(segno * v.importo, conValuta: true)}',
            style: tenue,
          ),
      ],
    );
  }
}
