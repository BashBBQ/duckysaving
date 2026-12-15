/// Importazione da foglio di calcolo: scelta del foglio, delle colonne e del
/// conto, anteprima con doppioni e riepilogo, poi importazione.
library;

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../importa/foglio.dart';
import '../../importa/importa_foglio.dart';
import '../../importa/tabella.dart';
import '../../l10n/contesto.dart';
import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Valore del menu dei conti che sta per "Nuovo conto…".
const _nuovoConto = '';

/// Righe mostrate nell'anteprima prima di "Mostra tutte".
const _righeAnteprima = 100;

class SchermataFoglio extends StatefulWidget {
  const SchermataFoglio({
    super.key,
    required this.origine,
    required this.fogli,
  });

  /// Nome del file o "Foglio Google".
  final String origine;
  final List<Foglio> fogli;

  @override
  State<SchermataFoglio> createState() => _SchermataFoglioState();
}

class _SchermataFoglioState extends State<SchermataFoglio> {
  late int _foglio = _foglioIniziale();
  late Mappatura _mappatura = proponiMappatura(_corrente);
  List<Conto> _conti = const [];

  /// Conto per le righe senza conto: un id, [_nuovoConto] o `null`.
  String? _conto;
  final _nomeNuovoConto = TextEditingController();
  Mese _mese = Mese.di(DateTime.now());
  AnteprimaImportazione? _anteprima;
  bool _tutte = false;
  bool _inCorso = false;
  String? _errore;

  /// Contatore per ignorare le anteprime superate da una più recente.
  int _versione = 0;

  Foglio get _corrente => widget.fogli[_foglio];

