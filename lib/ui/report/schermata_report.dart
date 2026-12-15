/// Schermata Report: dove vanno le entrate del periodo. In alto entrate,
/// assegnato (o speso) e resto; poi la barra delle entrate divisa per gruppi,
/// il flusso entrate → gruppi → categorie e le schede "voce per voce".
/// Le altre schede (beneficiari, andamento, entrate e uscite, patrimonio)
/// sono in `report_mensili.dart`.
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/mese.dart';
import '../../core/report.dart';
import '../../dati/database.dart';
import '../esporta/esporta.dart';
import '../formati.dart';
import '../selettore_mese.dart';
import '../banche/aggiorna_banche.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'calendario_giorni.dart';
import 'filtri_report.dart';
import 'grafici_report.dart';
import 'immagine_flusso.dart';
import 'report_mensili.dart';

/// Colore del testo per gli importi negativi (come la pastiglia arancione).
const _arancioneTesto = Color(0xFF8F3A0B);

/// "+703,97 €", "−120,00 €", "0,00 €".
String _conSegno(int centesimi) =>
    centesimi > 0 ? '+${euro(centesimi)}' : euro(centesimi);

/// Le schede del Report.
enum SchedaReport {
  doveVanno('Dove vanno i soldi'),
  beneficiari('Beneficiari'),
  andamento('Andamento'),
  entrateUscite('Entrate e uscite'),
  patrimonio('Patrimonio');

  const SchedaReport(this.etichetta);

  final String etichetta;

  /// Le schede che mostrano un mese accanto all'altro, con un periodo
  /// proprio (di norma dodici mesi).
  bool get mensile =>
      this == andamento || this == entrateUscite || this == patrimonio;
}

/// Salva i byte di un file con il nome proposto; vero se salvato.
typedef SalvaFile = Future<bool> Function(Uint8List byte, String nome);

class SchermataReport extends StatefulWidget {
  const SchermataReport({super.key, this.salva = salvaEsportazione});

  /// Come si salva l'esportazione in Excel; nei test si sostituisce.
  final SalvaFile salva;

  @override
  State<SchermataReport> createState() => _SchermataReportState();
}

class _SchermataReportState extends State<SchermataReport> {
  SchedaReport _scheda = SchedaReport.doveVanno;
  PeriodoReport _periodo = PeriodoReport.mese;

  /// Periodo delle schede mese per mese.
  PeriodoReport _periodoMesi = PeriodoReport.dodiciMesi;
  MisuraReport _misura = MisuraReport.assegnato;
  bool _esportazione = false;

  /// Primo mese di "Mesi a scelta"; l'ultimo è il mese mostrato.
  Mese? _inizioScelto;

  /// Cambia a ogni scelta dei mesi, così il menu del periodo si ricostruisce.
  int _sceltePeriodo = 0;

  Mese _inizio(PeriodoReport periodo, Mese fine) =>
      periodo.inizio(fine, inizioScelto: _inizioScelto);

  /// Chiede primo e ultimo mese per "Mesi a scelta". L'ultimo diventa il
  /// mese mostrato, come per gli altri periodi.
  Future<void> _scegliMesi(bool mensile) async {
    final stato = StatoApp.leggi(context);
    final primo = await mostraSceltaMese(
      context,
      iniziale: _inizioScelto ?? stato.mese.indietro(5),
      didascalia: 'Primo mese del periodo',
    );
    if (primo == null || !mounted) return;
    final ultimo = await mostraSceltaMese(
      context,
      iniziale: primo > stato.mese ? primo : stato.mese,
      didascalia: 'Ultimo mese del periodo',
    );
    if (ultimo == null || !mounted) return;
    final (da, a) = primo > ultimo ? (ultimo, primo) : (primo, ultimo);
    setState(() {
      _inizioScelto = da;
      if (mensile) {
        _periodoMesi = PeriodoReport.aScelta;
      } else {
        _periodo = PeriodoReport.aScelta;
      }
    });
    stato.mese = a;
  }

