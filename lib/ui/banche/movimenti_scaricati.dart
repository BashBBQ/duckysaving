// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermata "Movimenti scaricati": lo storico dei movimenti arrivati dalle
/// banche, con l'esito di ognuno (abbinato, nuovo, da abbinare, ignorato) e
/// la transazione a cui è legato.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../dati/database.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../dialoghi.dart';
import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'schermata_banche.dart' show nomeContoBanca;

typedef RigaStorico = ({
  MovimentoStorico movimento,
  Transazione? transazione,
  String? categoria,
});

/// Filtro sull'esito: più esiti del database possono stare in un filtro.
enum FiltroEsito {
  tutti({}),
  manuale({EsitoBanca.abbinataManuale}),
  ricorrente({EsitoBanca.abbinataRicorrente}),
  nuova({EsitoBanca.nuova}),
  daAbbinare({EsitoBanca.daAbbinare}),
  ignorato({EsitoBanca.ignorato}),
  registrato({EsitoBanca.registrato}),
  senzaCategoria({});

  const FiltroEsito(this.esiti);
  final Set<EsitoBanca> esiti;

  String etichetta(AppLocalizations l) => switch (this) {
    tutti => l.bnFiltroTutti,
    manuale => l.bnFiltroManuale,
    ricorrente => l.bnFiltroRicorrente,
    nuova => l.bnFiltroNuova,
    daAbbinare => l.bnDaAbbinare,
    ignorato => l.bnFiltroIgnorato,
    registrato => l.bnFiltroRegistrato,
    senzaCategoria => l.senzaCategoria,
  };
}

/// Vero per un'uscita collegata a una transazione senza categoria
/// (trasferimenti esclusi), come `eUscitaSenzaCategoria` nel registro.
bool eSenzaCategoria(RigaStorico r) {
  final t = r.transazione;
  return t != null &&
      t.trasferimentoId == null &&
      t.categoriaId == null &&
      // Una transazione divisa ha un nome ("Divisa: …") senza categoria sua.
      r.categoria == null &&
      t.importo < 0;
}

/// Vero se la transazione [t] di un movimento, sul conto [conto], si può
/// dividere tra più categorie.
bool divisibile(Transazione? t, Conto? conto) =>
    t != null &&
    t.trasferimentoId == null &&
    !t.saldoIniziale &&
    t.importo != 0 &&
    !(conto?.fuoriBudget ?? false);

/// Vero se [r] passa il filtro [f].
bool passaFiltro(FiltroEsito f, RigaStorico r) => switch (f) {
  FiltroEsito.tutti => true,
  FiltroEsito.senzaCategoria => eSenzaCategoria(r),
  _ => f.esiti.contains(r.movimento.esito),
};

/// Ricerca libera tra i movimenti scaricati. I campi vuoti non filtrano.
class RicercaStorico {
  const RicercaStorico({
    this.testo = '',
    this.importo = '',
    this.date,
    this.contoId,
  });

  /// Parte di beneficiario, causale, nome del conto o della banca, senza
  /// distinguere maiuscole e minuscole.
  final String testo;

  /// Prime cifre dell'importo in euro (virgola o punto per i decimali):
  /// «3» trova 3,50, 32 e 300, non 13. Vale per entrate e uscite.
  final String importo;

  /// Intervallo di date, estremi compresi.
  final DateTimeRange? date;
  final String? contoId;

  bool get vuota =>
      testo.trim().isEmpty &&
      importo.trim().isEmpty &&
      date == null &&
      contoId == null;
}

/// Vero se [r], sul conto [conto], passa la ricerca [q].
bool passaRicerca(RicercaStorico q, RigaStorico r, Conto? conto) {
  final m = r.movimento;
  if (q.contoId != null && m.contoId != q.contoId) return false;
  final cifre = q.importo
      .replaceAll(RegExp(r'[\s€+\-−]'), '')
      .replaceAll('.', ',');
  if (cifre.isNotEmpty) {
    final c = m.importo.abs();
    final testoImporto = '${c ~/ 100},${(c % 100).toString().padLeft(2, '0')}';
    if (!testoImporto.startsWith(cifre)) return false;
  }
  final date = q.date;
  if (date != null) {
    final fine = DateTime(date.end.year, date.end.month, date.end.day + 1);
    if (m.data.isBefore(date.start) || !m.data.isBefore(fine)) return false;
  }
  final cerca = q.testo.trim().toLowerCase();
  if (cerca.isEmpty) return true;
  return [
    m.beneficiario,
    m.causale,
    m.banca,
    conto?.nome,
  ].any((t) => t != null && t.toLowerCase().contains(cerca));
}

