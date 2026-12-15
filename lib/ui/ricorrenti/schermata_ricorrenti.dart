/// Schermata Ricorrenti: le transazioni che si ripetono, con la prossima
/// scadenza di ognuna.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/ricorrenza.dart';
import '../../dati/database.dart';
import '../da_assegnare.dart';
import '../dialoghi.dart';
import '../barra_operatori.dart';
import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'modulo_ricorrenza.dart';

/// Titolo di una ricorrenza: il beneficiario, oppure da dove a dove per un
/// trasferimento.
String titoloRicorrenza(RigaRicorrenza r) {
  final ricorrenza = r.ricorrenza;
  if (ricorrenza.tipo == TipoMovimento.trasferimento) {
    return 'Trasferimento a ${r.versoConto ?? 'conto eliminato'}';
  }
  final beneficiario = ricorrenza.beneficiario ?? '';
  if (beneficiario.isNotEmpty) return beneficiario;
  return r.categoria ??
      (ricorrenza.tipo == TipoMovimento.entrata
          ? nomeDaAssegnare(ricorrenza.meseSuccessivo)
          : '');
}

/// Importo da mostrare in elenco: con il segno, oppure "Variabile".
String testoImportoRicorrenza(RigaRicorrenza r) {
  if (r.ricorrenza.importo == 0) return 'Variabile';
  return formattaImporto(
    r.ricorrenza.tipo == TipoMovimento.trasferimento
        ? r.ricorrenza.importo
        : r.importoConSegno,
    conValuta: true,
  );
}

/// "Ogni mese · Conto corrente · Affitto · prossima 01/12/2026".
String descrizioneRicorrenza(RigaRicorrenza r) {
  final ricorrenza = r.ricorrenza;
  final prossima = r.prossima;
  return [
    nomeFrequenza(ricorrenza.frequenza),
    if (ricorrenza.tipo == TipoMovimento.trasferimento)
      'dal ${r.conto}'
    else ...[
      r.conto,
      if ((ricorrenza.beneficiario ?? '').isNotEmpty)
        r.categoria ??
            (ricorrenza.tipo == TipoMovimento.entrata
                ? nomeDaAssegnare(ricorrenza.meseSuccessivo)
                : 'Senza categoria'),
    ],
    if (prossima == null)
      'conclusa'
    else if (ricorrenza.inPausa)
      'in pausa'
    else ...[
      'prossima ${dataCompleta(prossima)}',
      if (ricorrenza.fine != null) 'fino al ${dataCompleta(ricorrenza.fine!)}',
      if (ricorrenza.importoDaBanca)
        'importo dalla banca'
      else if (!ricorrenza.automatica)
        'da confermare',
    ],
  ].join(' · ');
}

/// Vero se [ricerca] compare nel nome (titolo), nel beneficiario, nella
/// categoria o nella nota della ricorrenza.
bool ricorrenzaCorrisponde(RigaRicorrenza r, String ricerca) {
  final q = ricerca.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [
    titoloRicorrenza(r),
    r.ricorrenza.beneficiario ?? '',
    r.categoria ?? '',
    r.ricorrenza.nota ?? '',
  ].any((s) => s.toLowerCase().contains(q));
}

/// Con [nomeConto] mostra solo le ricorrenti di quel conto (con barra e tasto
/// indietro) e "Nuova ricorrente" propone già quel conto.
class SchermataRicorrenti extends StatefulWidget {
  const SchermataRicorrenti({super.key, this.nomeConto, this.alIndietro});

  final String? nomeConto;

  /// Se c'è, il tasto indietro della barra lo chiama invece di chiudere una
  /// schermata (su desktop le ricorrenti del conto stanno nel contenuto).
  final VoidCallback? alIndietro;

  @override
  State<SchermataRicorrenti> createState() => _SchermataRicorrentiState();
}

class _SchermataRicorrentiState extends State<SchermataRicorrenti> {
  String _ricerca = '';

