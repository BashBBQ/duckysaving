// SPDX-License-Identifier: GPL-3.0-or-later
part of 'report_mensili.dart';

/// Scheda "Previsione": quanto ci sarà nei conti a fine mese e nei mesi
/// dopo, da ciò che è già programmato (DECISIONI.md, voce 81). Parte sempre
/// da oggi: mese, periodo e filtri del Report qui non contano.
class ReportPrevisione extends StatefulWidget {
  const ReportPrevisione({super.key, required this.telefono, this.oggi});

  final bool telefono;

  /// Solo per i test; di norma adesso.
  final DateTime? oggi;

  @override
  State<ReportPrevisione> createState() => _ReportPrevisioneState();
}

class _ReportPrevisioneState extends State<ReportPrevisione> {
  int _quantiMesi = 6;

  /// Mese scelto nel grafico; all'inizio quello in corso.
  int _scelto = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            _titolo(l.prevTitolo, widget.telefono),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<int>(
                key: const Key('mesi-previsione'),
                initialValue: _quantiMesi,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.prevMesi),
                items: [
                  for (final (n, nome) in [
                    (3, l.prevTreMesi),
                    (6, l.prevSeiMesi),
                    (12, l.prevDodiciMesi),
                  ])
                    DropdownMenuItem(value: n, child: Text(nome)),
                ],
                onChanged: (n) {
                  if (n != null) setState(() => _quantiMesi = n);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Osserva<PrevisioneSaldo>(
          chiave: _quantiMesi,
          carica: (db) =>
              db.previsioneSaldo(quantiMesi: _quantiMesi, oggi: widget.oggi),
          builder: (context, p) => p.conti.isEmpty
              ? Text(l.prevNessunConto, style: stile(colore: Colori.testoTenue))
              : _contenuto(context, p),
        ),
      ],
    );
  }

  Widget _contenuto(BuildContext context, PrevisioneSaldo p) {
    final l = context.l;
    final telefono = widget.telefono;
    final scelto = _scelto.clamp(0, p.mesi.length - 1);
    final mese = p.mesi[scelto];
    final spazio = SizedBox(height: telefono ? 16 : 24);
    final note = [
      if (p.stimate.isNotEmpty) l.prevStimate(p.stimate.join(', ')),
      if (p.senzaImporto.isNotEmpty)
        l.prevSenzaImporto(p.senzaImporto.join(', ')),
      if (p.conti.any((c) => !c.conto.avvisa)) l.prevCarte,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 40,
          runSpacing: 12,
          children: [
            NumeroReport(
              importo: euro(p.saldoOggi),
              etichetta: l.prevOggi,
              colore: p.saldoOggi < 0 ? Colori.avviso : null,
              telefono: telefono,
            ),
            NumeroReport(
              key: const Key('saldo-previsto'),
              importo: euro(mese.saldo),
              etichetta: l.prevFineDi(mese.mese.nome),
              colore: mese.saldo < 0 ? Colori.avviso : null,
              telefono: telefono,
            ),
          ],
        ),
        for (final c in p.sottoZero) ...[
          const SizedBox(height: 12),
          _ContoSottoZero(c, onTap: () => _mostraVoci(context, c)),
        ],
        spazio,
        SezioneReport(
          titolo: l.prevGrafico,
          spiegazione: l.prevGraficoSpiega,
          telefono: telefono,
          child: _GraficoMesi(
            mesi: [for (final m in p.mesi) m.mese],
            scelto: scelto,
            onScelto: (i) => setState(() => _scelto = i),
            descrizione: l.prevGraficoDescrizione,
            dallInizio: true,
            pittore: (area) =>
                _PittorePrevisione(mesi: p.mesi, scelto: scelto, area: area),
          ),
        ),
        spazio,
        SezioneReport(
          titolo: l.prevPerConto,
          spiegazione: l.prevPerContoSpiega(mese.mese.nome),
          telefono: telefono,
          child: Column(
            children: [
              for (final c in p.conti)
                _RigaPrevisione(
                  titolo: c.conto.nome,
                  dettaglio: l.prevMinimo(
                    euro(c.minimo),
                    dataCompleta(c.giornoMinimo),
                  ),
                  importo: c.fineMese[scelto],
                  avviso: c.sottoZeroDal != null,
                  onTap: () => _mostraVoci(context, c),
                ),
            ],
          ),
        ),
        spazio,
        SezioneReport(
          titolo: l.prevMeseXMese,
          spiegazione: l.prevMeseXMeseSpiega,
          telefono: telefono,
          child: Column(
            children: [
              for (final m in p.mesi)
                _RigaPrevisione(
                  titolo: titoloMese(m.mese),
                  dettaglio: '${conSegno(m.entrate)}  ${conSegno(m.uscite)}',
                  importo: m.saldo,
                ),
            ],
          ),
        ),
        for (final n in note) ...[
          const SizedBox(height: 12),
          Text(n, style: stile(dimensione: 13, colore: Colori.testoTenue)),
        ],
      ],
    );
  }
}

