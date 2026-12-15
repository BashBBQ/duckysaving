part of 'schermata_banche.dart';

/// Testo della differenza di giorni tra la spesa scritta a mano e il
/// movimento della banca ([giorniTra]).
String testoGiorni(int giorni) {
  if (giorni == 0) return 'stesso giorno della banca';
  final quanti = giorni.abs() == 1 ? '1 giorno' : '${giorni.abs()} giorni';
  return giorni < 0 ? '$quanti prima della banca' : '$quanti dopo la banca';
}

typedef _DatiDaAbbinare = ({
  List<({MovimentoDaAbbinare movimento, List<Transazione> candidate})> righe,
  Map<String, Conto> conti,
  Map<String, String> categorie,
});

/// Movimenti della banca con più transazioni candidate. Per ognuno: il
/// movimento della banca per intero e, sotto, le spese scritte a mano che
/// potrebbero essere lo stesso movimento, con «Abbina a questa»; la più
/// probabile è evidenziata. «Nuovo movimento» lo aggiunge com'è.
class _DaAbbinare extends StatelessWidget {
  const _DaAbbinare();

  @override
  Widget build(BuildContext context) {
    return Osserva<_DatiDaAbbinare>(
      carica: (db) async => (
        righe: await db.daAbbinare(),
        conti: {for (final c in await db.select(db.conti).get()) c.id: c},
        categorie: {
          for (final (g, c) in [
            ...await db.categorieOrdinate(),
            ...await db.categorieOrdinate(nascoste: true),
          ])
            c.id: '${g.nome}: ${c.nome}',
          // Per le transazioni divise, per id della transazione.
          ...await db.nomiDivise(),
        },
      ),
      builder: (context, dati) {
        if (dati.righe.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Da abbinare',
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 4),
            Text(
              'Movimenti della banca con lo stesso importo di più spese già '
              'scritte a mano, a pochi giorni di distanza. Scegli quale spesa '
              'è lo stesso movimento («Abbina a questa»: tiene categoria e '
              'nota) oppure «Nuovo movimento» se non è nessuna; «Ignora» lo '
              'lascia fuori. Finché non scegli, il movimento non entra nel '
              'registro.',
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 8),
            for (final r in dati.righe)
              _SchedaDaAbbinare(
                key: Key('da-abbinare-${r.movimento.id}'),
                movimento: r.movimento,
                candidate: r.candidate,
                conto: dati.conti[r.movimento.contoId],
                categorie: dati.categorie,
              ),
          ],
        );
      },
    );
  }
}

class _SchedaDaAbbinare extends StatelessWidget {
  const _SchedaDaAbbinare({
    super.key,
    required this.movimento,
    required this.candidate,
    required this.conto,
    required this.categorie,
  });

  final MovimentoDaAbbinare movimento;
  final List<Transazione> candidate;
  final Conto? conto;
  final Map<String, String> categorie;

  @override
  Widget build(BuildContext context) {
    final db = StatoApp.leggi(context).db;
    final m = movimento;
    final probabile = candidataPiuProbabile(
      data: m.data,
      testo: '${m.beneficiario ?? ''} ${m.causale ?? ''}',
      candidate: [
        for (final t in candidate)
          (data: t.data, testo: '${t.beneficiario ?? ''} ${t.nota ?? ''}'),
      ],
    );
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'MOVIMENTO DELLA BANCA',
              style: stile(
                dimensione: 11,
                peso: 700,
                colore: Colori.testoTenue,
                spaziatura: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.account_balance, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${dataCompleta(m.data)} · '
                    '${m.beneficiario ?? m.causale ?? 'Senza beneficiario'}',
                    style: stile(peso: 600),
                  ),
                ),
                Text(
                  formattaImporto(m.importo, conValuta: true),
                  style: stile(cifre: true, peso: 700),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Conto: ${conto == null ? '?' : nomeContoBanca(conto!)}',
                    style: tenue,
                  ),
                  if (m.causale != null && m.causale != m.beneficiario)
                    SelectableText(
                      'Testo della banca: ${m.causale}',
                      style: tenue,
                    ),
                ],
              ),
            ),
            const Divider(height: 20),
            Text(
              candidate.isEmpty
                  ? 'Le spese candidate non ci sono più: aggiungilo come '
                        'movimento nuovo.'
                  : candidate.length == 1
                  ? 'È questa spesa già scritta?'
                  : 'È una di queste ${candidate.length} spese già scritte?',
              style: stile(peso: 600),
            ),
            const SizedBox(height: 6),
            for (final (i, t) in candidate.indexed)
              _Candidata(
                key: Key('candidata-${m.id}-${t.id}'),
                transazione: t,
                categoria: categorie[t.id] ?? categorie[t.categoriaId],
                giorni: giorniTra(m.data, t.data),
                probabile: i == probabile && candidate.length > 1,
                abbina: () => db.abbinaMovimento(m.id, t.id),
              ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  candidate.isEmpty ? '' : 'Non è nessuna di queste?',
                  style: tenue,
                ),
                TextButton(
                  key: Key('ignora-${m.id}'),
                  onPressed: () => db.ignoraMovimento(m.id),
                  child: const Text('Ignora'),
                ),
                OutlinedButton.icon(
                  onPressed: () => db.movimentoNuovo(m.id),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuovo movimento'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Una spesa scritta a mano che potrebbe essere il movimento della banca.
class _Candidata extends StatelessWidget {
  const _Candidata({
    super.key,
    required this.transazione,
    required this.categoria,
    required this.giorni,
    required this.probabile,
    required this.abbina,
  });

  final Transazione transazione;
  final String? categoria;
  final int giorni;
  final bool probabile;
  final VoidCallback abbina;

  @override
  Widget build(BuildContext context) {
    final t = transazione;
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    final dettagli = [
      if (t.trasferimentoId != null)
        'Trasferimento'
      else
        categoria ?? 'Senza categoria',
      ?t.nota,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: probabile ? Colori.fondoTotale : null,
        border: Border.all(
          color: probabile ? Colori.accento : Colori.bordo,
          width: probabile ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (probabile)
                  Text(
                    'Più probabile',
                    style: stile(
                      dimensione: 12,
                      peso: 700,
                      colore: Colori.accentoScuro,
                    ),
                  ),
                Text(
                  '${dataCompleta(t.data)} · '
                  '${t.beneficiario ?? 'Senza beneficiario'}',
                  style: stile(peso: 600),
                ),
                Text(dettagli, style: tenue),
                Text(
                  '${formattaImporto(t.importo, conValuta: true)} · '
                  '${testoGiorni(giorni)}',
                  style: stile(dimensione: 13, cifre: true),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          probabile
              ? FilledButton(
                  onPressed: abbina,
                  child: const Text('Abbina a questa'),
                )
              : OutlinedButton(
                  onPressed: abbina,
                  child: const Text('Abbina a questa'),
                ),
        ],
      ),
    );
  }
}