/// Periodo mostrato, contando all'indietro da oggi.
enum PeriodoStorico {
  mese(30),
  tre(92),
  anno(366),
  tutto(null);

  const PeriodoStorico(this.giorni);
  final int? giorni;

  String etichetta(AppLocalizations l) => switch (this) {
    mese => l.bnPeriodo30,
    tre => l.bnPeriodo3Mesi,
    anno => l.bnPeriodo12Mesi,
    tutto => l.bnPeriodoTutto,
  };
}

/// Testo dell'esito di una riga dello storico.
String testoEsito(AppLocalizations l, RigaStorico r) {
  final t = r.transazione;
  final eliminata = r.movimento.transazioneId != null && t == null;
  final dove = t == null
      ? ''
      : t.trasferimentoId != null
      ? ' · ${l.tipoTrasferimento}'
      : ' · ${r.categoria ?? l.senzaCategoria}';
  return switch (r.movimento.esito) {
    _ when eliminata => l.bnEsitoEliminata,
    EsitoBanca.abbinataManuale => l.bnEsitoManuale(dove),
    EsitoBanca.abbinataRicorrente => l.bnEsitoRicorrente(dove),
    EsitoBanca.nuova
        when t != null &&
            t.trasferimentoId == null &&
            t.importo > 0 &&
            r.categoria == null =>
      l.bnEsitoNuovaEntrata,
    EsitoBanca.nuova => l.bnEsitoNuova(dove),
    EsitoBanca.daAbbinare => l.bnEsitoDaAbbinareRiga,
    EsitoBanca.ignorato => l.bnEsitoIgnorato,
    EsitoBanca.registrato => l.bnEsitoRegistrato(dove),
  };
}

({IconData icona, Color colore}) _segno(EsitoBanca e) => switch (e) {
  EsitoBanca.abbinataManuale => (
    icona: Icons.link,
    colore: Colori.accentoScuro,
  ),
  EsitoBanca.abbinataRicorrente => (
    icona: Icons.event_repeat,
    colore: Colori.accentoScuro,
  ),
  EsitoBanca.nuova => (
    icona: Icons.add_circle_outline,
    colore: Colori.positivo,
  ),
  EsitoBanca.daAbbinare => (icona: Icons.help_outline, colore: Colori.avviso),
  EsitoBanca.ignorato => (icona: Icons.block, colore: Colori.testoTenue),
  EsitoBanca.registrato => (
    icona: Icons.check_circle_outline,
    colore: Colori.testoTenue,
  ),
};

class SchermataMovimentiScaricati extends StatefulWidget {
  const SchermataMovimentiScaricati({super.key});

  @override
  State<SchermataMovimentiScaricati> createState() =>
      _SchermataMovimentiScaricatiState();
}

