/// Schermata "Movimenti scaricati": lo storico dei movimenti arrivati dalle
/// banche, con l'esito di ognuno (abbinato, nuovo, da abbinare, ignorato) e
/// la transazione a cui è legato.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../dati/database.dart';
import '../dialoghi.dart';
import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';

typedef RigaStorico = ({
  MovimentoStorico movimento,
  Transazione? transazione,
  String? categoria,
});

/// Filtro sull'esito: più esiti del database possono stare in un filtro.
enum FiltroEsito {
  tutti('Tutti', {}),
  manuale('Abbinati a mano', {EsitoBanca.abbinataManuale}),
  ricorrente('Abbinati a ricorrente', {EsitoBanca.abbinataRicorrente}),
  nuova('Nuove transazioni', {EsitoBanca.nuova}),
  daAbbinare('Da abbinare', {EsitoBanca.daAbbinare}),
  ignorato('Ignorati', {EsitoBanca.ignorato}),
  registrato('Già nel registro', {EsitoBanca.registrato}),
  senzaCategoria('Senza categoria', {});

  const FiltroEsito(this.etichetta, this.esiti);
  final String etichetta;
  final Set<EsitoBanca> esiti;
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

/// Periodo mostrato, contando all'indietro da oggi.
enum PeriodoStorico {
  mese('Ultimi 30 giorni', 30),
  tre('Ultimi 3 mesi', 92),
  anno('Ultimi 12 mesi', 366),
  tutto('Tutto', null);

  const PeriodoStorico(this.etichetta, this.giorni);
  final String etichetta;
  final int? giorni;
}

/// Testo dell'esito di una riga dello storico.
String testoEsito(RigaStorico r) {
  final t = r.transazione;
  final eliminata = r.movimento.transazioneId != null && t == null;
  final dove = t == null
      ? ''
      : t.trasferimentoId != null
      ? ' · Trasferimento'
      : ' · ${r.categoria ?? 'Senza categoria'}';
  return switch (r.movimento.esito) {
    _ when eliminata => 'Transazione eliminata dopo lo scarico',
    EsitoBanca.abbinataManuale =>
      'Abbinato a una transazione scritta a mano$dove',
    EsitoBanca.abbinataRicorrente => 'Abbinato a una ricorrente$dove',
    EsitoBanca.nuova when t != null && t.importo > 0 && r.categoria == null =>
      'Nuova transazione · Entrata, va in Da assegnare',
    EsitoBanca.nuova => 'Nuova transazione$dove',
    EsitoBanca.daAbbinare => 'Da abbinare: scegli in Banche',
    EsitoBanca.ignorato => 'Ignorato: non è nel registro',
    EsitoBanca.registrato =>
      'Nel registro (scaricato prima dello storico)$dove',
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
    colore: const Color(0xFF1E7A4C),
  ),
  EsitoBanca.daAbbinare => (
    icona: Icons.help_outline,
    colore: const Color(0xFF8F3A0B),
  ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Movimenti scaricati',
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
      ),
      body: Osserva<(List<RigaStorico>, Map<String, Conto>)>(
        carica: (db) async => (
          await db.storicoMovimentiBanca(),
          {for (final c in await db.select(db.conti).get()) c.id: c},
        ),
        builder: (context, dati) {
          final (righe, conti) = dati;
          final banche = {for (final r in righe) ?r.movimento.banca}.toList()
            ..sort();
          final oggi = DateTime.now();
          final dal = _periodo.giorni == null
              ? null
              : DateTime(oggi.year, oggi.month, oggi.day - _periodo.giorni!);
          final esiti = {for (final r in righe) r.movimento.esito};
          final visibili = [
            for (final r in righe)
              if (passaFiltro(_esito, r) &&
                  (_banca == null || r.movimento.banca == _banca) &&
                  (dal == null || !r.movimento.data.isBefore(dal)))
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
                        'Ogni movimento arrivato dalle banche e dove è finito. '
                        'Tocca una riga per aprire la transazione collegata.',
                        style: stile(dimensione: 13, colore: Colori.testoTenue),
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
                                label: Text(f.etichetta),
                                selected: f == _esito,
                                onSelected: (_) => setState(() => _esito = f),
                              ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DropdownButton<String?>(
                            value: banche.contains(_banca) ? _banca : null,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Tutte le banche'),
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
                                  child: Text(p.etichetta),
                                ),
                            ],
                            onChanged: (p) =>
                                setState(() => _periodo = p ?? _periodo),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${visibili.length} movimenti · entrate '
                        '${formattaImporto(entrate, conValuta: true)} · uscite '
                        '${formattaImporto(uscite, conValuta: true)}',
                        style: stile(dimensione: 13, cifre: true, peso: 600),
                      ),
                      const Divider(height: 20),
                      if (righe.isEmpty)
                        const Text(
                          'Nessun movimento scaricato finora. Collega una banca '
                          'e usa «Aggiorna dalla banca».',
                        )
                      else if (visibili.isEmpty)
                        const Text('Nessun movimento con questi filtri.'),
                      for (final r in visibili)
                        _RigaMovimento(
                          key: Key('storico-${r.movimento.id}'),
                          riga: r,
                          conto: conti[r.movimento.contoId],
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
  const _RigaMovimento({super.key, required this.riga, required this.conto});

  final RigaStorico riga;
  final Conto? conto;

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
          const SnackBar(
            content: Text('Scegli la spesa giusta nella lista «Da abbinare».'),
          ),
        );
        if (context.mounted) Navigator.pop(context);
      case EsitoBanca.ignorato:
        final db = StatoApp.leggi(context).db;
        final si = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Ripristinare il movimento?'),
            content: const Text(
              'Torna nella lista «Da abbinare» se ci sono spese simili, '
              'altrimenti entra nel registro come transazione nuova.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Ripristina'),
              ),
            ],
          ),
        );
        if (si == true) await db.ripristinaIgnorato(m.id);
      default:
        messaggero.showSnackBar(
          const SnackBar(
            content: Text('La transazione collegata è stata eliminata.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = riga.movimento;
    final segno = _segno(m.esito);
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    final nomeConto = conto == null
        ? '?'
        : conto!.fuoriBudget
        ? '${conto!.nome} (fuori budget)'
        : conto!.nome;
    return InkWell(
      onTap: () => _tocca(context),
      borderRadius: BorderRadius.circular(8),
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
                    '${m.beneficiario ?? m.causale ?? 'Senza beneficiario'}',
                    style: stile(peso: 600),
                  ),
                  Text([nomeConto, ?m.banca].join(' · '), style: tenue),
                  Text(
                    testoEsito(riga),
                    style: stile(dimensione: 13, colore: segno.colore),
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
                tooltip: 'Dividi tra più categorie',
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