/// Riga con titolo, dettaglio e importo a destra.
class _RigaPrevisione extends StatelessWidget {
  const _RigaPrevisione({
    required this.titolo,
    required this.dettaglio,
    required this.importo,
    this.avviso = false,
    this.onTap,
  });

  final String titolo;
  final String dettaglio;
  final int importo;
  final bool avviso;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final riga = _riga();
    return onTap == null ? riga : InkWell(onTap: onTap, child: riga);
  }

  Widget _riga() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titolo, style: stile(peso: 500)),
              Text(
                dettaglio,
                style: stile(
                  dimensione: 12,
                  cifre: true,
                  colore: avviso ? Colori.avviso : Colori.testoTenue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          euro(importo),
          style: stile(
            peso: 600,
            cifre: true,
            colore: importo < 0 ? Colori.avviso : Colori.testo,
          ),
        ),
        if (onTap != null)
          Icon(Icons.chevron_right, size: 18, color: Colori.testoTenue),
      ],
    ),
  );
}

/// Il conto [previsione] va sotto zero: quando e fin dove arriva.
class _ContoSottoZero extends StatelessWidget {
  const _ContoSottoZero(this.previsione, {required this.onTap});

  final PrevisioneConto previsione;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = previsione;
    final l = context.l;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.errore.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(Colori.raggio + 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              Icon(Icons.trending_down, size: 20, color: Colori.errore),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.giaSottoZero
                          ? l.prevContoGiaSottoZero(p.conto.nome)
                          : l.prevContoSottoZero(
                              p.conto.nome,
                              dataCompleta(p.sottoZeroDal!),
                            ),
                      style: stile(peso: 600, colore: Colori.errore),
                    ),
                    Text(
                      l.prevArrivaA(
                        euro(p.minimo),
                        dataCompleta(p.giornoMinimo),
                      ),
                      style: stile(dimensione: 12, colore: Colori.testoTenue),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: Colori.testoTenue),
            ],
          ),
        ),
      ),
    );
  }
}

/// I movimenti contati nella previsione del conto [p], ognuno con il saldo
/// che lascia: da dove viene la cifra.
Future<void> _mostraVoci(BuildContext context, PrevisioneConto p) =>
    showDialog<void>(
      context: context,
      builder: (contesto) => AlertDialog(
        title: Text(
          contesto.l.prevVociTitolo(p.conto.nome),
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
        content: SizedBox(width: 560, child: _VociPreviste(p)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contesto).pop(),
            child: Text(contesto.l.chiudi),
          ),
        ],
      ),
    );

class _VociPreviste extends StatelessWidget {
  const _VociPreviste(this.previsione);

