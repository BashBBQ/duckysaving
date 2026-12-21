// SPDX-License-Identifier: GPL-3.0-or-later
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
        final l = context.l;
        int n(EsitoBanca e) => conta[e] ?? 0;
        final parti = [
          if (n(EsitoBanca.abbinataManuale) > 0)
            l.bnParteManuali(n(EsitoBanca.abbinataManuale)),
          if (n(EsitoBanca.abbinataRicorrente) > 0)
            l.bnParteRicorrenti(n(EsitoBanca.abbinataRicorrente)),
          if (n(EsitoBanca.nuova) > 0) l.bnParteNuovi(n(EsitoBanca.nuova)),
          if (n(EsitoBanca.daAbbinare) > 0)
            l.bnParteDaAbbinare(n(EsitoBanca.daAbbinare)),
          if (n(EsitoBanca.ignorato) > 0)
            l.bnParteIgnorati(n(EsitoBanca.ignorato)),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.bnMovimentiScaricati,
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 4),
            Text(
              totale == 0
                  ? l.bnStoricoVuoto
                  : l.bnStoricoTotale(
                      totale,
                      parti.isEmpty ? '' : ' (${parti.join(', ')})',
                    ),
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
              label: Text(l.bnVediMovimenti),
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
          context.l.bnDoppioniTitolo,
          style: stile(dimensione: 18, peso: 700, titolo: true),
        ),
        const SizedBox(height: 4),
        Text(
          context.l.bnDoppioniSpiega(giorniAbbinamento),
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () => _mostraDoppioni(context),
            child: Text(context.l.bnCercaDoppioni),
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
    messaggi?.showSnackBar(SnackBar(content: Text(context.l.bnNessunDoppione)));
    return;
  }
  final scelte = {for (final c in coppie) c.banca.id};
  final esito = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, aggiorna) => AlertDialog(
        title: Text(context.l.bnDoppioniTrovati(coppie.length)),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l.bnDoppioniDialogoSpiega,
                style: stile(dimensione: 13, colore: Colori.testoTenue),
              ),
              if (coppie.length > DatabaseDuckySaving.maxCoppieUnite)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.l.bnDoppioniMassimo(
                      DatabaseDuckySaving.maxCoppieUnite,
                    ),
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
                          context.l.bnDoppioneRiga(
                            dataCompleta(c.manuale.data),
                            c.manuale.beneficiario ?? '—',
                            dataCompleta(c.banca.data),
                            c.banca.beneficiario ?? c.banca.nota ?? '—',
                          ),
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
            child: Text(context.l.annulla),
          ),
          FilledButton(
            onPressed: scelte.isEmpty
                ? null
                : () => Navigator.pop(context, true),
            child: Text(context.l.bnUnisci(scelte.length)),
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
        title: Text(context.l.bnDaQuandoImportare),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l.bnDaQuandoSpiega(c.banca, c.descrizione),
                style: stile(dimensione: 13, colore: Colori.testoTenue),
              ),
              const SizedBox(height: 8),
              RadioGroup<bool>(
                groupValue: tutto,
                onChanged: (v) => aggiorna(() => tutto = v ?? false),
                child: Column(
                  children: [
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text(context.l.bnTutto),
                      subtitle: Text(
                        context.l.bnTuttoSpiega(giorniPrimoScarico),
                      ),
                    ),
                    RadioListTile<bool>(
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text(context.l.bnDalData(dataCompleta(data))),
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
                        child: Text(context.l.bnCambiaData),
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
            child: Text(context.l.annulla),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, (data: tutto ? null : data)),
            child: Text(context.l.bnConferma),
          ),
        ],
      ),
    ),
  );
}