  /// Esporta in Excel transazioni, Budget e "Entrate e uscite" del periodo
  /// scelto nella scheda mostrata.
  Future<void> _esporta() async {
    if (_esportazione) return;
    final stato = StatoApp.leggi(context);
    final messaggi = ScaffoldMessenger.of(context);
    setState(() => _esportazione = true);
    try {
      final byte = await esportaInExcel(
        stato.db,
        mese: stato.mese,
        inizio: _inizio(_scheda.mensile ? _periodoMesi : _periodo, stato.mese),
        filtro: stato.filtroReport,
      );
      final salvato = await widget.salva(
        byte,
        nomeFileEsportato(stato.budget?.nome, stato.mese),
      );
      if (salvato) {
        messaggi.showSnackBar(
          const SnackBar(content: Text('Esportazione in Excel salvata.')),
        );
      }
    } catch (e) {
      messaggi.showSnackBar(
        SnackBar(content: Text('Esportazione non riuscita: $e')),
      );
    } finally {
      if (mounted) setState(() => _esportazione = false);
    }
  }

  Widget get _pulsanteEsporta => IconButton(
    tooltip: 'Esporta in Excel',
    icon: const Icon(Icons.file_download_outlined),
    onPressed: _esportazione ? null : _esporta,
  );

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final fine = stato.mese;
    final filtro = stato.filtroReport;
    final mensile = _scheda.mensile;
    final periodo = mensile ? _periodoMesi : _periodo;
    final inizio = _inizio(periodo, fine);
    final selettore = Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _SelettorePeriodo(
          // Con la chiave il menu torna al periodo di prima se la scelta
          // dei mesi si annulla.
          key: ValueKey((mensile, periodo, _sceltePeriodo)),
          periodo: periodo,
          scelte: PeriodoReport.values,
          onChanged: (p) {
            if (p == PeriodoReport.aScelta) {
              // Ridisegna il menu anche se la scelta si annulla.
              _scegliMesi(mensile).then((_) {
                if (mounted) setState(() => _sceltePeriodo++);
              });
              return;
            }
            setState(() {
              if (mensile) {
                _periodoMesi = p;
              } else {
                _periodo = p;
              }
            });
          },
        ),
        if (periodo == PeriodoReport.aScelta)
          IconButton(
            key: const Key('cambia-mesi'),
            tooltip: 'Cambia i mesi',
            icon: const Icon(Icons.edit_calendar_outlined),
            onPressed: () => _scegliMesi(mensile),
          ),
        if (_scheda == SchedaReport.doveVanno)
          SegmentedButton<MisuraReport>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(44, 44),
              selectedBackgroundColor: const Color(0xFFDCE8FB),
              selectedForegroundColor: Colori.accentoScuro,
            ),
            segments: [
              for (final m in MisuraReport.values)
                ButtonSegment(value: m, label: Text(m.etichetta)),
            ],
            selected: {_misura},
            onSelectionChanged: (s) => setState(() => _misura = s.first),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, vincoli) {
        final telefono = vincoli.maxWidth < 640;
        final contenuto = ListView(
          key: const Key('lista-report'),
          padding: telefono
              ? const EdgeInsets.fromLTRB(16, 8, 16, 24)
              : const EdgeInsets.fromLTRB(32, 24, 32, 32),
          children: [
            if (telefono) ...[
              Center(
                child: SelettoreMese(
                  mese: fine,
                  inizio: inizio,
                  dimensione: 18,
                ),
              ),
              const SizedBox(height: 12),
              selettore,
            ] else
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 16,
                children: [
                  SelettoreMese(mese: fine, inizio: inizio, titoloFisso: true),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: selettore),
                      const SizedBox(width: 8),
                      _pulsanteEsporta,
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 12),
            const BarraFiltri(),
            const NotaFiltri(),
            SizedBox(height: telefono ? 12 : 20),
            _Schede(
              scelta: _scheda,
              onChanged: (s) => setState(() => _scheda = s),
            ),
            SizedBox(height: telefono ? 16 : 24),
            switch (_scheda) {
              SchedaReport.doveVanno => Osserva<DatiReport>(
                chiave: (inizio, fine, filtro),
                carica: (db) => db.reportPeriodo(inizio, fine, filtro: filtro),
                builder: (context, dati) => _ContenutoReport(
                  dati: dati,
                  misura: _misura,
                  telefono: telefono,
                ),
              ),
              SchedaReport.beneficiari => ReportBeneficiari(
                inizio: inizio,
                fine: fine,
                telefono: telefono,
              ),
              _ => Osserva<DatiAndamento>(
                chiave: (inizio, fine, filtro),
                carica: (db) => db.andamentoMesi(inizio, fine, filtro: filtro),
                builder: (context, dati) => switch (_scheda) {
                  SchedaReport.andamento => ReportAndamento(
                    dati: dati,
                    telefono: telefono,
                  ),
                  SchedaReport.entrateUscite => ReportEntrateUscite(
                    dati: dati,
                    telefono: telefono,
                  ),
                  _ => ReportPatrimonio(dati: dati, telefono: telefono),
                },
              ),
            },
          ],
        );
        if (!telefono) return contenuto;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Report',
              style: stile(dimensione: 20, peso: 700, titolo: true),
            ),
            actions: [const PulsanteAggiornaBanche(), _pulsanteEsporta],
          ),
          body: contenuto,
        );
      },
    );
  }
}

