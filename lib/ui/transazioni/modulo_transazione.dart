// SPDX-License-Identifier: GPL-3.0-or-later
/// Modulo "Nuova transazione": uscita, entrata o trasferimento tra conti.
library;

import '../../l10n/contesto.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/andamento.dart';
import '../../core/budget.dart';
import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../core/ricorrenza.dart';
import '../../dati/database.dart';
import '../da_assegnare.dart';
import '../dialoghi.dart';
import '../barra_operatori.dart';
import '../formati.dart';
import '../ricorrenti/modulo_ricorrenza.dart';
import '../stato_app.dart';
import '../tema.dart';

part 'campi_modulo.dart';
part 'campo_beneficiario.dart';
part 'dati_modulo.dart';
part 'editor_parti.dart';

enum TipoTransazione { uscita, entrata, trasferimento }

/// Ultima data scelta (diversa da oggi) in una nuova transazione: la prossima
/// parte da lì. Vive solo finché l'app è aperta, non si salva.
DateTime? ultimaDataUsata;

/// Ricorda [data] per la prossima nuova transazione; se è oggi, dimentica.
void ricordaDataUsata(DateTime data, {DateTime? oggi}) {
  final ora = oggi ?? DateTime.now();
  final stessoGiorno =
      data.year == ora.year && data.month == ora.month && data.day == ora.day;
  ultimaDataUsata = stessoGiorno
      ? null
      : DateTime(data.year, data.month, data.day);
}

class ModuloTransazione extends StatefulWidget {
  const ModuloTransazione({
    super.key,
    this.contoId,
    this.esistente,
    this.dividi = false,
  });

  /// Apre il modulo già sull'editor delle parti.
  final bool dividi;

  /// Conto proposto; se manca si usa quello aperto o il primo.
  final String? contoId;

  /// Transazione da modificare; `null` per una nuova.
  final Transazione? esistente;

  @override
  State<ModuloTransazione> createState() => _ModuloTransazioneState();
}

class _ModuloTransazioneState extends State<ModuloTransazione> {
  final _chiaveForm = GlobalKey<FormState>();
  late final Transazione? _t = widget.esistente;
  late final _importo = TextEditingController(
    text: _t == null || _t.importo == 0
        ? ''
        : formattaImporto(_t.importo.abs()),
  );
  late final _beneficiario = TextEditingController(text: _t?.beneficiario);
  final _fuocoBeneficiario = FocusNode();

  /// Cambia quando la categoria si sceglie da sola (dal beneficiario), così
  /// il menu si ricostruisce con il nuovo valore.
  int _versioneCategoria = 0;
  late final _nota = TextEditingController(text: _t?.nota);

  /// Testo di ogni campo di testo all'ultimo Invio: un secondo Invio senza
  /// modifiche salva la transazione.
  final _ultimoInvio = <TextEditingController, String>{};

  /// Primo Invio: conferma il testo. Secondo Invio sullo stesso testo: salva.
  void _invioTesto(TextEditingController c, VoidCallback salva) {
    if (_ultimoInvio[c] == c.text) {
      salva();
    } else {
      _ultimoInvio[c] = c.text;
    }
  }

  late var _tipo = switch (_t) {
    null => TipoTransazione.uscita,
    Transazione(trasferimentoId: _?) => TipoTransazione.trasferimento,
    Transazione(importo: > 0) => TipoTransazione.entrata,
    // Un promemoria a zero senza categoria si riapre come uscita, a meno che
    // non abbia la categoria di un'entrata (lì non c'è differenza).
    _ => TipoTransazione.uscita,
  };
  late DateTime _data = _t?.data ?? ultimaDataUsata ?? DateTime.now();
  late String? _categoriaId = _t?.trasferimentoId == null
      ? _t?.categoriaId
      : null;
  late String? _contoId = _t?.trasferimentoId == null ? _t?.contoId : null;

  /// Entrata da assegnare nel mese dopo quello della data.
  late bool _meseSuccessivo =
      _t?.trasferimentoId == null && (_t?.meseSuccessivo ?? false);
  String? _versoContoId;

  /// Parti della transazione divisa; `null` se ha una categoria sola.
  List<_Parte>? _parti;
  bool _partiLette = false;

