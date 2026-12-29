// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermata "Importa": dai file esportati da YNAB 4 e da fogli di calcolo
/// (Excel, CSV, Google Fogli).
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/mese.dart';
import '../../dati/archivio_budget.dart';
import '../../dati/database.dart';
import '../../importa/foglio.dart';
import '../../importa/google.dart';
import '../../importa/importa_ynab4.dart';
import '../../importa/tabella.dart';
import '../../importa/ynab4.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../i_miei_budget.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'importa_foglio.dart';

/// Un file scelto dall'utente, già letto come testo.
typedef FileScelto = ({String nome, String testo});

/// Apre la finestra del sistema per scegliere i file di YNAB 4 (i CSV
/// esportati e, se si vuole, `Budget.yfull`).
Future<List<FileScelto>> scegliFileCsv(AppLocalizations l) async {
  final file = await FilePicker.pickFiles(
    dialogTitle: l.impTitoloScegliYnab,
    type: FileType.custom,
    allowedExtensions: const ['csv', 'txt', 'yfull'],
  );
  return [
    for (final f in file)
      (nome: f.name, testo: testoDaByte(await f.readAsBytes())),
  ];
}

/// Un foglio di calcolo scelto dall'utente, come byte.
typedef FileFoglio = ({String nome, Uint8List byte});

/// Apre la finestra del sistema per scegliere un file `.xlsx` o CSV.
Future<FileFoglio?> scegliFileFoglio(AppLocalizations l) async {
  final file = await FilePicker.pickFiles(
    dialogTitle: l.impTitoloScegliFoglio,
    type: FileType.custom,
    allowedExtensions: const ['xlsx', 'csv', 'txt'],
  );
  if (file.isEmpty) return null;
  // La dimensione si controlla prima di caricare il file in memoria.
  final dimensione = await file.first.length();
  if (dimensione != null) const LimitiXlsx().controllaFile(dimensione);
  return (nome: file.first.name, byte: await file.first.readAsBytes());
}