  @override
  Widget build(BuildContext context) {
    final nomeConto = widget.nomeConto;
    final alIndietro = widget.alIndietro;
    return LayoutBuilder(
      builder: (context, vincoli) {
        final largo = vincoli.maxWidth >= 640;
        return Scaffold(
          appBar: largo && nomeConto == null
              ? null
              : AppBar(
                  leading: alIndietro == null
                      ? null
                      : BackButton(onPressed: alIndietro),
                  title: Text(
                    nomeConto == null
                        ? 'Ricorrenti'
                        : 'Ricorrenti · $nomeConto',
                    style: stile(dimensione: 20, peso: 700, titolo: true),
                  ),
                ),
          floatingActionButton: largo
              ? null
              : FloatingActionButton(
                  tooltip: 'Nuova ricorrente',
                  backgroundColor: Colori.accento,
                  foregroundColor: Colori.bianco,
                  onPressed: () =>
                      apriModuloRicorrenza(context, nomeConto: nomeConto),
                  child: const Icon(Icons.add),
                ),
          body: Osserva<_Dati>(
            carica: (db) async => (
              righe: await db.elencoRicorrenze(),
              ordineConti: await _ordineConti(db),
              daConfermare: await db.elencoDaConfermare(),
            ),
            builder: (context, tutti) {
              final delConto = ricorrentiDelConto(tutti.righe, nomeConto);
              final dati = (
                righe: [
                  for (final r in delConto)
                    if (ricorrenzaCorrisponde(r, _ricerca)) r,
                ],
                ordineConti: tutti.ordineConti,
                daConfermare: [
                  for (final d in tutti.daConfermare)
                    if (nomeConto == null || d.ricorrenza.conto == nomeConto) d,
                ],
              );
              return ListView(
                padding: largo
                    ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
                    : const EdgeInsets.fromLTRB(16, 16, 16, 88),
                children: [
                  if (largo && nomeConto == null) ...[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        Text(
                          'Transazioni ricorrenti',
                          style: stile(dimensione: 26, peso: 700, titolo: true),
                        ),
                        FilledButton.icon(
                          onPressed: () => apriModuloRicorrenza(
                            context,
                            nomeConto: nomeConto,
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Nuova ricorrente'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'Alla data prevista una ricorrente entra da sola nel '
                    'registro. Quelle con "Inserisci da sola" spento compaiono '
                    'invece qui tra quelle da confermare: confermata, entra nel '
                    'registro; scartata, quella volta non avviene. Finché non è '
                    'confermata non conta nei saldi né nel Budget.',
                    style: stile(dimensione: 13, colore: Colori.testoTenue),
                  ),
                  const SizedBox(height: 20),
                  if (dati.daConfermare.isNotEmpty) ...[
                    _DaConfermare(righe: dati.daConfermare),
                    const SizedBox(height: 24),
                    Text(
                      nomeConto == null ? 'TUTTE LE RICORRENTI' : 'RICORRENTI',
                      style: stileIntestazione,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (delConto.isNotEmpty) ...[
                    TextField(
                      key: const Key('cerca-ricorrenti'),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText:
                            'Cerca per nome, beneficiario, categoria o nota',
                      ),
                      onChanged: (t) => setState(() => _ricerca = t),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (dati.righe.isEmpty && delConto.isNotEmpty)
                    Riquadro(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Nessuna ricorrente corrisponde alla ricerca.',
                          style: stile(colore: Colori.testoTenue),
                        ),
                      ),
                    )
                  else if (dati.righe.isEmpty)
                    Riquadro(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          nomeConto == null
                              ? 'Nessuna transazione ricorrente. Aggiungi '
                                    "l'affitto, lo stipendio o un abbonamento: "
                                    "l'app te li proporrà alla scadenza."
                              : 'Nessuna ricorrente per questo conto.',
                          style: stile(colore: Colori.testoTenue),
                        ),
                      ),
                    )
                  else if (nomeConto != null)
                    Riquadro(
                      child: Column(
                        children: [
                          for (final (i, r) in dati.righe.indexed)
                            _Riga(riga: r, prima: i == 0),
                        ],
                      ),
                    )
                  else
                    for (final (nome, righe) in raggruppaPerConto(
                      dati.righe,
                      dati.ordineConti,
                    )) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        child: Text(
                          nome.toUpperCase(),
                          style: stileIntestazione,
                        ),
                      ),
                      Riquadro(
                        child: Column(
                          children: [
                            for (final (i, r) in righe.indexed)
                              _Riga(riga: r, prima: i == 0),
                          ],
                        ),
                      ),
                    ],
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// Le ricorrenti di [nomeConto] (tutte se è `null`), nell'ordine ricevuto.
List<RigaRicorrenza> ricorrentiDelConto(
  List<RigaRicorrenza> righe,
  String? nomeConto,
) => [
  for (final r in righe)
    if (nomeConto == null || r.conto == nomeConto) r,
];

/// Nomi dei conti nell'ordine della barra laterale: prima quelli nel
/// budget, poi quelli fuori budget.
Future<List<String>> _ordineConti(DatabaseDuckySaving db) async {
  final tutti = await db.saldiConti();
  return [
    for (final s in tutti)
      if (!s.conto.fuoriBudget) s.conto.nome,
    for (final s in tutti)
      if (s.conto.fuoriBudget) s.conto.nome,
  ];
}

/// Le ricorrenti divise per conto: una sezione per conto, nell'ordine di
/// [ordineConti] (quello della barra laterale); i conti che non vi compaiono
/// seguono in ordine alfabetico. Dentro, l'ordine ricevuto.
List<(String, List<RigaRicorrenza>)> raggruppaPerConto(
  List<RigaRicorrenza> righe, [
  List<String> ordineConti = const [],
]) {
  final mappa = <String, List<RigaRicorrenza>>{};
  for (final r in righe) {
    (mappa[r.conto] ??= []).add(r);
  }
  final nomi = [
    for (final n in ordineConti)
      if (mappa.containsKey(n)) n,
    ...(mappa.keys.where((n) => !ordineConti.contains(n)).toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))),
  ];
  return [for (final n in nomi) (n, mappa[n]!)];
}

typedef _Dati = ({
  List<RigaRicorrenza> righe,
  List<String> ordineConti,
  List<RigaDaConfermare> daConfermare,
});

/// Le scadenze arrivate, da confermare o scartare.
class _DaConfermare extends StatelessWidget {
  const _DaConfermare({required this.righe});

  final List<RigaDaConfermare> righe;

  @override
  Widget build(BuildContext context) {
    final db = StatoApp.leggi(context).db;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'DA CONFERMARE (${righe.length})',
                style: stileIntestazione.copyWith(color: Colori.accentoScuro),
              ),
            ),
            if (righe.length > 1)
              TextButton(
                onPressed: () => db.confermaTutteLeScadenze(),
                child: const Text('Conferma tutte'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Riquadro(
          child: Column(
            children: [
              for (final (i, r) in righe.indexed)
                _RigaDaConfermare(riga: r, prima: i == 0),
            ],
          ),
        ),
      ],
    );
  }
}

class _RigaDaConfermare extends StatelessWidget {
  const _RigaDaConfermare({required this.riga, required this.prima});

  final RigaDaConfermare riga;
  final bool prima;

  @override
  Widget build(BuildContext context) {
    final db = StatoApp.leggi(context).db;
    final r = riga.ricorrenza;
    final trasferimento = r.ricorrenza.tipo == TipoMovimento.trasferimento;
    final importo = r.importoConSegno;
    final dettagli = [
      dataCompleta(riga.scadenza.data),
      if (trasferimento) 'dal ${r.conto}' else r.conto,
      if (!trasferimento)
        r.categoria ??
            (r.ricorrenza.tipo == TipoMovimento.entrata
                ? nomeDaAssegnare(r.ricorrenza.meseSuccessivo)
                : 'Senza categoria'),
    ].join(' · ');
    return Container(
      decoration: prima
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: Colori.bordoLeggero)),
            ),
      child: ListTile(
        onTap: () => _chiediConferma(context, riga),
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        title: Text(titoloRicorrenza(r), style: stile(peso: 500)),
        subtitle: Text(
          dettagli,
          style: stile(dimensione: 12, colore: Colori.testoTenue),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              testoImportoRicorrenza(r),
              style: stile(
                peso: 600,
                cifre: true,
                colore: !trasferimento && importo > 0
                    ? Colori.accentoScuro
                    : Colori.testo,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Conferma',
              color: Colori.accento,
              icon: const Icon(Icons.check_circle_outline),
              onPressed: () => _chiediConferma(context, riga),
            ),
            IconButton(
              tooltip: 'Scarta',
              color: Colori.testoTenue,
              icon: const Icon(Icons.close),
              onPressed: () => db.scartaScadenza(riga.scadenza.id),
            ),
          ],
        ),
      ),
    );
  }
}