  /// La transazione modificata aveva delle parti quando si è aperta.
  bool _eraDivisa = false;

  /// Quanto pesava già su ogni categoria la transazione divisa modificata.
  final _quoteOriginali = <String, int>{};

  /// Per un trasferimento da modificare: conti letti dalle sue due righe.
  bool _contiTrasferimentoLetti = false;
  bool _salvataggio = false;

  /// Frequenza con cui ripetere la transazione; `null` se non si ripete.
  Frequenza? _ripeti;

  /// Se le prossime volte entrano da sole nel registro.
  bool _automatica = true;

  /// «Ripeti» c'è per una transazione nuova e per una già nel registro che
  /// non fa parte di una ricorrente e non è un trasferimento.
  bool get _puoRipetere =>
      _parti == null &&
      (_t == null ||
          (_t.ricorrenzaId == null &&
              _t.trasferimentoId == null &&
              _tipo != TipoTransazione.trasferimento));

  /// `setState` per i pezzi del modulo che stanno negli altri file.
  void _aggiorna(VoidCallback modifica) => setState(modifica);

  @override
  void dispose() {
    _importo.dispose();
    _beneficiario.dispose();
    _fuocoBeneficiario.dispose();
    _nota.dispose();
    for (final p in [...?_parti, ..._tolte]) {
      p.importo.dispose();
    }
    super.dispose();
  }

  /// Parti tolte dall'editor: i loro campi si liberano con il modulo.
  final _tolte = <_Parte>[];

  _Parte _nuovaParte({String? categoriaId, String importo = '', String? nota}) {
    final p = _Parte(categoriaId: categoriaId, importo: importo, nota: nota);
    // Il resto si aggiorna anche quando il campo calcola un'espressione.
    p.importo.addListener(() {
      if (mounted) setState(() {});
    });
    return p;
  }

  void _dividi() {
    _parti = [_nuovaParte(categoriaId: _categoriaId), _nuovaParte()];
    _categoriaId = null;
    _meseSuccessivo = false;
    _ripeti = null;
  }

  /// Torna a una categoria sola, [categoriaId].
  void _riunisci(String? categoriaId) {
    _tolte.addAll(_parti!);
    _parti = null;
    _categoriaId = categoriaId;
    _versioneCategoria++;
  }

  void _togliParte(_Parte p) => setState(() {
    final parti = _parti!;
    parti.remove(p);
    _tolte.add(p);
    if (parti.length < 2) _riunisci(parti.firstOrNull?.categoriaId);
  });

  /// Quanto del totale manca ancora nelle parti (negativo se lo superano).
  int get _resto =>
      (_centesimi?.abs() ?? 0) -
      _parti!.fold<int>(0, (s, p) => s + p.centesimi);

  List<NuovaParte> get _nuoveParti {
    final segno = _tipo == TipoTransazione.uscita ? -1 : 1;
    return [
      for (final p in _parti!)
        NuovaParte(
          categoriaId: p.categoriaId!,
          importo: segno * p.centesimi,
          nota: p.nota,
        ),
    ];
  }

  Future<void> _leggiParti(DatabaseDuckySaving db) async {
    final t = _t;
    if (_partiLette) return;
    if (t != null && t.trasferimentoId == null && !t.saldoIniziale) {
      final parti = await db.partiDi(t.id);
      if (parti.isNotEmpty) {
        final segno = (t.importo != 0 ? t.importo : parti.first.importo) < 0
            ? -1
            : 1;
        _parti = [
          for (final p in parti)
            _nuovaParte(
              categoriaId: p.categoriaId,
              importo: formattaImporto(segno * p.importo),
              nota: p.nota,
            ),
        ];
        _eraDivisa = true;
        for (final p in parti) {
          if (p.categoriaId case final c?) {
            _quoteOriginali[c] = (_quoteOriginali[c] ?? 0) + p.importo;
          }
        }
      }
    }
    if (widget.dividi &&
        _parti == null &&
        _tipo != TipoTransazione.trasferimento) {
      _dividi();
    }
    _partiLette = true;
  }

  int? get _centesimi {
    try {
      return importoFacoltativo(_importo.text);
    } on ImportoNonValido {
      return null;
    }
  }

