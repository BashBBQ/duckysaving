part of 'report_mensili.dart';

/// Quanti beneficiari si mostrano prima di "Mostra tutti".
const _primiBeneficiari = 20;

/// Spesa per beneficiario nel periodo; toccando un beneficiario si vedono le
/// sue transazioni.
class ReportBeneficiari extends StatefulWidget {
  const ReportBeneficiari({
    super.key,
    required this.inizio,
    required this.fine,
    required this.telefono,
  });

  final Mese inizio;
  final Mese fine;
  final bool telefono;

  @override
  State<ReportBeneficiari> createState() => _ReportBeneficiariState();
}

class _ReportBeneficiariState extends State<ReportBeneficiari> {
  bool _tutti = false;

  @override
  Widget build(BuildContext context) {
    final periodo = titoloPeriodo(widget.inizio, widget.fine).toLowerCase();
    final filtro = StatoApp.di(context).filtroReport;
    return Osserva<DatiBeneficiari>(
      chiave: (widget.inizio, widget.fine, filtro),
      carica: (db) =>
          db.beneficiariPeriodo(widget.inizio, widget.fine, filtro: filtro),
      builder: (context, dati) {
        final voci = dati.voci;
        final mostrate = _tutti ? voci : voci.take(_primiBeneficiari).toList();
        final massimo = voci.isEmpty ? 0 : voci.first.uscite;
        final totale = dati.totale;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titolo('A chi vanno i soldi', widget.telefono),
            const SizedBox(height: 12),
            Wrap(
              spacing: 40,
              runSpacing: 12,
              children: [
                NumeroReport(
                  importo: euro(totale),
                  etichetta: 'spesi in $periodo',
                  telefono: widget.telefono,
                ),
                NumeroReport(
                  importo: '${voci.length}',
                  etichetta: voci.length == 1 ? 'beneficiario' : 'beneficiari',
                  telefono: widget.telefono,
                ),
                if (voci.length > 5)
                  NumeroReport(
                    importo: percentuale(
                      _millesimi(
                        voci.take(5).fold(0, (s, v) => s + v.uscite),
                        totale,
                      ),
                    ),
                    etichetta: 'della spesa va ai primi cinque',
                    telefono: widget.telefono,
                  ),
              ],
            ),
            SizedBox(height: widget.telefono ? 16 : 24),
            SezioneReport(
              titolo: 'Spesa per beneficiario',
              spiegazione: 'Dal beneficiario a cui va di più. Conta la spesa meno i rimborsi; i trasferimenti verso i conti fuori budget compaiono come "Trasferimento a …". Tocca un beneficiario per vederne le transazioni.',
              telefono: widget.telefono,
              child: voci.isEmpty
                  ? _vuoto()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, v) in mostrate.indexed)
                          _RigaBeneficiario(
                            posizione: i + 1,
                            voce: v,
                            massimo: massimo,
                            millesimi: _millesimi(v.uscite, totale),
                            onTap: () => _mostraTransazioni(
                              context,
                              v,
                              dati.righe[v.chiave] ?? const [],
                              periodo,
                              filtro,
                            ),
                          ),
                        if (voci.length > _primiBeneficiari) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => setState(() => _tutti = !_tutti),
                              child: Text(
                                _tutti
                                    ? 'Mostra solo i primi $_primiBeneficiari'
                                    : 'Mostra tutti i ${voci.length} beneficiari',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

int _millesimi(int importo, int su) =>
    su <= 0 ? 0 : (importo * 1000 + su ~/ 2) ~/ su;

class _RigaBeneficiario extends StatelessWidget {
  const _RigaBeneficiario({
    required this.posizione,
    required this.voce,
    required this.massimo,
    required this.millesimi,
    required this.onTap,
  });

  final int posizione;
  final SpesaBeneficiario voce;
  final int massimo;
  final int millesimi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '$posizione',
                    style: stile(colore: Colori.testoTenue, cifre: true),
                  ),
                ),
                Expanded(
                  child: Text(
                    voce.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: stile(peso: 500),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  percentuale(millesimi),
                  style: stile(
                    dimensione: 12,
                    colore: Colori.testoTenue,
                    cifre: true,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 104,
                  child: Text(
                    euro(voce.uscite),
                    textAlign: TextAlign.right,
                    style: stile(peso: 600, cifre: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const ColoredBox(color: Colori.bordoLeggero),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: massimo == 0
                            ? 0
                            : (voce.uscite / massimo).clamp(0.0, 1.0),
                        child: const ColoredBox(color: Colori.accento),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _mostraTransazioni(
  BuildContext context,
  SpesaBeneficiario voce,
  List<RigaRegistro> righe,
  String periodo,
  FiltroReport filtro,
) {
  var elenco = List.of(righe);
  var ordine = const OrdineSpese();
  return showDialog<void>(
    context: context,
    builder: (contesto) => StatefulBuilder(
      builder: (contesto, aggiorna) => AlertDialog(
        title: Text(
          voce.nome,
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntestazioneOrdineSpese(
                ordine: ordine,
                onCambia: (o) => aggiorna(() => ordine = o),
              ),
              Flexible(
                child: Builder(
                  builder: (_) {
                    final ordinate = ordine.ordina(elenco);
                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: ordinate.length,
                      itemBuilder: (_, i) {
                        final r = ordinate[i];
                        return RigaSpesa(
                          riga: r,
                          conCategoria: true,
                          onTap: r.transazione.saldoIniziale
                              ? null
                              : () async {
                                  await apriNuovaTransazione(
                                    contesto,
                                    esistente: r.transazione,
                                  );
                                  if (!contesto.mounted) return;
                                  final db = StatoApp.leggi(contesto).db;
                                  var nuova = await rigaAggiornata(db, r);
                                  // Di una divisa conta ancora solo ciò che
                                  // passa i filtri.
                                  if (nuova != null && nuova.divisa) {
                                    nuova = db.rigaDelBeneficiario(
                                      nuova,
                                      filtro,
                                    );
                                  }
                                  if (!contesto.mounted) return;
                                  aggiorna(() {
                                    final k = elenco.indexOf(r);
                                    if (k < 0) return;
                                    if (nuova == null) {
                                      elenco.removeAt(k);
                                    } else {
                                      elenco[k] = nuova;
                                    }
                                  });
                                },
                        );
                      },
                    );
                  },
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Colori.bordo)),
                ),
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${righe.length == 1 ? '1 transazione' : '${righe.length} transazioni'} in $periodo',
                        style: stile(colore: Colori.testoTenue),
                      ),
                    ),
                    Text(
                      'Speso ${euro(voce.uscite)}',
                      style: stile(peso: 600, cifre: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contesto).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Grafico a colonne mese per mese
