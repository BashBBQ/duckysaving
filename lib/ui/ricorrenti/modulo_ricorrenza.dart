// SPDX-License-Identifier: GPL-3.0-or-later
/// Modulo per creare o modificare una transazione ricorrente.
library;

import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/movimenti_banca.dart';
import '../../core/ricorrenza.dart';
import '../../dati/database.dart';
import '../da_assegnare.dart';
import '../dialoghi.dart';
import '../barra_operatori.dart';
import '../formati.dart';
import '../guscio.dart';
import '../stato_app.dart';
import '../tema.dart';

String nomeFrequenza(AppLocalizations l, Frequenza f) => switch (f) {
  Frequenza.unaVolta => l.freqUnaVolta,
  Frequenza.giornaliera => l.freqGiornaliera,
  Frequenza.settimanale => l.freqSettimanale,
  Frequenza.ogniDueSettimane => l.freqDueSettimane,
  Frequenza.dueVolteAlMese => l.freqDueVolteMese,
  Frequenza.ogniQuattroSettimane => l.freqQuattroSettimane,
  Frequenza.mensile => l.freqMensile,
  Frequenza.ogniDueMesi => l.freqDueMesi,
  Frequenza.trimestrale => l.freqTrimestrale,
  Frequenza.ogniQuattroMesi => l.freqQuattroMesi,
  Frequenza.semestrale => l.freqSemestrale,
  Frequenza.annuale => l.freqAnnuale,
  Frequenza.ogniDueAnni => l.freqDueAnni,
};

/// Interruttore "Inserisci da sola", comune al modulo delle ricorrenti e a
/// "Ripeti" nella nuova transazione.
class InterruttoreAutomatica extends StatelessWidget {
  const InterruttoreAutomatica({
    super.key,
    required this.valore,
    required this.onChanged,
  });

  final bool valore;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    key: const Key('automatica'),
    contentPadding: EdgeInsets.zero,
    value: valore,
    onChanged: onChanged,
    title: Text(context.l.ricInserisciDaSola, style: stile(peso: 500)),
    subtitle: Text(
      valore ? context.l.ricEntraAllaScadenza : context.l.ricVaConfermata,
      style: stile(dimensione: 12, colore: Colori.testoTenue),
    ),
  );
}

/// Apre il modulo: a tutto schermo sul telefono, in una finestra su desktop.
/// Con [esistente] modifica quella ricorrenza; con [nomeConto] una nuova
/// parte già da quel conto.
Future<void> apriModuloRicorrenza(
  BuildContext context, {
  RigaRicorrenza? esistente,
  String? nomeConto,
}) {
  final desktop = MediaQuery.sizeOf(context).width >= larghezzaDesktop;
  final modulo = ModuloRicorrenza(esistente: esistente, nomeConto: nomeConto);
  if (desktop) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(width: 440, height: 820, child: modulo),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => modulo),
  );
}

class _DatiModulo {
  _DatiModulo(this.categorie, this.conti);

  final List<(GruppoCategorie, Categoria)> categorie;
  final List<SaldoConto> conti;
}

class ModuloRicorrenza extends StatefulWidget {
  const ModuloRicorrenza({super.key, this.esistente, this.nomeConto});

  final RigaRicorrenza? esistente;
  final String? nomeConto;

  @override
  State<ModuloRicorrenza> createState() => _ModuloRicorrenzaState();
}

class _ModuloRicorrenzaState extends State<ModuloRicorrenza> {
  final _chiaveForm = GlobalKey<FormState>();
  late final Ricorrenza? _r = widget.esistente?.ricorrenza;
  late final _importo = TextEditingController(
    text: _r == null || _r.importo == 0 ? '' : formattaImporto(_r.importo),
  );
  late final _beneficiario = TextEditingController(text: _r?.beneficiario);
  late final _nota = TextEditingController(text: _r?.nota);

  late var _tipo = _r?.tipo ?? TipoMovimento.uscita;
  late var _frequenza = _r?.frequenza ?? Frequenza.mensile;
  late DateTime _prossima = widget.esistente?.prossima ?? _domani();
  late DateTime? _fine = _r?.fine;
  late String? _categoriaId = _r?.categoriaId;
  late String? _contoId = _r?.contoId;
  late String? _versoContoId = _r?.versoContoId;
  late bool _automatica = _r?.automatica ?? true;

  /// Entrata da assegnare nel mese dopo quello di ogni volta.
  late bool _meseSuccessivo = _r?.meseSuccessivo ?? false;

  /// Importo variabile (lo stipendio, le bollette): si scrive a ogni
  /// conferma.
  late bool _variabile = _r?.importo == 0;

  /// Con l'importo variabile: lo prende dal movimento della banca.
  late bool _daBanca = _r?.importoDaBanca ?? false;
  late bool _automaticaPrima = _r?.automatica ?? false;
  bool _salvataggio = false;

  static DateTime _domani() {
    final oggi = DateTime.now();
    return DateTime(oggi.year, oggi.month, oggi.day + 1);
  }