  final PrevisioneConto previsione;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final voci = previsione.voci;
    // Il minimo è a fine giornata: lo segna l'ultima voce di quel giorno.
    final minimo = voci.lastIndexWhere(
      (v) => v.giorno == previsione.giornoMinimo,
    );
    return ListView.builder(
      key: const Key('voci-previsione'),
      shrinkWrap: true,
      itemCount: voci.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return _riga(
            titolo: l.prevVociSaldoOggi,
            dettaglio: voci.isEmpty ? l.prevVociNessuna : null,
            saldo: previsione.conto.saldo,
          );
        }
        final v = voci[i - 1];
        final m = v.movimento;
        return _riga(
          titolo: _nome(l, m),
          dettaglio: [
            dataCompleta(v.giorno),
            switch (m.origine) {
              OriginePrevista.registro => l.prevVoceRegistro,
              OriginePrevista.daConfermare => l.ricDaConfermareMinuscolo,
              OriginePrevista.ricorrente => l.prevVoceRicorrente,
            },
            if (v.inRitardo) l.prevVoceInRitardo(dataCompleta(m.data)),
            if (m.stimato) l.prevVoceStimata,
          ].join(' · '),
          importo: m.importo,
          saldo: v.saldo,
          evidenzia: i - 1 == minimo,
        );
      },
    );
  }

  String _nome(AppLocalizations l, MovimentoPrevisto m) {
    if (!m.trasferimento) return m.nome ?? l.bnVoceSenzaNome;
    final conto = m.altroConto;
    if (conto == null) return l.tipoTrasferimento;
    return m.importo < 0 ? l.trasferimentoA(conto) : l.trasferimentoDa(conto);
  }

  Widget _riga({
    required String titolo,
    required String? dettaglio,
    required int saldo,
    int? importo,
    bool evidenzia = false,
  }) => Container(
    color: evidenzia ? Colori.errore.withValues(alpha: 0.08) : null,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titolo, style: stile(peso: 500)),
              if (dettaglio != null)
                Text(
                  dettaglio,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (importo != null)
              Text(conSegno(importo), style: stile(peso: 600, cifre: true)),
            Text(
              euro(saldo),
              style: stile(
                dimensione: importo == null ? 14 : 12,
                peso: importo == null ? 600 : 400,
                cifre: true,
                colore: saldo < 0 ? Colori.avviso : Colori.testoTenue,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _PittorePrevisione extends CustomPainter {
  _PittorePrevisione({
    required this.mesi,
    required this.scelto,
    required this.area,
  });

  final List<PrevisioneMese> mesi;
  final int scelto;
  final Rect Function(Size) area;

  @override
  void paint(Canvas canvas, Size size) {
    final a = area(size);
    var minimo = 0;
    var massimo = 0;
    for (final m in mesi) {
      minimo = math.min(minimo, m.saldo);
      massimo = math.max(massimo, m.saldo);
    }
    final scala = _Scala(minimo, massimo);
    _disegnaAssi(canvas, a, scala, [for (final m in mesi) m.mese], scelto);
    final colonna = a.width / mesi.length;
    final larghezza = math.min(colonna * 0.55, 48.0);
    final zero = scala.y(0, a);
    for (final (i, m) in mesi.indexed) {
      final x = a.left + colonna * (i + 0.5) - larghezza / 2;
      final y = scala.y(m.saldo, a);
      final barra = Rect.fromLTRB(
        x,
        math.min(y, zero),
        x + larghezza,
        math.max(y, zero),
      );
      canvas.drawRect(
        barra,
        Paint()
          ..color = (m.saldo < 0 ? Colori.debiti : Colori.attivita).withValues(
            alpha: i == scelto ? 1.0 : 0.75,
          ),
      );
      if (i == scelto) {
        canvas.drawRect(
          barra,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colori.testo
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PittorePrevisione vecchio) =>
      vecchio.mesi != mesi || vecchio.scelto != scelto;
}

/// La previsione in una schermata a sé, con il tasto indietro: sul telefono
/// ci porta l'avviso del Budget.
class SchermataPrevisione extends StatelessWidget {
  const SchermataPrevisione({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        context.l.rpSchedaPrevisione,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: const [ReportPrevisione(telefono: true)],
    ),
  );
}