class _SchermataMovimentiScaricatiState
    extends State<SchermataMovimentiScaricati> {
  FiltroEsito _esito = FiltroEsito.tutti;
  String? _banca;
  PeriodoStorico _periodo = PeriodoStorico.tre;
  final _testo = TextEditingController();
  final _importo = TextEditingController();
  DateTimeRange? _date;
  String? _contoId;

  @override
  void dispose() {
    _testo.dispose();
    _importo.dispose();
    super.dispose();
  }

  Future<void> _scegliDate() async {
    final oggi = DateTime.now();
    final scelta = await showDateRangePicker(
      context: context,
      initialDateRange: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(oggi.year + 1),
    );
    if (scelta != null) setState(() => _date = scelta);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.l.bnMovimentiScaricati,
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
      ),
      body:
          Osserva<
            (List<RigaStorico>, Map<String, Conto>, Map<String, Transazione>)
          >(
            carica: (db) async {
              final righe = await db.storicoMovimentiBanca();
              return (
                righe,
                {for (final c in await db.select(db.conti).get()) c.id: c},
                await db.suggerimentiTrasferimento([
                  for (final r in righe)
                    if (r.movimento.esito == EsitoBanca.nuova &&
                        r.transazione != null)
                      r.transazione!.id,
                ]),
              );
            },
            builder: (context, dati) {
              final (righe, conti, suggeriti) = dati;
              final banche = {
                for (final r in righe) ?r.movimento.banca,
              }.toList()..sort();
              final oggi = DateTime.now();
              final dal = _periodo.giorni == null
                  ? null
                  : DateTime(
                      oggi.year,
                      oggi.month,
                      oggi.day - _periodo.giorni!,
                    );
              final esiti = {for (final r in righe) r.movimento.esito};
              final ricerca = RicercaStorico(
                testo: _testo.text,
                importo: _importo.text,
                date: _date,
                contoId: conti.containsKey(_contoId) ? _contoId : null,
              );
              final idConti = {for (final r in righe) r.movimento.contoId};
              final contiPresenti = [
                for (final c in conti.values)
                  if (idConti.contains(c.id)) c,
              ]..sort((a, b) => a.nome.compareTo(b.nome));
              final visibili = [
                for (final r in righe)
                  if (passaFiltro(_esito, r) &&
                      (_banca == null || r.movimento.banca == _banca) &&
                      (_date != null ||
                          dal == null ||
                          !r.movimento.data.isBefore(dal)) &&
                      passaRicerca(ricerca, r, conti[r.movimento.contoId]))
                    r,
              ];
              final entrate = visibili
                  .where((r) => r.movimento.importo > 0)
                  .fold<int>(0, (s, r) => s + r.movimento.importo);
              final uscite = visibili
                  .where((r) => r.movimento.importo < 0)
                  .fold<int>(0, (s, r) => s + r.movimento.importo);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.l.bnStoricoSpiega,
                            style: stile(
                              dimensione: 13,
                              colore: Colori.testoTenue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final f in FiltroEsito.values)
                                if (f == FiltroEsito.tutti ||
                                    f.esiti.any(esiti.contains) ||
                                    (f == FiltroEsito.senzaCategoria &&
                                        righe.any(eSenzaCategoria)) ||
                                    f == _esito)
                                  ChoiceChip(
                                    key: Key('filtro-${f.name}'),
                                    label: Text(f.etichetta(context.l)),
                                    selected: f == _esito,
                                    onSelected: (_) =>
                                        setState(() => _esito = f),
                                  ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('ricerca-testo'),
                            controller: _testo,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              labelText: context.l.bnRicercaTesto,
                              suffixIcon: _testo.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: context.l.bnRicercaAzzera,
                                      icon: const Icon(Icons.clear),
                                      onPressed: () => setState(_testo.clear),
                                    ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SizedBox(
                                width: 160,
                                child: TextField(
                                  key: const Key('ricerca-importo'),
                                  controller: _importo,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: context.l.importo,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              OutlinedButton.icon(
                                key: const Key('ricerca-date'),
                                icon: const Icon(Icons.date_range, size: 18),
                                label: Text(
                                  _date == null
                                      ? context.l.bnRicercaDate
                                      : '${dataCompleta(_date!.start)} – '
                                            '${dataCompleta(_date!.end)}',
                                ),
                                onPressed: _scegliDate,
                              ),
                              if (_date != null)
                                IconButton(
                                  key: const Key('ricerca-date-azzera'),
                                  tooltip: context.l.bnRicercaAzzera,
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => setState(() => _date = null),
                                ),
                              DropdownButton<String?>(
                                key: const Key('ricerca-conto'),
                                value: conti.containsKey(_contoId)
                                    ? _contoId
                                    : null,
                                items: [
                                  DropdownMenuItem(
                                    value: null,
                                    child: Text(context.l.tuttiIConti),
                                  ),
                                  for (final c in contiPresenti)
                                    DropdownMenuItem(
                                      value: c.id,
                                      child: Text(nomeContoBanca(context.l, c)),
                                    ),
                                ],
                                onChanged: (c) => setState(() => _contoId = c),
                              ),
                              DropdownButton<String?>(
                                value: banche.contains(_banca) ? _banca : null,
                                items: [
                                  DropdownMenuItem(
                                    value: null,
                                    child: Text(context.l.bnTutteLeBanche),
                                  ),
                                  for (final b in banche)
                                    DropdownMenuItem(value: b, child: Text(b)),
                                ],
                                onChanged: (b) => setState(() => _banca = b),
                              ),
                              DropdownButton<PeriodoStorico>(
                                value: _periodo,
                                items: [
                                  for (final p in PeriodoStorico.values)
                                    DropdownMenuItem(
                                      value: p,
                                      child: Text(p.etichetta(context.l)),
                                    ),
                                ],
                                onChanged: (p) =>
                                    setState(() => _periodo = p ?? _periodo),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.l.bnRiepilogoFiltro(
                              visibili.length,
                              formattaImporto(entrate, conValuta: true),
                              formattaImporto(uscite, conValuta: true),
                            ),
                            style: stile(
                              dimensione: 13,
                              cifre: true,
                              peso: 600,
                            ),
                          ),
                          const Divider(height: 20),
                          if (righe.isEmpty)
                            Text(context.l.bnNessunMovimentoScaricato)
                          else if (visibili.isEmpty)
                            Text(context.l.bnNessunMovimentoFiltri),
                          for (final r in visibili)
                            _RigaMovimento(
                              key: Key('storico-${r.movimento.id}'),
                              riga: r,
                              conto: conti[r.movimento.contoId],
                              suggerita: suggeriti[r.transazione?.id],
                              contoSuggerita:
                                  conti[suggeriti[r.transazione?.id]?.contoId],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }
}

class _RigaMovimento extends StatelessWidget {
  const _RigaMovimento({
    super.key,
    required this.riga,
    required this.conto,
    this.suggerita,
    this.contoSuggerita,
  });

  final RigaStorico riga;
  final Conto? conto;

  /// L'altra metà di un possibile trasferimento, da confermare.
  final Transazione? suggerita;
  final Conto? contoSuggerita;

  Future<void> _tocca(BuildContext context) async {
    final m = riga.movimento;
    final t = riga.transazione;
    final messaggero = ScaffoldMessenger.of(context);
    if (t != null) {
      await apriNuovaTransazione(context, esistente: t);
      return;
    }
    switch (m.esito) {
      case EsitoBanca.daAbbinare:
        messaggero.showSnackBar(
          SnackBar(content: Text(context.l.bnScegliSpesaGiusta)),
        );
        if (context.mounted) Navigator.pop(context);
      case EsitoBanca.ignorato:
        final db = StatoApp.leggi(context).db;
        final si = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.l.bnRipristinareTitolo),
            content: Text(context.l.bnRipristinareTesto),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.l.annulla),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l.ripristina),
              ),
            ],
          ),
        );
        if (si == true) await db.ripristinaIgnorato(m.id);
      default:
        messaggero.showSnackBar(
          SnackBar(content: Text(context.l.bnTransazioneEliminata)),
        );
    }
  }

  Future<void> _confermaTrasferimento(
    BuildContext context,
    Transazione questa,
    Transazione altra,
  ) async {
    final db = StatoApp.leggi(context).db;
    final messaggero = ScaffoldMessenger.of(context);
    final l = context.l;
    final fatto = await db.confermaTrasferimentoSuggerito(questa.id, altra.id);
    messaggero.showSnackBar(
      SnackBar(
        content: Text(
          fatto ? l.bnTrasferimentoCreato : l.bnTrasferimentoNonPiuPossibile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = riga.movimento;
    final segno = _segno(m.esito);
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    final nomeConto = conto == null ? '?' : nomeContoBanca(context.l, conto!);
    return InkWell(
      onTap: () => _tocca(context),
      borderRadius: BorderRadius.circular(Colori.raggio),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(segno.icona, size: 20, color: segno.colore),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${dataCompleta(m.data)} · '
                    '${m.beneficiario ?? m.causale ?? context.l.bnSenzaBeneficiario}',
                    style: stile(peso: 600),
                  ),
                  Text([nomeConto, ?m.banca].join(' · '), style: tenue),
                  Text(
                    testoEsito(context.l, riga),
                    style: stile(dimensione: 13, colore: segno.colore),
                  ),
                  if (suggerita case final altra?)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.l.bnSuggerisciTrasferimento(
                              contoSuggerita?.nome ?? '?',
                              dataCompleta(altra.data),
                            ),
                            style: stile(
                              dimensione: 13,
                              colore: Colori.accentoScuro,
                            ),
                          ),
                          OutlinedButton(
                            key: Key('trasferimento-${m.id}'),
                            onPressed: () => _confermaTrasferimento(
                              context,
                              riga.transazione!,
                              altra,
                            ),
                            child: Text(context.l.bnConfermaTrasferimento),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formattaImporto(m.importo, conValuta: true),
              style: stile(cifre: true, peso: 700),
            ),
            if (divisibile(riga.transazione, conto))
              IconButton(
                key: Key('dividi-${m.id}'),
                tooltip: context.l.dividiTraCategorie,
                icon: const Icon(Icons.call_split, size: 20),
                onPressed: () => apriNuovaTransazione(
                  context,
                  esistente: riga.transazione,
                  dividi: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