  /// Il primo foglio con colonne riconosciute, altrimenti il primo.
  int _foglioIniziale() {
    for (final (i, f) in widget.fogli.indexed) {
      if (proponiMappatura(f).intestazione >= 0) return i;
    }
    return 0;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _caricaConti());
  }

  @override
  void dispose() {
    _nomeNuovoConto.dispose();
    super.dispose();
  }

  DatabaseDuckySaving get _db => StatoApp.leggi(context).db;

  Future<void> _caricaConti() async {
    final conti =
        await (_db.select(_db.conti)
              ..where((c) => c.chiuso.equals(false))
              ..orderBy([(c) => OrderingTerm.asc(c.ordine)]))
            .get();
    if (!mounted) return;
    final stato = StatoApp.leggi(context);
    setState(() {
      _conti = conti;
      _conto = conti.any((c) => c.id == stato.contoId)
          ? stato.contoId
          : conti.firstOrNull?.id ?? _nuovoConto;
    });
    await _aggiorna();
  }

  Future<void> _aggiorna() async {
    final versione = ++_versione;
    final lettura = leggiFoglio(_corrente, _mappatura);
    final anteprima = await preparaImportazione(
      _db,
      lettura,
      contoId: _conto == _nuovoConto ? null : _conto,
      nuovoConto: _conto == _nuovoConto ? _nomeNuovoConto.text : null,
      mese: _mese,
    );
    if (!mounted || versione != _versione) return;
    setState(() {
      _anteprima = anteprima;
      _errore = null;
    });
  }

  void _cambia(VoidCallback modifica) {
    setState(() {
      modifica();
      _tutte = false;
    });
    _aggiorna();
  }

  Future<void> _importa() async {
    final anteprima = _anteprima;
    if (anteprima == null) return;
    final stato = StatoApp.leggi(context);
    final messaggio = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    final l = context.l;
    setState(() => _inCorso = true);
    final EsitoFoglio esito;
    try {
      esito = await importaFoglio(stato.db, anteprima);
    } catch (e) {
      if (mounted) {
        setState(() {
          _inCorso = false;
          _errore = l.impImportazioneNonRiuscita('$e');
        });
      }
      return;
    }
    final parti = [
      if (esito.transazioni > 0) l.impPTransazioni(esito.transazioni),
      if (esito.conti > 0) l.impPContiNuovi(esito.conti),
      if (esito.categorie > 0) l.impPCategorieNuove(esito.categorie),
      if (esito.assegnazioni > 0)
        l.impPImportiAssegnati(esito.assegnazioni, anteprima.mese.nome),
    ];
    if (anteprima.lettura.tipo == TipoFoglio.budget) {
      stato.mese = anteprima.mese;
      stato.sezione = Sezione.budget;
    } else {
      final conti = {for (final m in anteprima.scelti) m.contoId};
      if (conti.length == 1 && conti.first != null) {
        stato.apriConto(conti.first!);
      } else {
        stato.apriTuttiIConti();
      }
    }
    messaggio.showSnackBar(
      SnackBar(
        content: Text(
          parti.isEmpty
              ? l.impNienteDaImportare
              : l.impImportatiElenco(parti.join(', ')),
        ),
      ),
    );
    navigatore.pop(true);
  }

  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, vincoli) {
        final largo = vincoli.maxWidth >= 640;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              context.l.impTitoloDaFoglio,
              style: stile(dimensione: 20, peso: 700, titolo: true),
            ),
          ),
          body: ListView(
            padding: largo
                ? const EdgeInsets.fromLTRB(32, 8, 32, 32)
                : const EdgeInsets.all(16),
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _scheda([
                        _titolo(widget.origine),
                        ..._sceltaFoglio(largo),
                      ]),
                      const SizedBox(height: 16),
                      _scheda([
                        _titolo(context.l.impColonne),
                        ..._colonne(largo),
                      ]),
                      const SizedBox(height: 16),
                      _scheda([
                        _titolo(context.l.impAnteprima),
                        ..._sezioneAnteprima(),
                      ]),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _scheda(List<Widget> figli) => Card(
    color: Colori.bianco,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Colori.bordo),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: figli,
      ),
    ),
  );

  Widget _titolo(String testo) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      testo,
      overflow: TextOverflow.ellipsis,
      style: stile(dimensione: 18, peso: 700, titolo: true),
    ),
  );

  Widget _campo(String etichetta, Widget controllo, bool largo) {
    final testo = Text(etichetta, style: stile(peso: 600));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: largo
          ? Row(
              children: [
                SizedBox(width: 180, child: testo),
                Expanded(child: controllo),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [testo, const SizedBox(height: 4), controllo],
            ),
    );
  }

  Widget _menu<T>({
    required T valore,
    required List<(T, String)> voci,
    required ValueChanged<T> cambia,
    Key? key,
  }) => DropdownButtonFormField<T>(
    key: key,
    initialValue: valore,
    isExpanded: true,
    decoration: const InputDecoration(isDense: true),
    items: [
      for (final (v, testo) in voci)
        DropdownMenuItem(
          value: v,
          child: Text(testo, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => cambia(v as T),
  );

  List<Widget> _sceltaFoglio(bool largo) {
    final f = _corrente;
    final l = context.l;
    String anteprimaRiga(int r) {
      final celle = f.righe[r].where((c) => !c.isEmpty).take(4);
      return l.impRigaCelle(r + 1, celle.join(' · '));
    }

    return [
      if (widget.fogli.length > 1)
        _campo(
          l.impFoglio,
          _menu<int>(
            key: const ValueKey('foglio'),
            valore: _foglio,
            voci: [for (final (i, x) in widget.fogli.indexed) (i, x.nome)],
            cambia: (i) => _cambia(() {
              _foglio = i;
              _mappatura = proponiMappatura(_corrente);
            }),
          ),
          largo,
        ),
      _campo(
        l.impContiene,
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<TipoFoglio>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: TipoFoglio.transazioni,
                label: Text(l.impRigaTransazioni),
              ),
              ButtonSegment(
                value: TipoFoglio.budget,
                label: Text(l.impPianoBudget),
              ),
            ],
            selected: {_mappatura.tipo},
            onSelectionChanged: (s) => _cambia(() {
              final tipo = s.first;
              final campi = Campo.per(tipo);
              _mappatura = _mappatura.copiaCon(
                tipo: tipo,
                colonne: {
                  for (final MapEntry(:key, :value)
                      in _mappatura.colonne.entries)
                    if (campi.contains(key)) key: value,
                },
              );
            }),
          ),
        ),
        largo,
      ),
      _campo(
        l.impIntestazioni,
        _menu<int>(
          key: ValueKey('intestazione-$_foglio'),
          valore: _mappatura.intestazione,
          voci: [
            (-1, l.impNessunaIntestazione),
            for (var r = 0; r < f.righe.length && r < 20; r++)
              if (f.righe[r].any((c) => !c.isEmpty)) (r, anteprimaRiga(r)),
          ],
          cambia: (r) =>
              _cambia(() => _mappatura = _mappatura.copiaCon(intestazione: r)),
        ),
        largo,
      ),
    ];
  }

  List<Widget> _colonne(bool largo) {
    final f = _corrente;
    final l = context.l;
    final m = _mappatura;
    final transazioni = m.tipo == TipoFoglio.transazioni;
    final colonneConto = m.colonne.containsKey(Campo.conto);
    final mancante = m.mancante;
    return [
      Text(
        transazioni ? l.impColonneSpiegaTransazioni : l.impColonneSpiegaPiano,
        style: stile(dimensione: 13, colore: Colori.testoTenue),
      ),
      const SizedBox(height: 8),
      for (final campo in Campo.per(m.tipo))
        _campo(
          campo == Campo.importo && !transazioni
              ? l.impImportoMensile
              : campo.etichetta(l),
          _menu<int>(
            key: ValueKey('colonna-$_foglio-${m.tipo.name}-${campo.name}'),
            valore: m.colonne[campo] ?? -1,
            voci: [
              (-1, '—'),
              for (var c = 0; c < f.colonne; c++) (c, nomeColonna(l, f, m, c)),
            ],
            cambia: (c) => _cambia(
              () => _mappatura = m.conColonna(campo, c < 0 ? null : c),
            ),
          ),
          largo,
        ),
      if (transazioni && m.colonne.containsKey(Campo.importo))
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: m.usciteInPositivo,
          onChanged: (v) => _cambia(
            () => _mappatura = m.copiaCon(usciteInPositivo: v ?? false),
          ),
          title: Text(l.impUscitePositive, style: stile(dimensione: 14)),
          subtitle: Text(
            l.impUscitePositiveNota,
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          ),
        ),
      if (transazioni) ...[
        const Divider(height: 24),
        _campo(
          colonneConto ? l.impRigheSenzaConto : l.conto,
          _menu<String>(
            key: ValueKey('conto-${_conti.length}'),
            valore: _conto ?? _nuovoConto,
            voci: [
              for (final c in _conti) (c.id, c.nome),
              (_nuovoConto, l.impNuovoContoVoce),
            ],
            cambia: (c) => _cambia(() => _conto = c),
          ),
          largo,
        ),
        if (_conto == _nuovoConto)
          _campo(
            l.impNomeNuovoConto,
            TextField(
              controller: _nomeNuovoConto,
              decoration: InputDecoration(
                isDense: true,
                hintText: l.impNomeContoEsempio,
              ),
              onChanged: (_) => _aggiorna(),
            ),
            largo,
          ),
      ] else ...[
        const Divider(height: 24),
        _campo(
          l.impAssegnaNelMese,
          Row(
            children: [
              IconButton(
                tooltip: l.mesePrecedente,
                onPressed: () => _cambia(() => _mese = _mese.precedente),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(_mese.nome, style: stile(peso: 600)),
              IconButton(
                tooltip: l.meseSuccessivo,
                onPressed: () => _cambia(() => _mese = _mese.successivo),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          largo,
        ),
      ],
      if (mancante != null) ...[
        const SizedBox(height: 8),
        Text(
          mancante(l),
          style: stile(dimensione: 13, colore: const Color(0xFF8F3A0B)),
        ),
      ],
    ];
  }

  List<Widget> _sezioneAnteprima() {
    final a = _anteprima;
    final l = context.l;
    if (_mappatura.mancante != null) {
      return [
        Text(
          l.impScegliColonne,
          style: stile(dimensione: 14, colore: Colori.testoTenue),
        ),
      ];
    }
    if (a == null) return [const LinearProgressIndicator()];
    final transazioni = a.lettura.tipo == TipoFoglio.transazioni;
    final righe = transazioni
        ? [for (final m in a.movimenti) _rigaMovimento(m)]
        : [for (final v in a.voci) _rigaVoce(v)];
    final daMostrare = _tutte ? righe : righe.take(_righeAnteprima).toList();
    final scelti = a.scelti.length;
    final pronte = transazioni ? scelti : a.voci.length;
    return [
      ..._riepilogo(a),
      if (righe.isNotEmpty) ...[
        const SizedBox(height: 12),
        if (transazioni)
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => setState(() {
                  for (final m in a.movimenti) {
                    m.scelta = m.doppione == Corrispondenza.nessuna;
                  }
                }),
                child: Text(l.impSoloNuove),
              ),
              TextButton(
                onPressed: () => setState(() {
                  for (final m in a.movimenti) {
                    m.scelta = true;
                  }
                }),
                child: Text(l.impTutte),
              ),
              TextButton(
                onPressed: () => setState(() {
                  for (final m in a.movimenti) {
                    m.scelta = false;
                  }
                }),
                child: Text(l.impNessuna),
              ),
            ],
          ),
        const Divider(height: 1),
        ...daMostrare,
        if (daMostrare.length < righe.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _tutte = true),
              child: Text(l.impMostraTutte(righe.length)),
            ),
          ),
      ],
      if (_errore != null) ...[
        const SizedBox(height: 12),
        Text(
          _errore!,
          style: stile(dimensione: 13, colore: const Color(0xFF8F3A0B)),
        ),
      ],
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          onPressed: _inCorso || pronte == 0 ? null : _importa,
          child: Text(
            _inCorso
                ? l.impImportazioneInCorso
                : transazioni
                ? l.impImportaNTransazioni(scelti)
                : l.impImportaPiano(pronte),
          ),
        ),
      ),
    ];
  }

  List<Widget> _riepilogo(AnteprimaImportazione a) {
    final daCreare = a.daCreare;
    final l = context.l;
    final List<String> voci;
    if (a.lettura.tipo == TipoFoglio.transazioni) {
      final uguali = a.movimenti
          .where((m) => m.doppione == Corrispondenza.uguale)
          .length;
      final simili = a.movimenti
          .where((m) => m.doppione == Corrispondenza.simile)
          .length;
      final date = a.movimenti.map((m) => m.movimento.data).toList()..sort();
      voci = [
        l.impRiepTransazioni(
          a.movimenti.length,
          date.isEmpty
              ? ''
              : l.impRiepPeriodo(_data(date.first), _data(date.last)),
        ),
        if (uguali > 0) l.impRiepUguali(uguali),
        if (simili > 0) l.impRiepSimili(simili),
        if (daCreare.conti.isNotEmpty)
          l.impContiNuovi(daCreare.conti.join(', ')),
        if (daCreare.categorie.isNotEmpty)
          l.impCategorieNuove(daCreare.categorie.join(', ')),
        l.impEntranoDaRiconciliare,
      ];
    } else {
      final nuove = a.voci.where((v) => v.nuova).length;
      final totale = a.voci.fold(0, (s, v) => s + v.voce.importo);
      final sostituite = a.voci
          .where((v) => !v.nuova && v.assegnatoPrima != 0)
          .length;
      voci = [
        l.impRiepCategorie(a.voci.length, a.voci.length - nuove, nuove),
        if (daCreare.gruppi.isNotEmpty)
          l.impGruppiNuovi(daCreare.gruppi.join(', ')),
        l.impTotaleAssegnato(
          a.mese.nome,
          formattaImporto(totale, conValuta: true),
        ),
        if (sostituite > 0) l.impSostituiscono(sostituite, a.mese.nome),
        l.impMesiSuccessivi,
      ];
    }
    return [
      for (final v in voci)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $v', style: stile(dimensione: 14)),
        ),
      if (a.scartate.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          l.impRigheNonImportate,
          style: stile(dimensione: 13, peso: 600, colore: Colori.testoTenue),
        ),
        for (final s in a.scartate.take(20))
          Text(
            '– ${l.impRigaScartata(s.riga, s.motivo(l))}',
            style: stile(dimensione: 13, colore: Colori.testoTenue),
          ),
        if (a.scartate.length > 20)
          Text(
            '– ${l.impEAltre(a.scartate.length - 20)}',
            style: stile(dimensione: 13, colore: Colori.testoTenue),
          ),
      ],
    ];
  }

  static String _data(DateTime d) => dataCompleta(d);

  Widget _rigaMovimento(MovimentoInAnteprima m) {
    final l = context.l;
    final f = m.movimento;
    final dettagli = [
      _data(f.data),
      m.conto + (m.contoId == null ? ' ${l.impNuovoM}' : ''),
      if (m.categoria != null)
        m.categoria! +
            (m.categoriaNuova != null
                ? ' ${l.impNuovaF}'
                : m.categoriaDalBeneficiario
                ? ' ${l.impDalBeneficiario}'
                : '')
      else if (f.importo > 0)
        l.daAssegnare,
      if (f.nota != null && f.beneficiario != null) f.nota!,
    ];
    final simile = m.simile;
    final avviso = switch (m.doppione) {
      Corrispondenza.nessuna => null,
      Corrispondenza.uguale => l.impGiaPresente,
      Corrispondenza.simile =>
        '${l.impForsePresente(_data(simile!.data))}'
            '${simile.beneficiario == null ? '' : ' · ${simile.beneficiario}'}',
    };
    return InkWell(
      onTap: () => setState(() => m.scelta = !m.scelta),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Colori.bordoLeggero)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Checkbox(
              value: m.scelta,
              onChanged: (v) => setState(() => m.scelta = v ?? false),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.beneficiario ?? f.nota ?? l.impRigaSola(f.riga),
                    overflow: TextOverflow.ellipsis,
                    style: stile(peso: 600),
                  ),
                  Text(
                    dettagli.join(' · '),
                    overflow: TextOverflow.ellipsis,
                    style: stile(dimensione: 12, colore: Colori.testoTenue),
                  ),
                  if (avviso != null)
                    Text(
                      avviso,
                      style: stile(
                        dimensione: 12,
                        peso: 600,
                        colore: const Color(0xFF8F3A0B),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              f.importo == 0 ? '—' : formattaImporto(f.importo),
              style: stile(peso: 600, cifre: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rigaVoce(VoceInAnteprima v) {
    final l = context.l;
    final dettagli = [
      v.gruppo,
      if (v.nuova) l.impVoceNuova else l.impVoceGiaPresente,
      if (v.assegnatoPrima != 0)
        l.impVocePrima(formattaImporto(v.assegnatoPrima)),
    ];
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colori.bordoLeggero)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.voce.categoria,
                  overflow: TextOverflow.ellipsis,
                  style: stile(peso: 600),
                ),
                Text(
                  dettagli.join(' · '),
                  overflow: TextOverflow.ellipsis,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formattaImporto(v.voce.importo),
            style: stile(peso: 600, cifre: true),
          ),
        ],
      ),
    );
  }
}
