// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermata "Banche": credenziali di Enable Banking, collegamento delle banche,
/// scarico dei movimenti, movimenti da categorizzare e regole (BANCHE.md).
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../banche/enable_banking.dart';
import '../../banche/portachiavi.dart';
import '../../banche/sessione_condivisa.dart';
import '../../dati/protezione.dart' show CartellaCifrata;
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
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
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
Color coloreRigaConfronto(AppLocalizations l, String riga) =>
    riga == l.bnSaldiCoincidono
    ? Colori.positivo
    : riga.startsWith(l.bnEtichettaDifferenza)
    ? Colori.avviso
    : riga.startsWith(l.bnInAttesaAccredito) ||
          riga.startsWith(l.bnInAttesaAddebito) ||
          riga.startsWith(l.bnInSospesoBanca)
    ? Colori.accento
    : Colori.testoTenue;

/// Prima volta: quanti giorni indietro si scaricano.
const giorniPrimoScarico = 90;

/// Sovrapposizione con l'ultimo scarico, per i movimenti contabilizzati in
/// ritardo.
const giorniSovrapposizione = 5;

/// Nome del conto dell'app nelle scelte delle banche: i conti fuori budget
/// lo dicono.
String nomeContoBanca(AppLocalizations l, Conto c) =>
    c.fuoriBudget ? l.bnNomeFuoriBudget(c.nome) : c.nome;

class SchermataBanche extends StatefulWidget {
  const SchermataBanche({super.key});

  @override
  State<SchermataBanche> createState() => _SchermataBancheState();
}

