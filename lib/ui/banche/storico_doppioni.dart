part of 'schermata_banche.dart';

/// Accesso allo storico dei movimenti scaricati, con il conteggio per esito.
class _Storico extends StatelessWidget {
  const _Storico();

  @override
  Widget build(BuildContext context) {
    return Osserva<Map<EsitoBanca, int>>(
      carica: (db) async {
        final conta = <EsitoBanca, int>{};
        for (final s in await db.select(db.storicoBanca).get()) {
          conta[s.esito] = (conta[s.esito] ?? 0) + 1;
        }
        return conta;
      },
      builder: (context, conta) {
        final totale = conta.values.fold(0, (a, b) => a + b);
        int n(EsitoBanca e) => conta[e] ?? 0;
        final parti = [
          if (n(EsitoBanca.abbinataManuale) > 0)
            'abbinati a mano: ${n(EsitoBanca.abbinataManuale)}',
          if (n(EsitoBanca.abbinataRicorrente) > 0)
            'a ricorrenti: ${n(EsitoBanca.abbinataRicorrente)}',
          if (n(EsitoBanca.nuova) > 0) 'nuovi: ${n(EsitoBanca.nuova)}',
          if (n(EsitoBanca.daAbbinare) > 0)
            'da abbinare: ${n(EsitoBanca.daAbbinare)}',
          if (n(EsitoBanca.ignorato) > 0) 'ignorati: ${n(EsitoBanca.ignorato)}',
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Movimenti scaricati',
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 4),
            Text(
              totale == 0
                  ? 'Qui vedrai ogni movimento arrivato dalle banche e dove è '
                        'finito.'
                  : '$totale movimenti${parti.isEmpty ? '' : ' (${parti.join(', ')})'}.',
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('apri-storico'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SchermataMovimentiScaricati(),
                ),
              ),
              icon: const Icon(Icons.receipt_long, size: 18),
              label: const Text('Vedi i movimenti scaricati'),
            ),
          ],
        );
      },
    );
  }
}

/// Pulizia una tantum: doppioni nati prima dell'abbinamento automatico.
class _Doppioni extends StatelessWidget {
  const _Doppioni();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Doppioni già importati',
          style: stile(dimensione: 18, peso: 700, titolo: true),
        ),
        const SizedBox(height: 4),
        Text(
          'Cerca i movimenti della banca che hanno già una spesa scritta a '
          'mano (stesso conto e importo, al massimo $giorniAbbinamento '
          'giorni di distanza) e unisce le coppie che scegli. Resta la spesa '
          'scritta a mano, con categoria e note.',
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () => _mostraDoppioni(context),
            child: const Text('Cerca doppioni'),
          ),
        ),
      ],
    );
  }
}

Future<void> _mostraDoppioni(BuildContext context) async {
  final db = StatoApp.leggi(context).db;
  final coppie = await db.doppioniImportati();
  final conti = {for (final c in await db.select(db.conti).get()) c.id: c};
  if (!context.mounted) return;
  final messaggi = ScaffoldMessenger.maybeOf(context);
  if (coppie.isEmpty) {
    messaggi?.showSnackBar(
      const SnackBar(content: Text('Nessun doppione trovato.')),
    );
    return;
  }
  final scelte = {for (final c in coppie) c.banca.id};
  final esito = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, aggiorna) => AlertDialog(
        title: Text('Doppioni trovati: ${coppie.length}'),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Per ogni coppia scelta resta la spesa scritta a mano, '
                'confermata dalla banca; la copia arrivata dalla banca si '
                'elimina. Subito dopo puoi annullare con «Annulla modifica» '
                'o Ctrl+Z.',
                style: stile(dimensione: 13, colore: Colori.testoTenue),
              ),
              if (coppie.length > DatabaseDuckySaving.maxCoppieUnite)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Si uniscono al massimo '
                    '${DatabaseDuckySaving.maxCoppieUnite} coppie per volta: '
                    'ripeti la ricerca per le altre.',
                    style: stile(dimensione: 13),
                  ),
                ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in coppie)
                      CheckboxListTile(
                        key: Key('doppione-${c.banca.id}'),
                        contentPadding: EdgeInsets.zero,
                        value: scelte.contains(c.banca.id),
                        onChanged: (v) => aggiorna(
                          () => v ?? false
                              ? scelte.add(c.banca.id)
                              : scelte.remove(c.banca.id),
                        ),
                        title: Text(
                          '${formattaImporto(c.manuale.importo, conValuta: true)}'
                          ' · ${conti[c.manuale.contoId]?.nome ?? '?'}',
                          style: stile(cifre: true, peso: 600),
                        ),
                        subtitle: Text(
                          'A mano: ${dataCompleta(c.manuale.data)} · '
                          '${c.manuale.beneficiario ?? '—'}\n'
                          'Banca: ${dataCompleta(c.banca.data)} · '
                          '${c.banca.beneficiario ?? c.banca.nota ?? '—'}',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: scelte.isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: Text('Unisci ${scelte.length}'),
          ),
        ],
      ),
    ),
  );
  if (esito != true) return;
  await db.unisciDoppioni([
    for (final c in coppie)
      if (scelte.contains(c.banca.id))
        (banca: c.banca.id, manuale: c.manuale.id),
  ]);
}

/// Chiede da quando importare i movimenti di [c]: "Tutto" (`data` nulla) o
/// "Da una data". `null` se si annulla.
Future<({DateTime? data})?> scegliDataInizio(
  BuildContext context,
  CollegamentoBanca c,
) {
  final oggi = DateTime.now();
  var tutto = c.inizioScelto && c.dataInizio == null;
  var data = c.dataInizio ?? DateTime(oggi.year, oggi.month, 1);
  return showDialog<({DateTime? data})>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, aggiorna) => AlertDialog(
        title: const Text('Da quando importare?'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${c.banca} · ${c.descrizione}. Scegli una data se il '
                'periodo prima è già registrato a mano: quei movimenti non '
                'entrano.',
                style: stile(dimensione: 13, colore: Colori.testoTenue),
              ),
              const SizedBox(height: 8),
              RadioGroup<bool>(
                groupValue: tutto,
                onChanged: (v) => aggiorna(() => tutto = v ?? false),
                child: Column(
                  children: [
                    const RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text('Tutto'),
                      subtitle: Text(
                        'Quello che dà la banca: la prima volta gli ultimi '
                        '$giorniPrimoScarico giorni',
                      ),
                    ),
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text('Dal ${dataCompleta(data)}'),
                      secondary: TextButton(
                        key: const Key('scegli-data-inizio'),
                        onPressed: () async {
                          final scelta = await showDatePicker(
                            context: context,
                            initialDate: data,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(oggi.year + 1),
                          );
                          if (scelta != null) {
                            aggiorna(() {
                              data = scelta;
                              tutto = false;
                            });
                          }
                        },
                        child: const Text('Cambia data'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, (data: tutto ? null : data)),
            child: const Text('Conferma'),
          ),
        ],
      ),
    ),
  );
}