  Future<void> _salva(DatabaseDuckySaving db) async {
    if (_salvataggio || !_chiaveForm.currentState!.validate()) return;
    setState(() => _salvataggio = true);
    try {
      await _scrivi(db);
    } catch (e) {
      // Per esempio la riga è stata cancellata dalla sincronizzazione.
      if (!mounted) return;
      setState(() => _salvataggio = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l.operazioneNonRiuscita('$e'))),
      );
    }
  }

  Future<void> _scrivi(DatabaseDuckySaving db) async {
    final divisa = _parti != null && _tipo != TipoTransazione.trasferimento;
    // Vuoto: transazione senza importo, un promemoria.
    final importo = importoFacoltativo(_importo.text).abs();
    final nota = _nota.text.trim().isEmpty ? null : _nota.text.trim();
    final beneficiario = _beneficiario.text.trim().isEmpty
        ? null
        : _beneficiario.text.trim();
    if (_t case final t?) {
      final rinomina = await _chiediRinomina(db, t, beneficiario);
      if (rinomina == null) {
        if (mounted) setState(() => _salvataggio = false);
        return;
      }
      await db.modificaTransazione(
        t.id,
        tipo: TipoMovimento.values.byName(_tipo.name),
        importo: importo,
        contoId: _contoId!,
        versoContoId: _tipo == TipoTransazione.trasferimento
            ? _versoContoId
            : null,
        beneficiario: _tipo == TipoTransazione.trasferimento
            ? null
            : beneficiario,
        categoriaId: _tipo == TipoTransazione.trasferimento || divisa
            ? null
            : _categoriaId,
        nota: nota,
        data: _data,
        meseSuccessivo: _meseSuccessivoScelto,
        // `null` lascia com'è; un elenco vuoto toglie la divisione.
        parti: divisa
            ? _nuoveParti
            : _eraDivisa && _tipo != TipoTransazione.trasferimento
            ? const []
            : null,
      );
      if (rinomina == _Rinomina.tutte) {
        await db.rinominaBeneficiario(t.beneficiario!, beneficiario!);
      }
      if (_ripeti case final frequenza? when _puoRipetere) {
        await db.ripetiTransazioneEsistente(
          t.id,
          frequenza: frequenza,
          automatica: _automatica,
        );
        await db.generaRicorrenti();
      }
      if (mounted) Navigator.of(context).pop();
      return;
    }
    ricordaDataUsata(_data);
    final ripeti = _ripeti;
    if (ripeti != null) {
      // La transazione è la prima volta della ricorrente; le prossime
      // entreranno da sole o saranno da confermare, secondo l'interruttore.
      await db.ripetiTransazione(
        tipo: TipoMovimento.values.byName(_tipo.name),
        importo: importo,
        contoId: _contoId!,
        versoContoId: _tipo == TipoTransazione.trasferimento
            ? _versoContoId
            : null,
        beneficiario: beneficiario,
        categoriaId: _categoriaId,
        nota: nota,
        data: _data,
        frequenza: ripeti,
        automatica: _automatica,
        meseSuccessivo: _meseSuccessivoScelto,
      );
      await db.generaRicorrenti();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    switch (_tipo) {
      case TipoTransazione.trasferimento:
        await db.aggiungiTrasferimento(
          daContoId: _contoId!,
          aContoId: _versoContoId!,
          data: _data,
          importo: importo,
          nota: nota,
        );
      case TipoTransazione.uscita || TipoTransazione.entrata:
        await db.aggiungiTransazione(
          contoId: _contoId!,
          data: _data,
          importo: _tipo == TipoTransazione.uscita ? -importo : importo,
          categoriaId: divisa ? null : _categoriaId,
          beneficiario: beneficiario,
          nota: nota,
          meseSuccessivo: _meseSuccessivoScelto,
          parti: divisa ? _nuoveParti : const [],
        );
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Se il beneficiario di una transazione modificata cambia nome e altre
  /// transazioni hanno il vecchio nome, chiede se rinominarlo solo qui o
  /// ovunque. `null` se si annulla.
  Future<_Rinomina?> _chiediRinomina(
    DatabaseDuckySaving db,
    Transazione t,
    String? nuovo,
  ) async {
    final vecchio = t.beneficiario?.trim() ?? '';
    if (t.trasferimentoId != null ||
        _tipo == TipoTransazione.trasferimento ||
        vecchio.isEmpty ||
        nuovo == null ||
        nuovo == vecchio) {
      return _Rinomina.soloQuesta;
    }
    final altre = await db.contaBeneficiario(vecchio) - 1;
    if (altre <= 0 || !mounted) return _Rinomina.soloQuesta;
    return showDialog<_Rinomina>(
      context: context,
      builder: (contesto) => AlertDialog(
        title: Text(contesto.l.rinominareBeneficiario),
        content: Text(
          contesto.l.rinominaBeneficiarioTesto(vecchio, nuovo, altre),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contesto).pop(),
            child: Text(contesto.l.annulla),
          ),
          TextButton(
            key: const Key('rinomina-solo-questa'),
            onPressed: () => Navigator.of(contesto).pop(_Rinomina.soloQuesta),
            child: Text(contesto.l.soloQuestaTransazione),
          ),
          FilledButton(
            key: const Key('rinomina-tutte'),
            onPressed: () => Navigator.of(contesto).pop(_Rinomina.tutte),
            child: Text(contesto.l.tutteN(altre + 1)),
          ),
        ],
      ),
    );
  }

  Future<void> _scegliData() async {
    final scelta = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (scelta != null) setState(() => _data = scelta);
  }

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final mese = Mese.di(_data);
    // Esc chiude il modulo senza salvare (su desktop è una finestra).
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(autofocus: _t != null, child: _scaffold(stato, mese)),
    );
  }

  Widget _scaffold(StatoApp stato, Mese mese) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colori.barra,
        foregroundColor: Colori.barraTitolo,
        automaticallyImplyLeading: false,
        leading: TextButton(
          style: TextButton.styleFrom(foregroundColor: Colori.barraTitolo),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l.annulla),
        ),
        leadingWidth: 88,
        centerTitle: true,
        title: Text(
          _t == null
              ? context.l.nuovaTransazione
              : context.l.modificaTransazione,
          style: stile(
            dimensione: 18,
            peso: 700,
            titolo: true,
            colore: Colori.barraTitolo,
          ),
        ),
      ),
      body: Osserva<_DatiModulo>(
        chiave: mese,
        carica: (db) async {
          if (_t?.trasferimentoId case final id?
              when !_contiTrasferimentoLetti) {
            final (da, a) = await db.righeTrasferimento(id);
            _contoId = da.contoId;
            _versoContoId = a.contoId;
            _contiTrasferimentoLetti = true;
          }
          await _leggiParti(db);
          // Modificando, restano scelte la categoria nascosta e i conti
          // chiusi della transazione (gli altri chiusi non si mostrano): il suo storico non si perde.
          final modifica = _t != null;
          return _DatiModulo(
            [
              ...await db.categorieOrdinate(),
              if (modifica)
                for (final r in await db.categorieNascoste())
                  if (r.$2.id == _t.categoriaId ||
                      (_parti?.any((p) => p.categoriaId == r.$2.id) ?? false))
                    r,
            ],
            [
              ...await db.saldiConti(),
              if (modifica)
                for (final c in await db.saldiConti(chiusi: true))
                  if (c.conto.id == _contoId || c.conto.id == _versoContoId) c,
            ],
            await db.budgetDelMese(mese),
            await db.beneficiariPerModulo(),
          );
        },
        builder: (context, dati) {
          if (dati.conti.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.l.creaPrimaConto),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('crea-conto'),
                    onPressed: () => mostraNuovoConto(context),
                    child: Text(context.l.creaNuovoConto),
                  ),
                ],
              ),
            );
          }
          _contoId ??=
              widget.contoId ?? stato.contoId ?? dati.conti.first.conto.id;
          // Un conto chiuso non si sceglie per una transazione nuova.
          if (!dati.conti.any((c) => c.conto.id == _contoId)) {
            _contoId = dati.conti.first.conto.id;
          }
          return Form(
            key: _chiaveForm,
            // Non una lista pigra: il salvataggio deve controllare anche i
            // campi fuori dallo schermo, come le parti di una divisione.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _campi(dati, stato.db),
              ),
            ),
          );
        },
      ),
    );
  }
}