/// Le schede in fila, sottolineate quando scelte; sul telefono vanno a capo.
class _Schede extends StatelessWidget {
  const _Schede({required this.scelta, required this.onChanged});

  final SchedaReport scelta;
  final ValueChanged<SchedaReport> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colori.bordo)),
      ),
      child: Wrap(
        children: [
          for (final s in SchedaReport.values)
            Semantics(
              selected: s == scelta,
              button: true,
              child: InkWell(
                onTap: () => onChanged(s),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                  margin: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: s == scelta
                            ? Colori.accento
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Text(
                    s.etichetta,
                    style: stile(
                      peso: s == scelta ? 600 : 500,
                      colore: s == scelta
                          ? Colori.accentoScuro
                          : Colori.testoTenue,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SelettorePeriodo extends StatelessWidget {
  const _SelettorePeriodo({
    super.key,
    required this.periodo,
    required this.scelte,
    required this.onChanged,
  });

  final PeriodoReport periodo;
  final List<PeriodoReport> scelte;
  final ValueChanged<PeriodoReport> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<PeriodoReport>(
        initialValue: periodo,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Periodo'),
        items: [
          for (final p in scelte)
            DropdownMenuItem(
              value: p,
              child: Text(p.etichetta, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (p) {
          if (p != null) onChanged(p);
        },
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({
    required this.importo,
    required this.etichetta,
    this.colore,
    required this.dimensione,
  });

  final String importo;
  final String etichetta;
  final Color? colore;
  final double dimensione;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          importo,
          style: stile(
            dimensione: dimensione,
            peso: 700,
            titolo: true,
            cifre: true,
            colore: colore ?? Colori.testo,
          ),
        ),
        Text(
          etichetta,
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
      ],
    );
  }
}

class _ContenutoReport extends StatelessWidget {
  const _ContenutoReport({
    required this.dati,
    required this.misura,
    required this.telefono,
  });

  final DatiReport dati;
  final MisuraReport misura;
  final bool telefono;

  @override
  Widget build(BuildContext context) {
    final r = dati.report;
    // Con il filtro sulle categorie le entrate da assegnare restano fuori:
    // confrontare le uscite con le entrate non avrebbe senso, quindi si
    // mostrano solo le uscite (nessun resto).
    final soloUscite = StatoApp.di(context).filtroReport.categorie != null;
    final completa = dati.distribuzione(misura);
    final d = soloUscite
        ? Distribuzione(entrate: completa.totale, gruppi: completa.gruppi)
        : completa;
    final periodo = titoloPeriodo(r.inizio, r.fine).toLowerCase();
    final assegnato = misura == MisuraReport.assegnato;
    final dimensione = telefono ? 22.0 : 26.0;
    final conGia = d.giaDisponibili != 0;
    final flusso = conGia
        ? 'Il flusso dei soldi disponibili'
        : 'Il flusso delle entrate';
    final numeri = [
      if (!soloUscite)
        _Numero(
          importo: euro(r.entrate),
          etichetta: 'entrate di $periodo',
          dimensione: dimensione,
        ),
      if (!soloUscite && conGia)
        _Numero(
          importo: _conSegno(d.giaDisponibili),
          etichetta: d.giaDisponibili > 0
              ? 'già disponibili (avanzo e saldi iniziali)'
              : 'da coprire dai mesi prima',
          dimensione: dimensione,
        ),
      _Numero(
        importo: euro(d.totale),
        etichetta: assegnato
            ? 'assegnato alle categorie'
            : 'speso nelle categorie',
        dimensione: dimensione,
      ),
      if (!soloUscite)
        _Numero(
          importo: assegnato ? euro(d.resto) : _conSegno(d.resto),
          etichetta: nomeResto(misura, d).toLowerCase(),
          colore: d.resto > 0
              ? Colori.accentoScuro
              : d.resto < 0
              ? _arancioneTesto
              : null,
          dimensione: dimensione,
        ),
    ];
    final spazio = SizedBox(height: telefono ? 16 : 24);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Dove vanno i soldi',
          style: stile(dimensione: telefono ? 22 : 30, peso: 700, titolo: true),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 40, runSpacing: 12, children: numeri),
        spazio,
        SezioneReport(
          titolo: soloUscite
              ? 'Le categorie scelte divise per gruppi'
              : conGia
              ? 'I soldi disponibili divisi per gruppi'
              : 'Le entrate divise per gruppi',
          spiegazione: soloUscite
              ? 'Ogni blocco è largo quanto la sua quota del totale delle categorie scelte.'
              : conGia
              ? 'Soldi disponibili: le entrate del periodo più quelli che c\'erano già (avanzo dei mesi prima e saldi iniziali). Le righe sono la parte ancora da assegnare, come nel Budget.'
              : assegnato
              ? 'Ogni blocco è largo quanto la sua quota delle entrate. Le righe sono la parte delle entrate non ancora assegnata.'
              : 'Ogni blocco è largo quanto la sua quota delle entrate. Le righe sono la parte delle entrate non spesa.',
          telefono: telefono,
          child: BarraEntrate(dati: dati, distribuzione: d, misura: misura),
        ),
        // Senza entrate il flusso delle entrate non dice niente: resta quello
        // delle uscite.
        if (!soloUscite) ...[
          spazio,
          SezioneReport(
            titolo: flusso,
            // Le percentuali di gruppi e categorie, ovunque nella scheda,
            // sono sul totale assegnato (o speso).
            spiegazione: conGia
                ? 'I soldi disponibili si dividono nei gruppi e poi nelle categorie; lo spessore è proporzionale agli euro. Le percentuali sono sul totale ${assegnato ? 'assegnato' : 'speso'}.'
                : telefono
                ? 'Le entrate si dividono nei gruppi e poi nelle categorie; lo spessore è proporzionale agli euro. Le percentuali sono sul totale ${assegnato ? 'assegnato' : 'speso'}. Per leggerlo meglio aprilo a tutto schermo.'
                : 'Da sinistra a destra: le entrate si dividono nei gruppi e poi nelle categorie. Lo spessore di ogni flusso è proporzionale agli euro; passa sopra un flusso per vederne l\'importo. Le percentuali sono sul totale ${assegnato ? 'assegnato' : 'speso'}.',
            telefono: telefono,
            child: _conSchermoIntero(
              telefono,
              flusso,
              FlussoEntrate(dati: dati, distribuzione: d, misura: misura),
            ),
          ),
        ],
        spazio,
        SezioneReport(
          titolo: 'Il flusso delle uscite',
          spiegazione: telefono
              ? 'Da quali conti escono i soldi e in quali gruppi e categorie vanno; lo spessore è proporzionale agli euro. Per leggerlo meglio aprilo a tutto schermo.'
              : 'Da sinistra a destra: i conti da cui escono i soldi, poi i gruppi e le categorie in cui vanno. Conta lo speso, qualunque sia la scelta Assegnato/Speso; trasferimenti tra conti e saldi iniziali restano fuori.',
          telefono: telefono,
          child: _conSchermoIntero(
            telefono,
            'Il flusso delle uscite',
            FlussoUsciteConti(dati: dati),
          ),
        ),
        spazio,
        SezioneReport(
          titolo: '${titoloMese(r.fine)} giorno per giorno',
          spiegazione: 'Ogni giorno mostra la spesa variabile e si colora rispetto alla media del mese; toccalo per vederne le transazioni.',
          telefono: telefono,
          child: CalendarioGiorni(mese: r.fine),
        ),
        spazio,
        SezioneReport(
          titolo: 'Voce per voce',
          spiegazione: 'Le barrette sono tutte sulla stessa scala: la categoria più grande fa da riferimento.',
          riquadro: false,
          child: VocePerVoce(dati: dati, distribuzione: d),
        ),
      ],
    );
  }
}

/// Il diagramma con sotto i pulsanti per condividerlo o salvarlo come
/// immagine e, sul telefono, per aprirlo a tutto schermo.
Widget _conSchermoIntero(bool telefono, String titolo, Widget diagramma) =>
    DiagrammaConImmagine(
      titolo: titolo,
      diagramma: diagramma,
      extra: [
        if (telefono)
          PulsanteFlussoPienoSchermo(titolo: titolo, diagramma: diagramma),
      ],
    );
