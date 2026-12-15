/// Schermata "Banche": credenziali di Enable Banking, collegamento delle banche,
/// scarico dei movimenti, movimenti da categorizzare e regole (BANCHE.md).
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../banche/enable_banking.dart';
import '../../banche/portachiavi.dart';
import '../../core/consenso_banca.dart';
import '../../core/importo.dart';
import '../../core/saldo_banca.dart';
import '../../core/movimenti_banca.dart'
    show
        MovimentoSospeso,
        candidataPiuProbabile,
        giorniAbbinamento,
        giorniTra,
        testoInSospeso;
import '../../dati/database.dart';
import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'aggiorna_banche.dart';
import 'movimenti_scaricati.dart';

part 'da_abbinare.dart';
part 'da_categorizzare.dart';
part 'dialogo_codice.dart';
part 'riga_collegamento.dart';
part 'storico_doppioni.dart';

/// Dove stanno i segreti; i test lo sostituiscono con un portachiavi in
/// memoria.
SegretiBanca segretiBanca = const SegretiBanca(PortachiaviSistema());

/// Trasporto HTTP verso Enable Banking; i test lo sostituiscono.
Trasporto trasportoBanca = trasportoHttp;

/// Banche collegabili, con il nome dell'elenco `/aspsps` di Enable Banking
/// per l'Italia (BANCHE.md, "Copertura in Italia"). Ogni banca ha il suo
/// consenso; ogni conto bancario va in un conto dell'app.
const bancheCollegabili = ['ING', 'Webank', 'N26', 'HYPE'];

/// Colore di una riga del confronto saldi sotto un conto collegato.
Color coloreRigaConfronto(String riga) => riga == 'I saldi coincidono.'
    ? Colori.positivo
    : riga.startsWith('Differenza')
    ? Colori.avviso
    : riga.startsWith('In attesa di') || riga.startsWith('In sospeso')
    ? Colori.accento
    : Colori.testoTenue;

/// Prima volta: quanti giorni indietro si scaricano.
const giorniPrimoScarico = 90;

/// Sovrapposizione con l'ultimo scarico, per i movimenti contabilizzati in
/// ritardo.
const giorniSovrapposizione = 5;

/// Nome del conto dell'app nelle scelte delle banche: i conti fuori budget
/// lo dicono.
String nomeContoBanca(Conto c) =>
    c.fuoriBudget ? '${c.nome} (fuori budget)' : c.nome;

class SchermataBanche extends StatefulWidget {
  const SchermataBanche({super.key});

  @override
  State<SchermataBanche> createState() => _SchermataBancheState();
}

class _SchermataBancheState extends State<SchermataBanche> {
  final _idApp = TextEditingController();
  bool _chiavePresente = false;
  bool _pronto = false;
  String? _occupato;

  /// Cambia quando si modificano le impostazioni che stanno nel portachiavi.
  int _versione = 0;

  @override
  void initState() {
    super.initState();
    _caricaCredenziali();
  }

  @override
  void dispose() {
    _idApp.dispose();
    super.dispose();
  }

  Future<void> _caricaCredenziali() async {
    String? id;
    String? pem;
    try {
      id = await segretiBanca.idApp();
      pem = await segretiBanca.chiavePem();
    } catch (_) {
      // Portachiavi non disponibile: lo si dice al primo salvataggio.
    }
    if (!mounted) return;
    setState(() {
      _idApp.text = id ?? '';
      _chiavePresente = pem != null;
      _pronto = true;
    });
  }

  /// Errore in una finestra che resta aperta finché non si chiude, con il
  /// testo selezionabile e il pulsante «Copia». Va anche nel terminale.
  Future<bool> _errore(
    String testo, {
    List<String> daRinnovare = const [],
  }) async {
    if (!mounted) return false;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return mostraProblemaBanca(context, testo, daRinnovare: daRinnovare);
  }