class _SchermataBancheState extends State<SchermataBanche> {
  final _idApp = TextEditingController();
  final _ritorno = TextEditingController();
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
    _ritorno.dispose();
    super.dispose();
  }

  Future<void> _caricaCredenziali() async {
    String? id;
    String? pem;
    var ritorno = '';
    try {
      ritorno = await segretiBanca.indirizzoRitorno();
      id = await segretiBanca.idApp();
      pem = await segretiBanca.chiavePem();
    } catch (_) {
      // Portachiavi non disponibile: lo si dice al primo salvataggio.
    }
    if (!mounted) return;
    setState(() {
      _idApp.text = id ?? '';
      _ritorno.text = ritorno;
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
      if (mounted) await _errore(context.l.bnNonRiuscito('$e'));
    } finally {
      if (mounted) setState(() => _occupato = null);
    }
  }

  Future<void> _salvaIdApp() => _lavora(context.l.bnSalvo, () async {
    final l = context.l;
    final id = _idApp.text.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw ErroreBanca(l.bnAppIdNonValido);
    }
    await segretiBanca.salvaIdApp(id);
    _avvisa(l.bnAppIdSalvato);
  });

  Future<void> _salvaRitorno() => _lavora(context.l.bnSalvo, () async {
    final l = context.l;
    try {
      await segretiBanca.salvaIndirizzoRitorno(_ritorno.text);
    } on FormatException {
      throw ErroreBanca(l.bnRitornoNonValido);
    }
    _ritorno.text = await segretiBanca.indirizzoRitorno();
    _avvisa(l.bnRitornoSalvato);
  });

  Future<void> _ripristinaRitorno() => _lavora(context.l.bnSalvo, () async {
    final l = context.l;
    await segretiBanca.ripristinaIndirizzoRitorno();
    _ritorno.text = await segretiBanca.indirizzoRitorno();
    _avvisa(l.bnRitornoRipristinato);
  });

  Future<void> _importaChiave() => _lavora(context.l.bnImportoChiave, () async {
    final l = context.l;
    final file = await FilePicker.pickFiles(
      dialogTitle: l.bnScegliChiave,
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
    _avvisa(l.bnChiaveSalvata);
  });

  Future<void> _rimuoviCredenziali() => _lavora(context.l.bnRimuovo, () async {
    final l = context.l;
    await segretiBanca.eliminaCredenziali();
    setState(() {
      _idApp.clear();
      _chiavePresente = false;
    });
    _avvisa(l.bnCredenzialiTolte);
  });

  Future<EnableBanking> _client() => clientBanca();

  /// Chiede quale banca collegare.
  Future<String?> _scegliBanca() => showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(context.l.bnQualeBanca),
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
  Future<void> _collega(String nome) => _lavora(context.l.bnCollego, () async {
    final l = context.l;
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
      redirect: await segretiBanca.indirizzoRitorno(),
    );
    await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    final incollato = await _chiediCodice(banca.nome);
    if (incollato == null) return;
    final codice = codiceDaIncollato(incollato, statoAtteso: stato);
    final sessione = await client.creaSessione(codice);
    if (sessione.conti.isEmpty) {
      throw ErroreBanca(l.bnNessunContoRestituito);
    }
    final esistenti = {
      for (final c in await db.elencoCollegamentiBanca()) c.id: c,
    };
    // Anche i conti fuori budget: i loro movimenti non toccano il budget.
    final conti = [for (final s in await db.saldiConti()) s.conto];
    if (!mounted) return;
    final app = StatoApp.leggi(context);
    final scelte = await _abbina(sessione.conti, conti, esistenti);
    if (scelte == null) return;
    var collegati = 0;
    final condivisa = await app.sessioneCondivisa();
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
      final creata = DateTime.now();
      await segretiBanca.salvaSessione(c.hash, (
        sessione: sessione.id,
        uid: c.uid,
      ), creata: creata);
      try {
        await condivisa?.pubblica(
          c.hash,
          (sessione: sessione.id, uid: c.uid),
          banca: banca.nome,
          scadenza: sessione.scadenza,
          creata: creata,
        );
      } catch (e) {
        // Cartella non raggiungibile: il collegamento vale comunque qui.
        debugPrint('Sessione condivisa non pubblicata: $e');
      }
      collegati++;
    }
    _avvisa(
      collegati == 0 ? l.bnNessunContoCollegato : l.bnCollegatiN(collegati),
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
          title: Text(context.l.bnACheContoCorrispondono),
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
                        DropdownMenuItem(
                          value: null,
                          child: Text(context.l.bnNonCollegare),
                        ),
                        for (final conto in conti)
                          DropdownMenuItem(
                            value: conto.id,
                            child: Text(nomeContoBanca(context.l, conto)),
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
              child: Text(context.l.annulla),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, scelte),
              child: Text(context.l.bnCollega),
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
    await _lavora(context.l.bnScaricoMovimenti, () async {
      final l = context.l;
      final stato = StatoApp.leggi(context);
      final esito = await stato.aggiornatoreBanche.scarica(
        stato.db,
        collegamenti,
        l,
        condivisa: await stato.sessioneCondivisa(),
      );
      if (esito == null) return;
      if (esito.problemi.isEmpty) {
        _avvisa(esito.riepilogo(l));
      } else if (await _errore(
        esito.riepilogo(l),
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
    if (contoId == null || contoId == c.contoId || !mounted) return;
    await _lavora(context.l.bnSalvo, () async {
      final l = context.l;
      await db.salvaCollegamentoBanca(
        uid: c.id,
        contoId: contoId,
        banca: c.banca,
        descrizione: c.descrizione,
        scadenzaConsenso: c.scadenzaConsenso,
      );
      final nome = conti.firstWhere((x) => x.id == contoId).nome;
      _avvisa(l.bnContoCambiato(c.descrizione, nome));
    });
  }

  /// Conti di accantonamento del collegamento: dal budget, o dal vecchio
  /// elenco del portachiavi se nel budget non è mai stato scelto.
  Future<List<String>> _accantonatiDi(CollegamentoBanca c) async {
    final salvati = c.accantonati;
    if (salvati == null) return segretiBanca.accantonati(c.id);
    try {
      final m = jsonDecode(salvati);
      return [if (m is List) ...m.whereType<String>()];
    } catch (_) {
      return const [];
    }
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
      _avvisa(context.l.bnNessunAltroConto);
      return;
    }
    final scelti = {...await _accantonatiDi(c)};
    if (!mounted) return;
    final nuovi = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, aggiorna) => AlertDialog(
          title: Text(context.l.bnContiAccantonamento),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l.bnAccantonamentoSpiega),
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
              child: Text(context.l.annulla),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, scelti),
              child: Text(context.l.salva),
            ),
          ],
        ),
      ),
    );
    if (nuovi == null) return;
    await db.salvaAccantonatiBanca(c.id, nuovi.toList());
    if (!mounted) return;
    setState(() => _versione++);
  }

  Future<void> _cambiaInizio(CollegamentoBanca c) async {
    if (await _chiediInizio(c) && mounted) {
      _avvisa(context.l.bnDataPartenzaSalvata);
    }
  }

  Future<void> _scollega(CollegamentoBanca c) => _lavora(
    context.l.bnScollego,
    () async {
      final l = context.l;
      final stato = StatoApp.leggi(context);
      final db = stato.db;
      final s = await segretiBanca.sessione(c.id);
      await segretiBanca.eliminaSessione(c.id);
      try {
        await (await stato.sessioneCondivisa())?.rimuovi(c.id);
      } catch (e) {
        debugPrint('Sessione condivisa non rimossa: $e');
      }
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
      _avvisa(l.bnScollegato(c.descrizione));
    },
  );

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
                    context.l.sezioneBanche,
                    style: stile(dimensione: 20, peso: 700, titolo: true),
                  ),
                ),
          body: !_pronto
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: context.l.caricamentoInCorso,
                  ),
                )
              : ListView(
                  padding: largo
                      ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
                      : const EdgeInsets.all(16),
                  children: [
                    if (largo) ...[
                      Text(
                        context.l.sezioneBanche,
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
                          _condivisione(),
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
      _titolo(context.l.bnCredenzialiTitolo),
      Text(
        context.l.bnCredenzialiSpiega,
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
          TextButton(onPressed: _salvaIdApp, child: Text(context.l.salva)),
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
                ? context.l.bnChiavePresente
                : context.l.bnChiaveManca,
            style: _chiavePresente ? null : TextStyle(color: Colori.errore),
          ),
          OutlinedButton(
            onPressed: _importaChiave,
            child: Text(
              _chiavePresente
                  ? context.l.bnSostituisciChiave
                  : context.l.bnImportaChiavePem,
            ),
          ),
          if (_chiavePresente || _idApp.text.isNotEmpty)
            TextButton(
              onPressed: _rimuoviCredenziali,
              child: Text(context.l.bnRimuoviCredenziali),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text(context.l.bnRitornoTitolo, style: stile(dimensione: 14, peso: 700)),
      Text(
        context.l.bnRitornoSpiega,
        style: stile(dimensione: 13, colore: Colori.testoTenue),
      ),
      const SizedBox(height: 8),
      TextField(
        key: const Key('indirizzo-ritorno'),
        controller: _ritorno,
        decoration: InputDecoration(labelText: context.l.bnRitornoEtichetta),
        onSubmitted: (_) => _salvaRitorno(),
      ),
      Wrap(
        spacing: 8,
        children: [
          TextButton(
            key: const Key('salva-ritorno'),
            onPressed: _salvaRitorno,
            child: Text(context.l.salva),
          ),
          TextButton(
            key: const Key('ripristina-ritorno'),
            onPressed: _ripristinaRitorno,
            child: Text(context.l.bnRitornoRipristina),
          ),
        ],
      ),
    ],
  );

  /// Opzione «Condividi la sessione tra i miei dispositivi» (voce 74).
  Widget _condivisione() => FutureBuilder<(SessioneCondivisa?, bool)>(
    key: ValueKey('condivisione-$_versione'),
    future: () async {
      final c = await StatoApp.leggi(context).sessioneCondivisa();
      return (c, c != null && await c.attiva());
    }(),
    builder: (context, snap) {
      final c = snap.data?.$1;
      final attiva = snap.data?.$2 ?? false;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titolo(context.l.bnCondividiTitolo),
          Text(
            context.l.bnCondividiSpiega,
            style: stile(dimensione: 13, colore: Colori.testoTenue),
          ),
          SwitchListTile(
            key: const Key('condividi-sessione'),
            contentPadding: EdgeInsets.zero,
            title: Text(context.l.bnCondividiEtichetta),
            subtitle: snap.hasData && c == null
                ? Text(context.l.bnCondividiServeSinc)
                : null,
            value: attiva,
            onChanged: c == null ? null : (v) => _condividi(c, v),
          ),
        ],
      );
    },
  );

  Future<void> _condividi(SessioneCondivisa c, bool accendi) async {
    final l = context.l;
    if (accendi) {
      final chiaro = c.cartella is! CartellaCifrata;
      if (!await _confermaCondivisione(chiaro)) return;
    } else if (!await _confermaSpegnimento()) {
      return;
    }
    await _lavora(l.bnSalvo, () async {
      if (accendi) {
        final db = StatoApp.leggi(context).db;
        await c.accendi(segretiBanca, [
          for (final x in await db.elencoCollegamentiBanca())
            (id: x.id, banca: x.banca, scadenza: x.scadenzaConsenso),
        ]);
        _avvisa(l.bnCondividiAttivata);
      } else {
        await c.spegni();
        _avvisa(l.bnCondividiSpenta);
      }
    });
    if (mounted) setState(() => _versione++);
  }

  /// Conferma dello spegnimento: i file si cancellano, ma Dropbox può tenere
  /// le versioni precedenti (DECISIONI.md, voce 74).
  Future<bool> _confermaSpegnimento() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l.bnCondividiSpegniTitolo),
        content: Text(
          context.l.bnCondividiSpegniAvviso,
          key: const Key('avviso-spegnimento'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l.annulla),
          ),
          FilledButton(
            key: const Key('conferma-spegnimento'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l.bnCondividiSpegniConferma),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Avviso con «Ho capito» esplicito; senza password il testo è più duro e
  /// la conferma dice che la sessione sarà in chiaro.
  Future<bool> _confermaCondivisione(bool chiaro) async {
    var capito = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, aggiorna) => AlertDialog(
          title: Text(context.l.bnCondividiAvvisoTitolo),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chiaro
                        ? context.l.bnCondividiAvvisoChiaro
                        : context.l.bnCondividiAvvisoProtetto,
                    key: const Key('avviso-condivisione'),
                    style: chiaro ? TextStyle(color: Colori.errore) : null,
                  ),
                  CheckboxListTile(
                    key: const Key('ho-capito-condivisione'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: capito,
                    onChanged: (v) => aggiorna(() => capito = v ?? false),
                    title: Text(
                      chiaro
                          ? context.l.bnCondividiHoCapitoChiaro
                          : context.l.bnCondividiHoCapito,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l.annulla),
            ),
            FilledButton(
              key: const Key('conferma-condivisione'),
              onPressed: capito ? () => Navigator.pop(context, true) : null,
              child: Text(
                chiaro
                    ? context.l.bnCondividiConfermaChiaro
                    : context.l.bnCondividiConferma,
              ),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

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
        {
          for (final c in collegamenti)
            c.id:
                SaldiBanca.daJsonSalvato(c.saldi) ??
                await segretiBanca.saldi(c.id),
        },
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
        {for (final c in collegamenti) c.id: await _accantonatiDi(c)},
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
          _titolo(context.l.bnContiCollegati),
          if (collegamenti.isEmpty)
            Text(context.l.bnNessunContoCollegatoSpiega),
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
                    sospesi: testoInSospeso(
                      context.l,
                      dati.sospesi[c.id] ?? const [],
                    ),
                    confronto: testoConfrontoSaldo(
                      context.l,
                      dati.saldiBanca[c.id],
                      dati.saldiApp[c.contoId] ?? 0,
                      inAttesa: dati.inAttesa[c.contoId] ?? const [],
                      sospesi: dati.sospesi[c.id] ?? const [],
                      ora: DateTime.now(),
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
                        : nomeContoBanca(context.l, conti[c.contoId]!),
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
                child: Text(context.l.bnCollegaBanca),
              ),
              if (collegamenti.isNotEmpty)
                OutlinedButton(
                  onPressed: () => _aggiorna(collegamenti),
                  child: Text(context.l.bnAggiornaDallaBanca),
                ),
            ],
          ),
        ],
      );
    },
  );
}