/// Conferma una scadenza, con la possibilità di correggere importo e data.
Future<void> _chiediConferma(BuildContext context, RigaDaConfermare riga) {
  final db = StatoApp.leggi(context).db;
  final chiaveForm = GlobalKey<FormState>();
  final previsto = riga.ricorrenza.ricorrenza.importo;
  // Con l'importo variabile il campo parte vuoto: va scritto.
  final importo = TextEditingController(
    text: previsto == 0 ? '' : formattaImporto(previsto),
  );
  var data = riga.scadenza.data;
  return showDialog<void>(
    context: context,
    builder: (contesto) => StatefulBuilder(
      builder: (contesto, aggiorna) => AlertDialog(
        title: Text(
          titoloRicorrenza(riga.ricorrenza),
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        content: SizedBox(
          width: 360,
          child: Form(
            key: chiaveForm,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CampoConOperatori(
                  controller: importo,
                  builder: (tastiera) => TextFormField(
                    key: const Key('importo-conferma'),
                    controller: importo,
                    autofocus: previsto == 0,
                    keyboardType: tastiera,
                    decoration: const InputDecoration(
                      labelText: 'Importo in euro',
                      helperText: 'Vuoto per confermarla senza importo',
                    ),
                    validator: (t) => validaImporto(t, facoltativo: true),
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: () async {
                    final scelta = await showDatePicker(
                      context: contesto,
                      initialDate: data,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (scelta != null) aggiorna(() => data = scelta);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Data'),
                    child: Text(dataCompleta(data)),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contesto).pop(),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () async {
              if (!chiaveForm.currentState!.validate()) return;
              await db.confermaScadenza(
                riga.scadenza.id,
                importo: importoFacoltativo(importo.text).abs(),
                data: data,
              );
              if (contesto.mounted) Navigator.of(contesto).pop();
            },
            child: const Text('Conferma'),
          ),
        ],
      ),
    ),
  );
}

enum _Azione { modifica, pausa, sposta, elimina }

class _Riga extends StatelessWidget {
  const _Riga({required this.riga, required this.prima, this.alMese = false});

  final RigaRicorrenza riga;
  final bool prima;

  /// Mostra anche quanto vale al mese (le non mensili in proporzione).
  final bool alMese;

  @override
  Widget build(BuildContext context) {
    final importo = riga.importoConSegno;
    final trasferimento = riga.ricorrenza.tipo == TipoMovimento.trasferimento;
    final conclusa = riga.prossima == null;
    final inPausa = riga.ricorrenza.inPausa;
    final spenta = conclusa || inPausa;
    final mensile = riga.ricorrenza.frequenza == Frequenza.mensile;
    return Container(
      decoration: prima
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: Colori.bordoLeggero)),
            ),
      child: ListTile(
        onTap: () => apriModuloRicorrenza(context, esistente: riga),
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        leading: Icon(
          conclusa
              ? Icons.event_busy_outlined
              : inPausa
              ? Icons.pause_circle_outline
              : Icons.repeat,
          color: spenta ? Colori.testoTenue : Colori.accento,
        ),
        title: Text(
          titoloRicorrenza(riga),
          style: stile(peso: 500, colore: spenta ? Colori.testoTenue : null),
        ),
        subtitle: Text(
          descrizioneRicorrenza(riga),
          style: stile(dimensione: 12, colore: Colori.testoTenue),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  testoImportoRicorrenza(riga),
                  style: stile(
                    peso: 600,
                    cifre: true,
                    colore: !trasferimento && importo > 0
                        ? Colori.accentoScuro
                        : Colori.testo,
                  ),
                ),
                if (alMese && !mensile && riga.ricorrenza.importo != 0)
                  Text(
                    '${formattaImporto(centesimiAlMese(riga.ricorrenza.importo, riga.ricorrenza.frequenza), conValuta: true)} al mese',
                    style: stile(
                      dimensione: 12,
                      cifre: true,
                      colore: Colori.testoTenue,
                    ),
                  ),
              ],
            ),
            PopupMenuButton<_Azione>(
              tooltip: 'Azioni',
              onSelected: (a) => switch (a) {
                _Azione.modifica => apriModuloRicorrenza(
                  context,
                  esistente: riga,
                ),
                _Azione.pausa => StatoApp.leggi(
                  context,
                ).db.impostaPausa(riga.ricorrenza.id, !inPausa),
                _Azione.sposta => _spostaDiCategoria(context, riga),
                _Azione.elimina => _chiediEliminazione(context, riga),
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _Azione.modifica,
                  child: Text('Modifica'),
                ),
                if (!conclusa)
                  PopupMenuItem(
                    value: _Azione.pausa,
                    child: Text(inPausa ? 'Riprendi' : 'Metti in pausa'),
                  ),
                if (riga.ricorrenza.categoriaId != null)
                  const PopupMenuItem(
                    value: _Azione.sposta,
                    child: Text('Sposta in un\'altra categoria'),
                  ),
                const PopupMenuItem(
                  value: _Azione.elimina,
                  child: Text('Elimina'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _chiediEliminazione(BuildContext context, RigaRicorrenza r) async {
  final db = StatoApp.leggi(context).db;
  final conferma = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Eliminare la ricorrente?'),
      content: Text(
        '"${titoloRicorrenza(r)}" non verrà più proposta, e le sue volte da '
        'confermare vengono tolte. Le transazioni già nel registro restano.',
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
  if (conferma ?? false) await db.eliminaRicorrenza(r.ricorrenza.id);
}

/// Sceglie un'altra categoria per la ricorrente [r] e ce la sposta.
Future<void> _spostaDiCategoria(BuildContext context, RigaRicorrenza r) async {
  final db = StatoApp.leggi(context).db;
  final categorie = await db.categorieOrdinate();
  if (!context.mounted) return;
  final scelta = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text('Sposta «${titoloRicorrenza(r)}» in'),
      children: [
        SizedBox(
          width: 360,
          height: 400,
          child: ListView(
            children: [
              for (final (g, cat) in categorie)
                if (cat.id != r.ricorrenza.categoriaId)
                  ListTile(
                    title: Text(cat.nome),
                    subtitle: Text(g.nome),
                    onTap: () => Navigator.pop(c, cat.id),
                  ),
            ],
          ),
        ),
      ],
    ),
  );
  if (scelta != null) await db.spostaRicorrenza(r.ricorrenza.id, scelta);
}

/// Le ricorrenti di [categoria], con il totale al mese delle attive (le non
/// mensili in proporzione: un'annuale di 120 € vale 10 € al mese). Da ogni
/// riga si modifica, si sposta in un'altra categoria o si mette in pausa.
/// Quando non ne restano di attive, «Nascondi categoria» la nasconde.
Future<void> mostraRicorrentiCategoria(
  BuildContext context,
  Categoria categoria,
) => showDialog<void>(
  context: context,
  builder: (contesto) => AlertDialog(
    title: Text(
      'Ricorrenti di ${categoria.nome}',
      style: stile(dimensione: 20, peso: 700, titolo: true),
    ),
    contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
    content: SizedBox(
      width: 560,
      child: Osserva<List<RigaRicorrenza>>(
        chiave: categoria.id,
        carica: (db) async => [
          for (final r in await db.elencoRicorrenze())
            if (r.ricorrenza.categoriaId == categoria.id) r,
        ],
        builder: (context, righe) {
          final attive = [
            for (final r in righe)
              if (r.prossima != null && !r.ricorrenza.inPausa) r,
          ];
          // Al mese, come spesa: uscite e trasferimenti in positivo, le
          // entrate (rimborsi) la riducono.
          final totale = attive.fold(
            0,
            (s, r) =>
                s +
                centesimiAlMese(
                  r.ricorrenza.tipo == TipoMovimento.entrata
                      ? -r.ricorrenza.importo
                      : r.ricorrenza.importo,
                  r.ricorrenza.frequenza,
                ),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  attive.isEmpty
                      ? 'Nessuna ricorrente attiva: la categoria si può '
                            'nascondere.'
                      : 'Per nascondere la categoria metti in pausa, sposta '
                            'o elimina le ricorrenti attive.',
                  style: stile(dimensione: 13, colore: Colori.testoTenue),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (i, r) in righe.indexed)
                      _Riga(riga: r, prima: i == 0, alMese: true),
                  ],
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
                        attive.length == 1
                            ? '1 attiva'
                            : '${attive.length} attive',
                        style: stile(colore: Colori.testoTenue),
                      ),
                    ),
                    Text(
                      'Al mese ${formattaImporto(totale, conValuta: true)}',
                      key: const Key('totale-ricorrenti-mese'),
                      style: stile(peso: 600, cifre: true),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(contesto).pop(),
        child: const Text('Chiudi'),
      ),
    ],
  ),
);