  @override
  void dispose() {
    _importo.dispose();
    _beneficiario.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _salva(DatabaseDuckySaving db) async {
    if (!_chiaveForm.currentState!.validate()) return;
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
    String? testo(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    await db.salvaRicorrenza(
      id: _r?.id,
      tipo: _tipo,
      importo: _variabile ? 0 : calcolaImporto(_importo.text).abs(),
      contoId: _contoId!,
      versoContoId: _versoContoId,
      beneficiario: testo(_beneficiario),
      categoriaId: _categoriaId,
      nota: testo(_nota),
      frequenza: _frequenza,
      prossima: _prossima,
      fine: _fine,
      automatica: _automatica,
      meseSuccessivo:
          _meseSuccessivo &&
          _tipo == TipoMovimento.entrata &&
          _categoriaId == null,
      importoDaBanca: _daBanca && _variabile,
    );
    // Se la prima volta è oggi o nel passato, entra subito nel registro
    // (o tra quelle da confermare).
    await db.generaRicorrenti();
    if (mounted) Navigator.of(context).pop();
  }

  Future<DateTime?> _chiediData(DateTime iniziale) => showDatePicker(
    context: context,
    initialDate: iniziale,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );

  @override
  Widget build(BuildContext context) {
    final db = StatoApp.di(context).db;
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
          _r == null ? context.l.ricNuova : context.l.ricModificaTitolo,
          style: stile(
            dimensione: 18,
            peso: 700,
            titolo: true,
            colore: Colori.barraTitolo,
          ),
        ),
      ),
      body: Osserva<_DatiModulo>(
        carica: (db) async =>
            _DatiModulo(await db.categorieOrdinate(), await db.saldiConti()),
        builder: (context, dati) {
          if (dati.conti.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.l.ricCreaPrimaConto),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('crea-conto'),
                    onPressed: () => mostraNuovoConto(context),
                    child: Text(context.l.ricCreaNuovoConto),
                  ),
                ],
              ),
            );
          }
          _contoId ??= dati.conti
              .firstWhere(
                (s) => s.conto.nome == widget.nomeConto,
                orElse: () => dati.conti.first,
              )
              .conto
              .id;
          return Form(
            key: _chiaveForm,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              children: _campi(dati, db),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _campi(_DatiModulo dati, DatabaseDuckySaving db) {
    const spazio = SizedBox(height: 16);
    final trasferimento = _tipo == TipoMovimento.trasferimento;
    if (_versoContoId == _contoId) _versoContoId = null;
    // Se la categoria è stata nascosta nel frattempo, va scelta di nuovo.
    final categorie = dati.categorie;
    if (_categoriaId != null &&
        !categorie.any((r) => r.$2.id == _categoriaId)) {
      _categoriaId = null;
    }

    return [
      SegmentedButton<TipoMovimento>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: TipoMovimento.uscita,
            label: Text(context.l.tipoUscita),
          ),
          ButtonSegment(
            value: TipoMovimento.entrata,
            label: Text(context.l.tipoEntrata),
          ),
          ButtonSegment(
            value: TipoMovimento.trasferimento,
            label: Text(context.l.tipoTrasferimento),
          ),
        ],
        selected: {_tipo},
        onSelectionChanged: (s) => setState(() {
          _tipo = s.first;
          _categoriaId = null;
          _meseSuccessivo = false;
        }),
      ),
      spazio,
      CampoConOperatori(
        controller: _importo,
        builder: (tastiera) => TextFormField(
          key: const Key('importo-ricorrenza'),
          controller: _importo,
          autofocus: _r == null,
          textAlign: TextAlign.center,
          keyboardType: tastiera,
          style: stile(dimensione: 40, peso: 700, titolo: true, cifre: true),
          decoration: InputDecoration(
            labelText: context.l.importoInEuro,
            hintText: formattaImporto(0),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            floatingLabelAlignment: FloatingLabelAlignment.center,
          ),
          enabled: !_variabile,
          validator: (t) =>
              _variabile ? null : validaImporto(context, t, ammettiZero: false),
        ),
      ),
      SwitchListTile(
        key: const Key('importo-variabile'),
        contentPadding: EdgeInsets.zero,
        value: _variabile,
        onChanged: (v) => setState(() {
          _variabile = v;
          if (!v) _daBanca = false;
          if (v) _importo.clear();
          // Di norma una variabile si conferma scrivendo l'importo; se resta
          // automatica entra da sola come promemoria senza importo.
          _automatica = !v;
        }),
        title: Text(context.l.ricImportoVariabile, style: stile(peso: 500)),
        subtitle: Text(
          context.l.ricImportoVariabileSpiega,
          style: stile(dimensione: 12, colore: Colori.testoTenue),
        ),
      ),
      spazio,
      if (!trasferimento) ...[
        TextFormField(
          key: const Key('beneficiario-ricorrenza'),
          controller: _beneficiario,
          decoration: InputDecoration(labelText: context.l.beneficiario),
        ),
        spazio,
        DropdownButtonFormField<String?>(
          key: ValueKey('categoria-ricorrenza-$_tipo'),
          initialValue: valoreCategoria(_categoriaId, _meseSuccessivo),
          isExpanded: true,
          decoration: InputDecoration(labelText: context.l.categoria),
          items: [
            if (_tipo == TipoMovimento.entrata) ...vociDaAssegnare(context.l),
            for (final (g, c) in categorie)
              DropdownMenuItem(
                value: c.id,
                child: Text('${g.nome}: ${c.nome}'),
              ),
          ],
          validator: (v) => _tipo == TipoMovimento.uscita && v == null
              ? context.l.sceltaCategoria
              : null,
          onChanged: (v) => setState(() {
            final scelta = daValoreCategoria(v);
            _categoriaId = scelta.categoriaId;
            _meseSuccessivo = scelta.meseSuccessivo;
          }),
        ),
        if (_tipo == TipoMovimento.entrata &&
            _categoriaId == null &&
            _meseSuccessivo)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.l.ricOgniVoltaMeseDopo,
              style: stile(
                dimensione: 13,
                peso: 500,
                colore: Colori.testoTenue,
              ),
            ),
          ),
        spazio,
      ],
      DropdownButtonFormField<String>(
        initialValue: _contoId,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: trasferimento ? context.l.dalConto : context.l.conto,
        ),
        items: [
          for (final s in dati.conti)
            DropdownMenuItem(value: s.conto.id, child: Text(s.conto.nome)),
        ],
        onChanged: (v) => setState(() => _contoId = v),
      ),
      if (trasferimento) ...[
        spazio,
        DropdownButtonFormField<String>(
          key: ValueKey('verso-ricorrenza-$_contoId'),
          initialValue: _versoContoId,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.l.versoIlConto),
          items: [
            for (final s in dati.conti)
              if (s.conto.id != _contoId)
                DropdownMenuItem(value: s.conto.id, child: Text(s.conto.nome)),
          ],
          validator: (v) => v == null ? context.l.scegliContoArrivo : null,
          onChanged: (v) => setState(() => _versoContoId = v),
        ),
      ],
      spazio,
      DropdownButtonFormField<Frequenza>(
        key: const Key('frequenza'),
        initialValue: _frequenza,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.l.ricSiRipete),
        items: [
          for (final f in Frequenza.values)
            DropdownMenuItem(
              value: f,
              child: Text(nomeFrequenza(context.l, f)),
            ),
        ],
        onChanged: (v) => setState(() => _frequenza = v!),
      ),
      spazio,
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              onTap: () async {
                final d = await _chiediData(_prossima);
                if (d != null) setState(() => _prossima = d);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: _r == null
                      ? context.l.ricPrimaVolta
                      : context.l.ricProssimaVolta,
                ),
                child: Text(dataCompleta(_prossima)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FormField<DateTime?>(
              validator: (_) => _fine != null && _fine!.isBefore(_prossima)
                  ? context.l.ricPrimaDellaProssima
                  : null,
              builder: (campo) => InkWell(
                onTap: () async {
                  final d = await _chiediData(_fine ?? _prossima);
                  if (d != null) setState(() => _fine = d);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: context.l.ricFinoAlCampo,
                    errorText: campo.errorText,
                    suffixIcon: _fine == null
                        ? null
                        : IconButton(
                            tooltip: context.l.ricSenzaFine,
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() => _fine = null),
                          ),
                  ),
                  child: Text(
                    _fine == null
                        ? context.l.ricSenzaFine
                        : dataCompleta(_fine!),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      if (_variabile && _tipo != TipoMovimento.trasferimento)
        SwitchListTile(
          key: const Key('importo-da-banca'),
          contentPadding: EdgeInsets.zero,
          value: _daBanca,
          onChanged: (v) => setState(() {
            _daBanca = v;
            // Con l'importo dalla banca la ricorrente è automatica; spegnendo
            // l'opzione torna come prima.
            if (v) _automaticaPrima = _automatica;
            _automatica = v ? true : _automaticaPrima;
          }),
          title: Text(context.l.ricImportoComeBanca, style: stile(peso: 500)),
          subtitle: Text(
            context.l.ricImportoComeBancaSpiega(giorniAbbinamento),
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          ),
        ),
      spazio,
      InterruttoreAutomatica(
        valore: _automatica,
        onChanged: (v) => setState(() => _automatica = v),
      ),
      const SizedBox(height: 6),
      Text(
        _daBanca && _variabile
            ? context.l.ricEsitoDaBanca
            : _automatica && _variabile
            ? context.l.ricEsitoAutomaticaVariabile
            : _automatica
            ? context.l.ricEsitoAutomatica
            : context.l.ricEsitoDaConfermare,
        style: stile(dimensione: 12, colore: Colori.testoTenue),
      ),
      spazio,
      TextFormField(
        controller: _nota,
        decoration: InputDecoration(labelText: context.l.notaFacoltativa),
      ),
      const SizedBox(height: 24),
      SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: _salvataggio ? null : () => _salva(db),
          child: Text(context.l.ricSalva),
        ),
      ),
    ];
  }
}