  void _avvisa(String testo) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(testo)));
  }

  Future<void> _lavora(String cosa, Future<void> Function() lavoro) async {
    if (_occupato != null) return;
    setState(() => _occupato = cosa);
    try {
      await lavoro();
    } on ErroreBanca catch (e) {
      await _errore(e.messaggio);
    } catch (e) {
      await _errore('Non riuscito: $e');
    } finally {
      if (mounted) setState(() => _occupato = null);
    }
  }

  Future<void> _salvaIdApp() => _lavora('Salvo…', () async {
    final id = _idApp.text.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const ErroreBanca(
        'L\'Application ID è un codice come 1a2b3c4d-5e6f-…: controllalo.',
      );
    }
    await segretiBanca.salvaIdApp(id);
    _avvisa('Application ID salvato nel portachiavi.');
  });

  Future<void> _importaChiave() => _lavora('Importo la chiave…', () async {
    final file = await FilePicker.pickFiles(
      dialogTitle: 'Scegli la chiave privata (.pem) di Enable Banking',
      type: FileType.any,
    );
    if (file.isEmpty) return;
    final testo = utf8.decode(
      await file.first.readAsBytes(),
      allowMalformed: true,
    );
    leggiChiavePem(testo); // Controlla che sia una chiave valida.
    await segretiBanca.salvaChiavePem(testo);
    // Il nome del file è di solito l'id dell'app.
    final nome = file.first.name.replaceAll(RegExp(r'\.pem$'), '');
    if (_idApp.text.trim().isEmpty &&
        RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(nome)) {
      _idApp.text = nome;
      await segretiBanca.salvaIdApp(nome);
    }
    setState(() => _chiavePresente = true);
    _avvisa('Chiave salvata nel portachiavi. Il file si può togliere dal PC.');
  });

  Future<void> _rimuoviCredenziali() => _lavora('Rimuovo…', () async {
    await segretiBanca.eliminaCredenziali();
    setState(() {
      _idApp.clear();
      _chiavePresente = false;
    });
    _avvisa('Credenziali tolte da questo dispositivo.');
  });

  Future<EnableBanking> _client() => clientBanca();

  /// Chiede quale banca collegare.
  Future<String?> _scegliBanca() => showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Quale banca colleghi?'),
      children: [
        for (final b in bancheCollegabili)
          SimpleDialogOption(
            key: Key('banca-$b'),
            onPressed: () => Navigator.pop(context, b),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(b),
            ),
          ),
      ],
    ),
  );

  /// Sceglie la banca e ne collega i conti.
  Future<void> _collegaBanca() async {
    if (_occupato != null) return;
    final banca = await _scegliBanca();
    if (banca == null || !mounted) return;
    await _collega(banca);
  }

  /// Collega (o ricollega, per rinnovare il consenso) i conti della banca
  /// [nome].
  Future<void> _collega(String nome) => _lavora('Collego…', () async {
    final db = StatoApp.leggi(context).db;
    final client = await _client();
    final banca = await client.trovaBanca(nome);
    var durata = banca.durata ?? const Duration(days: 90);
    if (durata > const Duration(days: 180)) {
      durata = const Duration(days: 180);
    }
    final scadenza = DateTime.now().add(durata - const Duration(minutes: 10));
    final stato = statoCasuale();
    final url = await client.avviaAutorizzazione(
      banca: banca.nome,
      stato: stato,
      scadenza: scadenza,
    );
    await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    final incollato = await _chiediCodice(banca.nome);
    if (incollato == null) return;
    final codice = codiceDaIncollato(incollato, statoAtteso: stato);
    final sessione = await client.creaSessione(codice);
    if (sessione.conti.isEmpty) {
      throw const ErroreBanca('La banca non ha restituito conti.');
    }
    final esistenti = {
      for (final c in await db.elencoCollegamentiBanca()) c.id: c,
    };
    // Anche i conti fuori budget: i loro movimenti non toccano il budget.
    final conti = [for (final s in await db.saldiConti()) s.conto];
    if (!mounted) return;
    final scelte = await _abbina(sessione.conti, conti, esistenti);
    if (scelte == null) return;
    var collegati = 0;
    for (final c in sessione.conti) {
      final contoId = scelte[c.hash];
      if (contoId == null) continue;
      await db.salvaCollegamentoBanca(
        uid: c.hash,
        contoId: contoId,
        banca: banca.nome,
        descrizione: c.descrizione,
        scadenzaConsenso: sessione.scadenza,
      );
      await segretiBanca.salvaSessione(c.hash, (
        sessione: sessione.id,
        uid: c.uid,
      ));
      collegati++;
    }
    _avvisa(
      collegati == 0
          ? 'Nessun conto collegato.'
          : 'Collegat${collegati == 1 ? 'o 1 conto' : 'i $collegati conti'}: '
                'premi «Aggiorna dalla banca» per scaricare i movimenti.',
    );
  });

  Future<String?> _chiediCodice(String banca) =>
      chiediCodiceBanca(context, banca);

  /// Per ogni conto della banca, il conto dell'app (o nessuno).
  Future<Map<String, String?>?> _abbina(
    List<ContoBanca> contiBanca,
    List<Conto> conti,
    Map<String, CollegamentoBanca> esistenti,
  ) {
    final scelte = <String, String?>{
      for (final c in contiBanca)
        c.hash:
            esistenti[c.hash]?.contoId ??
            (contiBanca.length == 1 && conti.length == 1
                ? conti.first.id
                : null),
    };
    return showDialog<Map<String, String?>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, aggiorna) => AlertDialog(
          title: const Text('A quale conto corrispondono?'),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final c in contiBanca)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String?>(
                      initialValue: scelte[c.hash],
                      isExpanded: true,
                      decoration: InputDecoration(labelText: c.descrizione),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Non collegare'),
                        ),
                        for (final conto in conti)
                          DropdownMenuItem(
                            value: conto.id,
                            child: Text(nomeContoBanca(conto)),
                          ),
                      ],
                      onChanged: (v) => aggiorna(() => scelte[c.hash] = v),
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
              onPressed: () => Navigator.pop(context, scelte),
              child: const Text('Collega'),
            ),
          ],
        ),
      ),
    );
  }

  /// Prima del primo scarico chiede da quando importare; `false` se si
  /// annulla.
  Future<bool> _chiediInizio(CollegamentoBanca c) async {
    final db = StatoApp.leggi(context).db;
    final scelta = await scegliDataInizio(context, c);
    if (scelta == null) return false;
    await db.impostaDataInizio(c.id, scelta.data);
    return true;
  }

  Future<void> _aggiorna(List<CollegamentoBanca> scelti) async {
    if (_occupato != null) return;
    for (final c in scelti) {
      if (c.ultimoScarico == null && !c.inizioScelto) {
        if (!await _chiediInizio(c)) return;
      }
    }
    if (!mounted) return;
    final db = StatoApp.leggi(context).db;
    // Riletti: la data di partenza può essere appena cambiata.
    final ids = {for (final c in scelti) c.id};
    final collegamenti = [
      for (final c in await db.elencoCollegamentiBanca())
        if (ids.contains(c.id)) c,
    ];
    await _scarica(collegamenti);
  }

  Future<void> _scarica(List<CollegamentoBanca> collegamenti) async {
    var daRinnovare = const <String>[];
    await _lavora('Scarico i movimenti…', () async {
      final esito = await StatoApp.leggi(context).aggiornatoreBanche
          .scarica(StatoApp.leggi(context).db, collegamenti);
      if (esito == null) return;
      if (esito.problemi.isEmpty) {
        _avvisa(esito.riepilogo);
      } else if (await _errore(
        esito.riepilogo,
        daRinnovare: esito.daRinnovare,
      )) {
        daRinnovare = esito.daRinnovare;
      }
    });
    // Una banca alla volta, a scarico finito: ognuna apre il proprio consenso.
    for (final banca in daRinnovare) {
      if (!mounted) return;
      await _collega(banca);
    }
  }

  /// Sposta il collegamento [c] su un altro conto dell'app, anche fuori
  /// budget. Le transazioni già scaricate restano dove sono; il prossimo
  /// scarico chiede di nuovo la data di partenza.
  Future<void> _cambiaConto(CollegamentoBanca c) async {
    if (_occupato != null) return;
    final db = StatoApp.leggi(context).db;
    final conti = [for (final s in await db.saldiConti()) s.conto];
    if (!mounted) return;
    final scelte = await _abbina(
      [ContoBanca(uid: '', hash: c.id, descrizione: c.descrizione)],
      conti,
      {c.id: c},
    );
    final contoId = scelte?[c.id];
    if (contoId == null || contoId == c.contoId) return;
    await _lavora('Salvo…', () async {
      await db.salvaCollegamentoBanca(
        uid: c.id,
        contoId: contoId,
        banca: c.banca,
        descrizione: c.descrizione,
        scadenzaConsenso: c.scadenzaConsenso,
      );
      final nome = conti.firstWhere((x) => x.id == contoId).nome;
      _avvisa(
        '${c.descrizione} ora va in $nome: al prossimo scarico scegli da '
        'quando importare.',
      );
    });
  }

  /// Sceglie i conti dell'app che sulla banca stanno dentro questo conto.
  Future<void> _cambiaAccantonati(CollegamentoBanca c) async {
    final db = StatoApp.leggi(context).db;
    final altri = [
      for (final s in await db.saldiConti())
        if (s.conto.id != c.contoId) s.conto,
    ];
    if (!mounted) return;
    if (altri.isEmpty) {
      _avvisa('Non ci sono altri conti aperti in DuckySaving.');
      return;
    }
    final scelti = {...await segretiBanca.accantonati(c.id)};
    if (!mounted) return;
    final nuovi = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, aggiorna) => AlertDialog(
          title: const Text('Conti di accantonamento'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Segna i conti di DuckySaving che sulla banca sono '
                    'portafogli dentro questo conto: il loro saldo si somma '
                    'nel confronto.',
                  ),
                  for (final conto in altri)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: scelti.contains(conto.id),
                      title: Text(conto.nome),
                      onChanged: (v) => aggiorna(() {
                        if (v == true) {
                          scelti.add(conto.id);
                        } else {
                          scelti.remove(conto.id);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, scelti),
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
    if (nuovi == null) return;
    await segretiBanca.salvaAccantonati(c.id, nuovi.toList());
    if (!mounted) return;
    setState(() => _versione++);
  }

  Future<void> _cambiaInizio(CollegamentoBanca c) async {
    if (await _chiediInizio(c)) {
      _avvisa('Data di partenza salvata: vale dal prossimo scarico.');
    }
  }

  Future<void> _scollega(CollegamentoBanca c) => _lavora('Scollego…', () async {
    final db = StatoApp.leggi(context).db;
    final s = await segretiBanca.sessione(c.id);
    await segretiBanca.eliminaSessione(c.id);
    await segretiBanca.eliminaSaldi(c.id);
    await segretiBanca.salvaSospesi(c.id, const []);
    await segretiBanca.salvaAccantonati(c.id, const []);
    await segretiBanca.impostaDaRinnovare(c.id, false);
    await db.eliminaCollegamentoBanca(c.id);
    // Gli altri conti della stessa banca possono usare la stessa sessione:
    // si chiude solo se non serve più.
    var condivisa = false;
    for (final altro in await db.elencoCollegamentiBanca()) {
      if ((await segretiBanca.sessione(altro.id))?.sessione == s?.sessione) {
        condivisa = true;
      }
    }
    if (s != null && !condivisa) {
      try {
        await (await _client()).chiudiSessione(s.sessione);
      } catch (_) {
        // Senza rete o sessione già chiusa: scade da sola.
      }
    }
    _avvisa('${c.descrizione} scollegato. Le transazioni restano.');
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, vincoli) {
        final largo = vincoli.maxWidth >= 640;
        // Aperta sopra la shell (telefono) serve la freccia indietro.
        final apertaSopra = Navigator.of(context).canPop();
        return Scaffold(
          appBar: largo && !apertaSopra
              ? null
              : AppBar(
                  title: Text(
                    'Banche',
                    style: stile(dimensione: 20, peso: 700, titolo: true),
                  ),
                ),
          body: !_pronto
              ? const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Caricamento in corso',
                  ),
                )
              : ListView(
                  padding: largo
                      ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
                      : const EdgeInsets.all(16),
                  children: [
                    if (largo) ...[
                      Text(
                        'Banche',
                        style: stile(dimensione: 26, peso: 700, titolo: true),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_occupato != null) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 4),
                      Text(_occupato!),
                      const SizedBox(height: 12),
                    ],
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _credenziali(),
                          const SizedBox(height: 24),
                          _collegamenti(),
                          const SizedBox(height: 24),
                          const _Storico(),
                          const SizedBox(height: 24),
                          const _DaAbbinare(),
                          const SizedBox(height: 24),
                          const _DaCategorizzare(),
                          const SizedBox(height: 24),
                          const _Regole(),
                          const SizedBox(height: 24),
                          const _Doppioni(),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _titolo(String testo) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(testo, style: stile(dimensione: 18, peso: 700, titolo: true)),
  );

  Widget _credenziali() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _titolo('Credenziali di Enable Banking'),
      Text(
        'Restano nel portachiavi di questo dispositivo: non vanno nel budget '
        'né su Dropbox.',
        style: stile(dimensione: 13, colore: Colori.testoTenue),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _idApp,
              decoration: const InputDecoration(labelText: 'Application ID'),
              onSubmitted: (_) => _salvaIdApp(),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: _salvaIdApp, child: const Text('Salva')),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            _chiavePresente
                ? 'Chiave privata: presente'
                : 'Chiave privata: manca',
            style: _chiavePresente
                ? null
                : const TextStyle(color: Colori.errore),
          ),
          OutlinedButton(
            onPressed: _importaChiave,
            child: Text(
              _chiavePresente ? 'Sostituisci la chiave' : 'Importa chiave .pem',
            ),
          ),
          if (_chiavePresente || _idApp.text.isNotEmpty)
            TextButton(
              onPressed: _rimuoviCredenziali,
              child: const Text('Rimuovi le credenziali'),
            ),
        ],
      ),
    ],
  );

  Widget _collegamenti() => ListenableBuilder(
    listenable: StatoApp.leggi(context).aggiornatoreBanche,
    builder: (context, _) => _elencoCollegamenti(),
  );

  Widget _elencoCollegamenti() => Osserva<_DatiCollegamenti>(
    // Si ricarica a ogni giro di scarico: l'esito sta nel portachiavi e non
    // fa cambiare il database.
    chiave: (StatoApp.leggi(context).aggiornatoreBanche.quando, _versione),
    carica: (db) async {
      final collegamenti = await db.elencoCollegamentiBanca();
      final saldiApp = {
        for (final s in [
          ...await db.saldiConti(),
          ...await db.saldiConti(chiusi: true),
        ])
          s.conto.id: s.saldo,
      };
      return _DatiCollegamenti(
        collegamenti,
        {for (final c in await db.select(db.conti).get()) c.id: c},
        saldiApp,
        {for (final c in collegamenti) c.id: await segretiBanca.saldi(c.id)},
        {
          for (final c in collegamenti)
            c.contoId: await db.movimentiInAttesaBanca(c.contoId),
        },
        {
          for (final c in collegamenti)
            c.id: await segretiBanca.sessione(c.id) != null,
        },
        {
          for (final c in collegamenti)
            c.id: await segretiBanca.daRinnovare(c.id),
        },
        {
          for (final c in collegamenti)
            c.id: await segretiBanca.accantonati(c.id),
        },
        {for (final c in collegamenti) c.id: await segretiBanca.sospesi(c.id)},
        {
          for (final c in collegamenti)
            c.id: await segretiBanca.nonInEuro(c.id),
        },
        {
          for (final c in collegamenti)
            c.id: await segretiBanca.erroreScarico(c.id),
        },
      );
    },
    builder: (context, dati) {
      final collegamenti = dati.collegamenti, conti = dati.conti;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titolo('Conti collegati'),
          if (collegamenti.isEmpty)
            const Text(
              'Nessun conto collegato. Collega una banca (ING, Webank…) per '
              'scaricare i movimenti nel conto che scegli.',
            ),
          if (collegamenti.isNotEmpty)
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (da, a) async {
                final ids = [for (final c in collegamenti) c.id];
                ids.insert(a, ids.removeAt(da));
                await StatoApp.leggi(context).db.riordinaCollegamenti(ids);
                if (mounted) setState(() => _versione++);
              },
              children: [
                for (final (i, c) in collegamenti.indexed)
                  _RigaCollegamento(
                    key: ValueKey('collegamento-${c.id}'),
                    posizione: i,
                    collegamento: c,
                    sospesi: testoInSospeso(dati.sospesi[c.id] ?? const []),
                    confronto: testoConfrontoSaldo(
                      dati.saldiBanca[c.id],
                      dati.saldiApp[c.contoId] ?? 0,
                      inAttesa: dati.inAttesa[c.contoId] ?? const [],
                      accantonati: [
                        for (final id
                            in dati.accantonati[c.id] ?? const <String>[])
                          if (conti[id] != null)
                            ContoAccantonato(
                              nome: conti[id]!.nome,
                              saldo: dati.saldiApp[id] ?? 0,
                            ),
                      ],
                    ),
                    nomeConto: conti[c.contoId] == null
                        ? '?'
                        : nomeContoBanca(conti[c.contoId]!),
                    sessionePresente: dati.sessioni[c.id] ?? false,
                    consensoRifiutato: dati.daRinnovare[c.id] ?? false,
                    nonInEuro: dati.nonInEuro[c.id] ?? 0,
                    erroreScarico: dati.erroriScarico[c.id],
                    aggiorna: () => _aggiorna([c]),
                    rinnova: () => _collega(c.banca),
                    scollega: () => _scollega(c),
                    cambiaInizio: () => _cambiaInizio(c),
                    cambiaConto: () => _cambiaConto(c),
                    cambiaAccantonati: () => _cambiaAccantonati(c),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _collegaBanca,
                child: const Text('Collega banca'),
              ),
              if (collegamenti.isNotEmpty)
                OutlinedButton(
                  onPressed: () => _aggiorna(collegamenti),
                  child: const Text('Aggiorna dalla banca'),
                ),
            ],
          ),
        ],
      );
    },
  );
}