/// Salva il modello da compilare dove sceglie l'utente; vero se salvato.
Future<bool> salvaModelloFoglio(AppLocalizations l, Uint8List byte) async {
  final dove = await FilePicker.saveFile(
    dialogTitle: l.impTitoloSalvaModello,
    fileName: nomeModello(l),
    bytes: byte,
    mimeType:
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
  return dove != null;
}

enum _Destinazione { sostituisci, nuovoBudget }

class SchermataImporta extends StatefulWidget {
  const SchermataImporta({
    super.key,
    this.scegliFile,
    this.scegliFoglio,
    this.scaricaGoogle = scaricaFoglioGoogle,
    this.salvaModello,
  });

  /// Come si scelgono i file di YNAB; nei test si sostituisce.
  final Future<List<FileScelto>> Function()? scegliFile;

  /// Come si sceglie un foglio di calcolo; nei test si sostituisce.
  final Future<FileFoglio?> Function()? scegliFoglio;

  /// Come si scarica un foglio Google dal link; nei test si sostituisce.
  final Future<Uint8List> Function(String link) scaricaGoogle;

  /// Come si salva il modello da compilare; nei test si sostituisce.
  final Future<bool> Function(Uint8List byte)? salvaModello;

  @override
  State<SchermataImporta> createState() => _SchermataImportaState();
}

class _SchermataImportaState extends State<SchermataImporta> {
  FileScelto? _registro;
  FileScelto? _budget;
  FileScelto? _budgetCompleto;
  PianoYnab4? _piano;
  String? _errore;
  bool _inCorso = false;

  /// Errore e attesa della scheda dei fogli di calcolo.
  String? _erroreFoglio;
  bool _caricaFoglio = false;
  final _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  /// Legge il foglio che dà [leggi] e apre la scelta delle colonne.
  Future<void> _apriFoglio(Future<FileFoglio?> Function() leggi) async {
    setState(() {
      _erroreFoglio = null;
      _caricaFoglio = true;
    });
    FileFoglio? file;
    List<Foglio>? fogli;
    String? errore;
    final l = context.l;
    try {
      file = await leggi();
      if (file != null) fogli = leggiFoglioDiCalcolo(file.nome, file.byte);
    } on FoglioNonValido catch (e) {
      errore = e.testo(l);
    } catch (e) {
      errore = l.impNonRiescoLeggereFoglio('$e');
    }
    if (!mounted) return;
    if (fogli != null && fogli.every((f) => f.righe.isEmpty)) {
      errore = l.impFoglioVuoto;
      fogli = null;
    }
    setState(() {
      _caricaFoglio = false;
      _erroreFoglio = errore;
    });
    if (fogli == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SchermataFoglio(origine: file!.nome, fogli: fogli!),
      ),
    );
  }

  Future<void> _daLink() async {
    final link = _link.text.trim();
    if (link.isEmpty) {
      setState(() => _erroreFoglio = context.l.impIncollaLink);
      return;
    }
    await _apriFoglio(
      () async => (
        nome: context.l.impFoglioGoogle,
        byte: await widget.scaricaGoogle(link),
      ),
    );
  }

  Future<void> _salvaModello() async {
    final messaggio = ScaffoldMessenger.of(context);
    final l = context.l;
    try {
      final byte = modelloDaCompilare(l);
      final salva = widget.salvaModello;
      final salvato = salva != null
          ? await salva(byte)
          : await salvaModelloFoglio(l, byte);
      if (salvato) {
        messaggio.showSnackBar(SnackBar(content: Text(l.impModelloSalvato)));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _erroreFoglio = l.impSalvataggioNonRiuscito('$e'));
      }
    }
  }

  Future<void> _scegli() async {
    final List<FileScelto> scelti;
    final l = context.l;
    try {
      scelti = await (widget.scegliFile?.call() ?? scegliFileCsv(l));
    } catch (e) {
      setState(() => _errore = l.impNonRiescoAprireFile('$e'));
      return;
    }
    if (scelti.isEmpty) return;
    String? errore;
    for (final f in scelti) {
      // Budget.yfull è grande: lo si riconosce prima di leggerlo come CSV.
      if (sembraBudgetCompletoYnab(f.testo)) {
        _budgetCompleto = f;
      } else if (sembraRegistroYnab(f.testo)) {
        _registro = f;
      } else if (sembraBudgetYnab(f.testo)) {
        _budget = f;
      } else {
        errore = l.impFileNonYnab(f.nome);
      }
    }
    _analizza(errore);
  }

  void _analizza(String? errore) {
    PianoYnab4? piano;
    final registro = _registro;
    if (registro != null) {
      try {
        piano = analizzaYnab4(
          registro: registro.testo,
          budget: _budget?.testo,
          budgetCompleto: _budgetCompleto?.testo,
        );
      } on FileYnabNonValido catch (e) {
        errore = e.testo(context.l);
      }
    }
    setState(() {
      _piano = piano;
      _errore = errore;
    });
  }

  Future<void> _importa() async {
    final piano = _piano;
    if (piano == null) return;
    final stato = StatoApp.leggi(context);
    final vuoto =
        await stato.db.vuoto() && (await stato.db.categorieOrdinate()).isEmpty;
    if (!mounted) return;
    VoceBudget? nuovo;
    if (!vuoto) {
      final scelta = await _chiediDestinazione(stato.budgetMultipli);
      if (scelta == null || !mounted) return;
      if (scelta == _Destinazione.nuovoBudget) {
        nuovo = await chiediNomeBudget<VoceBudget>(
          context,
          titolo: context.l.nuovoBudget,
          azione: context.l.impCreaImporta,
          iniziale: context.l.impNomeBudgetDaYnab,
          salva: stato.archivio!.crea,
        );
        if (nuovo == null || !mounted) return;
      }
    }
    final l = context.l;
    setState(() => _inCorso = true);
    final EsitoImportazione esito;
    try {
      if (nuovo == null) {
        // Sostituire i dati è irreversibile: prima una copia; se non riesce,
        // non si tocca nulla.
        final voce = stato.budget;
        if (!vuoto && voce != null) {
          await stato.archivio?.salvaCopia(voce, stato.db);
        }
        esito = await importaYnab4(stato.db, piano);
        await stato.db.generaRicorrenti();
      } else {
        // Si importa nel nuovo budget e poi lo si apre.
        final db = stato.archivio!.apri(nuovo);
        try {
          esito = await importaYnab4(db, piano);
          await db.generaRicorrenti();
        } finally {
          await db.close();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _inCorso = false;
          _errore = l.impImportazioneNonRiuscita('$e');
        });
      }
      return;
    }
    if (!mounted) return;
    final messaggio = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    setState(() {
      _inCorso = false;
      _registro = null;
      _budget = null;
      _budgetCompleto = null;
      _piano = null;
    });
    final ultimo = piano.ultimoMese;
    final oggi = Mese.di(DateTime.now());
    final mese = ultimo == null || ultimo > oggi ? oggi : ultimo;
    if (nuovo != null) {
      await stato.apriBudget(nuovo, mese: mese);
    } else {
      stato.mese = mese;
      stato.sezione = Sezione.budget;
    }
    messaggio.showSnackBar(
      SnackBar(
        content: Text(
          l.impImportatiRiepilogo(
            esito.conti,
            esito.categorie,
            esito.transazioni + esito.trasferimenti * 2,
            esito.assegnazioni,
            esito.ricorrenti,
          ),
        ),
      ),
    );
    // Dal primo avvio la schermata è aperta sopra le altre (aprendo un altro
    // budget si è già chiusa).
    if (nuovo == null && navigatore.canPop()) navigatore.pop();
  }

  /// Dove importare quando il budget aperto ha già dei dati.
  Future<_Destinazione?> _chiediDestinazione(
    bool budgetMultipli,
  ) => showDialog<_Destinazione>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(
        budgetMultipli ? c.l.impTitoloBudgetConDati : c.l.impTitoloSostituire,
      ),
      content: Text(
        budgetMultipli ? c.l.impTestoBudgetConDati : c.l.impTestoSostituire,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l.annulla)),
        if (budgetMultipli) ...[
          TextButton(
            onPressed: () => Navigator.pop(c, _Destinazione.sostituisci),
            child: Text(c.l.impSostituisciDati),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, _Destinazione.nuovoBudget),
            child: Text(c.l.impImportaInNuovoBudget),
          ),
        ] else
          FilledButton(
            onPressed: () => Navigator.pop(c, _Destinazione.sostituisci),
            child: Text(c.l.impSostituisciImporta),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, vincoli) {
        final largo = vincoli.maxWidth >= 640;
        return Scaffold(
          // Sul telefono, o quando si arriva dal primo avvio, serve la barra
          // con il titolo o con la freccia per tornare indietro.
          appBar: !largo || Navigator.of(context).canPop()
              ? AppBar(
                  title: largo
                      ? null
                      : Text(
                          context.l.impTitolo,
                          style: stile(dimensione: 20, peso: 700, titolo: true),
                        ),
                )
              : null,
          body: ListView(
            padding: largo
                ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
                : const EdgeInsets.all(16),
            children: [
              if (largo) ...[
                Text(
                  context.l.impTitolo,
                  style: stile(dimensione: 26, peso: 700, titolo: true),
                ),
                const SizedBox(height: 20),
              ],
              Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _schedaYnab(),
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _schedaFoglio(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _schedaFoglio() {
    return Card(
      color: Colori.superficie,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l.impDaFoglioTitolo,
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 8),
            Text(
              context.l.impDaFoglioSpiega,
              style: stile(dimensione: 14, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _caricaFoglio
                      ? null
                      : () => _apriFoglio(
                          widget.scegliFoglio ??
                              () => scegliFileFoglio(context.l),
                        ),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: Text(context.l.impScegliUnFile),
                ),
                TextButton.icon(
                  onPressed: _caricaFoglio ? null : _salvaModello,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(context.l.impScaricaModello),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(context.l.impFoglioGoogle, style: stile(peso: 600)),
            const SizedBox(height: 4),
            Text(
              context.l.impFoglioGoogleSpiega,
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _link,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'https://docs.google.com/spreadsheets/d/…',
                    ),
                    onSubmitted: (_) => _daLink(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _caricaFoglio ? null : _daLink,
                  child: Text(context.l.apri),
                ),
              ],
            ),
            if (_caricaFoglio) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_erroreFoglio != null) ...[
              const SizedBox(height: 12),
              Text(
                _erroreFoglio!,
                style: stile(dimensione: 13, colore: Colori.avviso),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _schedaYnab() {
    final piano = _piano;
    return Card(
      color: Colori.superficie,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l.importaSub,
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 8),
            Text(
              context.l.impYnabSpiega,
              style: stile(dimensione: 14, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 16),
            _rigaFile(context.l.impRigaTransazioni, _registro, 'Register.csv'),
            _rigaFile(
              context.l.impRigaBudget,
              _budget,
              context.l.impBudgetCsvFacoltativo,
            ),
            _rigaFile(
              context.l.impRigaRicorrenti,
              _budgetCompleto,
              context.l.impYfullFacoltativo,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _inCorso ? null : _scegli,
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: Text(context.l.impScegliIFile),
              ),
            ),
            if (_errore != null) ...[
              const SizedBox(height: 12),
              Text(
                _errore!,
                style: stile(dimensione: 13, colore: Colori.avviso),
              ),
            ],
            if (piano != null) ...[
              const Divider(height: 32),
              ..._riepilogo(piano),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: _inCorso ? null : _importa,
                  child: Text(
                    _inCorso
                        ? context.l.impImportazioneInCorso
                        : context.l.impImportaQuestiDati,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _rigaFile(String etichetta, FileScelto? file, String atteso) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            file == null ? Icons.radio_button_unchecked : Icons.check_circle,
            size: 18,
            color: file == null ? Colori.bordoCampo : Colori.accento,
            semanticLabel: file == null
                ? context.l.impDaScegliere
                : context.l.impScelto,
          ),
          const SizedBox(width: 8),
          SizedBox(width: 110, child: Text(etichetta, style: stile(peso: 600))),
          Expanded(
            child: Text(
              file?.nome ?? atteso,
              overflow: TextOverflow.ellipsis,
              style: stile(
                colore: file == null ? Colori.testoTenue : Colori.testo,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _riepilogo(PianoYnab4 piano) {
    final l = context.l;
    final nelBudget = piano.conti.where((c) => !c.fuoriBudget && !c.vuoto);
    final fuori = piano.conti.where((c) => c.fuoriBudget && !c.vuoto);
    final chiusi = piano.conti.where((c) => c.vuoto).length;
    final categorie = piano.categorie.where((c) => !c.nascosta).length;
    final nascoste = piano.categorie.where((c) => c.nascosta).length;
    final transazioni = piano.movimenti.length + piano.trasferimenti.length * 2;
    final primo = piano.primoMese, ultimo = piano.ultimoMese;
    final mesi = piano.assegnazioni.map((a) => a.mese).toSet().length;
    final voci = <String>[
      l.impVoceConti(
        nelBudget.length,
        fuori.length,
        fuori.map((c) => c.nome).join(', '),
      ),
      if (chiusi > 0) l.impVoceContiVuoti(chiusi),
      l.impVoceGruppiCategorie(piano.gruppi.length, categorie, nascoste),
      l.impVoceTransazioni(
        transazioni,
        primo == null ? '' : l.impVocePeriodo(primo.nome, ultimo!.nome),
      ),
      if (_budget == null)
        l.impVoceSenzaBudgetCsv
      else
        l.impVoceAssegnazioni(piano.assegnazioni.length, mesi),
      if (_budgetCompleto != null) _vocePianificate(l, piano),
    ];
    return [
      Text(l.impVerraImportato, style: stileIntestazione),
      const SizedBox(height: 8),
      for (final v in voci)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $v', style: stile(dimensione: 14)),
        ),
      if (piano.ricorrenzeScartate.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          l.impProgrammateScartate,
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
        for (final r in piano.ricorrenzeScartate)
          Text(
            '– ${r(l)}',
            style: stile(dimensione: 13, colore: Colori.testoTenue),
          ),
      ],
      if (_budgetCompleto == null) ...[
        const SizedBox(height: 8),
        Text(
          l.impSenzaYfull,
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
      ],
    ];
  }

  String _vocePianificate(AppLocalizations l, PianoYnab4 piano) {
    final variabili = piano.ricorrenze.where((r) => r.importo == 0).length;
    return l.impVocePianificate(piano.ricorrenze.length, variabili);
  }
}
