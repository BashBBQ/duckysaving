part of 'schermata_banche.dart';

class _DatiCollegamenti {
  const _DatiCollegamenti(
    this.collegamenti,
    this.conti,
    this.saldiApp,
    this.saldiBanca,
    this.inAttesa,
    this.sessioni,
    this.daRinnovare,
    this.accantonati,
    this.sospesi,
    this.nonInEuro,
    this.erroriScarico,
  );
  final Map<String, List<MovimentoSospeso>> sospesi;

  /// Per ogni collegamento: movimenti non in euro dell'ultimo aggiornamento.
  final Map<String, int> nonInEuro;

  /// Per ogni collegamento: perché l'ultimo aggiornamento non è riuscito
  /// (non per il consenso); `null` se è andato bene.
  final Map<String, String?> erroriScarico;
  final Map<String, List<String>> accantonati;
  final Map<String, List<MovimentoInAttesa>> inAttesa;

  /// Per ogni collegamento: la sessione è salvata su questo dispositivo.
  final Map<String, bool> sessioni;

  /// Per ogni collegamento: l'ultimo aggiornamento ha trovato il consenso
  /// scaduto o revocato.
  final Map<String, bool> daRinnovare;
  final List<CollegamentoBanca> collegamenti;
  final Map<String, Conto> conti;
  final Map<String, int> saldiApp;
  final Map<String, SaldiBanca?> saldiBanca;
}

class _RigaCollegamento extends StatelessWidget {
  const _RigaCollegamento({
    super.key,
    required this.posizione,
    required this.confronto,
    required this.sospesi,
    required this.collegamento,
    required this.nomeConto,
    required this.sessionePresente,
    required this.consensoRifiutato,
    required this.nonInEuro,
    required this.erroreScarico,
    required this.aggiorna,
    required this.rinnova,
    required this.scollega,
    required this.cambiaInizio,
    required this.cambiaConto,
    required this.cambiaAccantonati,
  });

  /// Posizione nell'elenco, per trascinare la riga con la maniglia.
  final int posizione;
  final VoidCallback cambiaInizio;
  final VoidCallback cambiaConto;
  final VoidCallback cambiaAccantonati;
  final List<String> confronto;
  final List<String> sospesi;
  final CollegamentoBanca collegamento;
  final String nomeConto;
  final bool sessionePresente;
  final bool consensoRifiutato;
  final int nonInEuro;
  final String? erroreScarico;
  final VoidCallback aggiorna;
  final VoidCallback rinnova;
  final VoidCallback scollega;

  @override
  Widget build(BuildContext context) {
    final c = collegamento;
    final restano = c.scadenzaConsenso.difference(DateTime.now());
    final consenso = statoConsenso(c.scadenzaConsenso, DateTime.now());
    final scaduto = consenso == StatoConsenso.scaduto;
    final presto = consenso == StatoConsenso.inScadenza;
    // Senza la sessione salvata qui lo scarico non parte: serve rinnovare.
    final manca = !sessionePresente && !scaduto;
    // La banca ha risposto che il consenso non vale più (ultimo aggiornamento).
    final rifiutato = consensoRifiutato && !scaduto && !manca;
    final stato = scaduto
        ? 'Consenso scaduto'
        : presto
        ? 'Il consenso scade fra ${restano.inDays} giorni'
        : 'Consenso fino al ${dataCompleta(c.scadenzaConsenso)}';
    final ultimo = c.ultimoScarico == null
        ? 'mai scaricato'
        : 'ultimo scarico ${dataCompleta(c.ultimoScarico!)}';
    final partenza = !c.inizioScelto
        ? ''
        : c.dataInizio == null
        ? '; importa tutto'
        : '; importa dal ${dataCompleta(c.dataInizio!)}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ReorderableDragStartListener(
        index: posizione,
        child: const MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Tooltip(
            message: 'Trascina per riordinare',
            child: Icon(Icons.drag_indicator),
          ),
        ),
      ),
      title: Text('${c.banca} · ${c.descrizione} → $nomeConto'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$stato; $ultimo$partenza',
            style: stile(
              dimensione: 13,
              colore: scaduto || presto ? Colori.errore : Colori.testoTenue,
            ),
          ),
          if (scaduto)
            Text(
              'Da rinnovare: il consenso è scaduto il '
              '${dataCompleta(c.scadenzaConsenso)}',
              style: stile(dimensione: 13, colore: Colori.errore),
            ),
          if (manca)
            Text(
              'Da rinnovare: manca la sessione su questo dispositivo',
              style: stile(dimensione: 13, colore: Colori.errore),
            ),
          if (rifiutato)
            Text(
              'Da rinnovare: la banca ha detto che il consenso non è più valido',
              style: stile(dimensione: 13, colore: Colori.errore),
            ),
          if (erroreScarico != null && !scaduto && !manca && !rifiutato)
            Text(
              'Ultimo aggiornamento non riuscito (il consenso è valido): '
              '$erroreScarico',
              style: stile(dimensione: 13, colore: Colori.errore),
            ),
          if (nonInEuro > 0)
            Text(
              nonInEuro == 1
                  ? '1 movimento non in euro non importato (il conto è '
                        'aggiornato)'
                  : '$nonInEuro movimenti non in euro non importati (il conto '
                        'è aggiornato)',
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
          for (final riga in [...confronto, ...sospesi])
            Text(
              riga,
              style: stile(dimensione: 13, colore: coloreRigaConfronto(riga)),
            ),
        ],
      ),
      trailing: Wrap(
        spacing: 4,
        children: [
          if (scaduto || presto || manca || rifiutato)
            TextButton(onPressed: rinnova, child: const Text('Rinnova'))
          else
            TextButton(onPressed: aggiorna, child: const Text('Aggiorna')),
          PopupMenuButton<String>(
            tooltip: 'Altro',
            onSelected: (v) => switch (v) {
              'rinnova' => rinnova(),
              'inizio' => cambiaInizio(),
              'conto' => cambiaConto(),
              'accantonati' => cambiaAccantonati(),
              _ => scollega(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'conto',
                child: Text('Cambia conto dell\'app…'),
              ),
              PopupMenuItem(
                value: 'accantonati',
                child: Text('Conti di accantonamento…'),
              ),
              PopupMenuItem(value: 'inizio', child: Text('Data di partenza…')),
              PopupMenuItem(
                value: 'rinnova',
                child: Text('Rinnova il consenso'),
              ),
              PopupMenuItem(value: 'scollega', child: Text('Scollega')),
            ],
          ),
        ],
      ),
    );
  }
}
