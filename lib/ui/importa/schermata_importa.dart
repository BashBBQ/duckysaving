/// Schermata "Importa": dai file esportati da YNAB 4 e da fogli di calcolo
/// (Excel, CSV, Google Fogli).
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/mese.dart';
import '../../dati/archivio_budget.dart';
import '../../importa/foglio.dart';
import '../../importa/google.dart';
import '../../importa/importa_ynab4.dart';
import '../../importa/tabella.dart';
import '../../importa/ynab4.dart';
import '../i_miei_budget.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'importa_foglio.dart';

/// Un file scelto dall'utente, già letto come testo.
typedef FileScelto = ({String nome, String testo});

/// Apre la finestra del sistema per scegliere i file di YNAB 4 (i CSV
/// esportati e, se si vuole, `Budget.yfull`).
Future<List<FileScelto>> scegliFileCsv() async {
  final file = await FilePicker.pickFiles(
    dialogTitle: 'Scegli i file esportati da YNAB 4',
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
Future<FileFoglio?> scegliFileFoglio() async {
  final file = await FilePicker.pickFiles(
    dialogTitle: 'Scegli il foglio da importare',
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
Future<bool> salvaModelloFoglio(Uint8List byte) async {
  final dove = await FilePicker.saveFile(
    dialogTitle: 'Salva il modello da compilare',
    fileName: nomeModello,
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
    this.scegliFile = scegliFileCsv,
    this.scegliFoglio = scegliFileFoglio,
    this.scaricaGoogle = scaricaFoglioGoogle,
    this.salvaModello = salvaModelloFoglio,
  });

  /// Come si scelgono i file di YNAB; nei test si sostituisce.
  final Future<List<FileScelto>> Function() scegliFile;

  /// Come si sceglie un foglio di calcolo; nei test si sostituisce.
  final Future<FileFoglio?> Function() scegliFoglio;

  /// Come si scarica un foglio Google dal link; nei test si sostituisce.
  final Future<Uint8List> Function(String link) scaricaGoogle;

  /// Come si salva il modello da compilare; nei test si sostituisce.
  final Future<bool> Function(Uint8List byte) salvaModello;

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
    try {
      file = await leggi();
      if (file != null) fogli = leggiFoglioDiCalcolo(file.nome, file.byte);
    } on FoglioNonValido catch (e) {
      errore = e.messaggio;
    } catch (e) {
      errore = 'Non riesco a leggere il foglio: $e';
    }
    if (!mounted) return;
    if (fogli != null && fogli.every((f) => f.righe.isEmpty)) {
      errore = 'Il foglio è vuoto.';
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
      setState(() => _erroreFoglio = 'Incolla il link del foglio Google.');
      return;
    }
    await _apriFoglio(
      () async =>
          (nome: 'Foglio Google', byte: await widget.scaricaGoogle(link)),
    );
  }

  Future<void> _salvaModello() async {
    final messaggio = ScaffoldMessenger.of(context);
    try {
      final salvato = await widget.salvaModello(modelloDaCompilare());
      if (salvato) {
        messaggio.showSnackBar(
          const SnackBar(content: Text('Modello salvato.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _erroreFoglio = 'Salvataggio non riuscito: $e');
      }
    }
  }

  Future<void> _scegli() async {
    final List<FileScelto> scelti;
    try {
      scelti = await widget.scegliFile();
    } catch (e) {
      setState(() => _errore = 'Non riesco ad aprire i file: $e');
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
        errore =
            '"${f.nome}" non sembra un file esportato da YNAB 4: servono '
            'Register.csv e Budget.csv (e, per le ricorrenti, Budget.yfull).';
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
        errore = e.messaggio;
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
          titolo: 'Nuovo budget',
          azione: 'Crea e importa',
          iniziale: 'Da YNAB 4',
          salva: stato.archivio!.crea,
        );
        if (nuovo == null || !mounted) return;
      }
    }
    setState(() => _inCorso = true);
    final EsitoImportazione esito;
    try {
      if (nuovo == null) {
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
          _errore = 'Importazione non riuscita: $e';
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
          'Importati ${esito.conti} conti, ${esito.categorie} categorie, '
          '${esito.transazioni + esito.trasferimenti * 2} transazioni, '
          '${esito.assegnazioni} assegnazioni e ${esito.ricorrenti} '
          'ricorrenti.',
        ),
      ),
    );
    // Dal primo avvio la schermata è aperta sopra le altre (aprendo un altro
    // budget si è già chiusa).
    if (nuovo == null && navigatore.canPop()) navigatore.pop();
  }

  /// Dove importare quando il budget aperto ha già dei dati.
  Future<_Destinazione?> _chiediDestinazione(bool budgetMultipli) =>
      showDialog<_Destinazione>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            budgetMultipli
                ? 'Questo budget ha già dei dati'
                : 'Sostituire i dati attuali?',
          ),
          content: Text(
            budgetMultipli
                ? 'Puoi importare YNAB in un budget nuovo, lasciando questo '
                      'com\'è, oppure sostituire con YNAB tutti i conti, le '
                      'categorie, le transazioni e le ricorrenti di questo '
                      'budget. Le banche collegate e le regole sui '
                      'beneficiari si tolgono.'
                : 'L\'importazione toglie tutti i conti, le categorie, le '
                      'transazioni e le ricorrenti che ci sono ora e li '
                      'sostituisce con quelli di YNAB. Le banche collegate '
                      'e le regole sui beneficiari si tolgono.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Annulla'),
            ),
            if (budgetMultipli) ...[
              TextButton(
                onPressed: () => Navigator.pop(c, _Destinazione.sostituisci),
                child: const Text('Sostituisci i dati'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, _Destinazione.nuovoBudget),
                child: const Text('Importa in un nuovo budget'),
              ),
            ] else
              FilledButton(
                onPressed: () => Navigator.pop(c, _Destinazione.sostituisci),
                child: const Text('Sostituisci e importa'),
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
                          'Importa',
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
                  'Importa',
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
      color: Colori.bianco,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Da foglio di calcolo',
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 8),
            Text(
              'Un file Excel (.xlsx) o CSV, anche l\'estratto movimenti della '
              'banca, oppure un foglio Google. Può contenere transazioni o '
              'il piano del budget (categorie con l\'importo di ogni mese): '
              'scegli tu le colonne, vedi l\'anteprima e le righe già '
              'presenti, poi importi. I dati che ci sono restano.',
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
                      : () => _apriFoglio(widget.scegliFoglio),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Scegli un file…'),
                ),
                TextButton.icon(
                  onPressed: _caricaFoglio ? null : _salvaModello,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Scarica il modello da compilare'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Foglio Google', style: stile(peso: 600)),
            const SizedBox(height: 4),
            Text(
              'Incolla il link del foglio, condiviso con "Chiunque abbia il '
              'link" (in Google Fogli: Condividi > Accesso generale). Non '
              'serve accedere con il tuo account. In alternativa scarica il '
              'foglio con File > Scarica > Microsoft Excel e scegli il file.',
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
                  child: const Text('Apri'),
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
                style: stile(dimensione: 13, colore: const Color(0xFF8F3A0B)),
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
      color: Colori.bianco,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Da YNAB 4 (YNAB classic)',
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 8),
            Text(
              'In YNAB 4 scegli File > Export: nascono due file, '
              'Register.csv (le transazioni) e Budget.csv (gli importi '
              'assegnati mese per mese). Le transazioni programmate sono '
              'invece in Budget.yfull, nella cartella del budget di YNAB '
              '(…/nome del budget~….ynab4/data1~…/cartella del '
              'dispositivo). Sceglili qui, anche insieme.',
              style: stile(dimensione: 14, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 16),
            _rigaFile('Transazioni', _registro, 'Register.csv'),
            _rigaFile('Budget', _budget, 'Budget.csv (facoltativo)'),
            _rigaFile(
              'Ricorrenti',
              _budgetCompleto,
              'Budget.yfull (facoltativo)',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _inCorso ? null : _scegli,
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('Scegli i file…'),
              ),
            ),
            if (_errore != null) ...[
              const SizedBox(height: 12),
              Text(
                _errore!,
                style: stile(dimensione: 13, colore: const Color(0xFF8F3A0B)),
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
                    _inCorso ? 'Importazione…' : 'Importa questi dati',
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
            semanticLabel: file == null ? 'Da scegliere' : 'Scelto',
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
    final nelBudget = piano.conti.where((c) => !c.fuoriBudget && !c.vuoto);
    final fuori = piano.conti.where((c) => c.fuoriBudget && !c.vuoto);
    final chiusi = piano.conti.where((c) => c.vuoto).length;
    final categorie = piano.categorie.where((c) => !c.nascosta).length;
    final nascoste = piano.categorie.where((c) => c.nascosta).length;
    final transazioni = piano.movimenti.length + piano.trasferimenti.length * 2;
    final primo = piano.primoMese, ultimo = piano.ultimoMese;
    final mesi = piano.assegnazioni.map((a) => a.mese).toSet().length;
    final voci = <String>[
      '${nelBudget.length} conti nel budget'
          '${fuori.isEmpty ? '' : ' e ${fuori.length} fuori budget (${fuori.map((c) => c.nome).join(', ')})'}',
      if (chiusi > 0) '$chiusi conti vuoti, importati come chiusi',
      '${piano.gruppi.length} gruppi e $categorie categorie'
          '${nascoste == 0 ? '' : ', più $nascoste nascoste'}',
      '$transazioni transazioni'
          '${primo == null ? '' : ' da ${primo.nome} a ${ultimo!.nome}'}',
      if (_budget == null)
        'Senza Budget.csv non si importano gli importi assegnati'
      else
        '${piano.assegnazioni.length} assegnazioni in $mesi mesi',
      if (_budgetCompleto != null) _vocePianificate(piano),
    ];
    return [
      Text('Verrà importato', style: stileIntestazione),
      const SizedBox(height: 8),
      for (final v in voci)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $v', style: stile(dimensione: 14)),
        ),
      if (piano.ricorrenzeScartate.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          'Programmate che non si possono importare (si ricreano a mano in '
          'Ricorrenti):',
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
        for (final r in piano.ricorrenzeScartate)
          Text('– $r', style: stile(dimensione: 13, colore: Colori.testoTenue)),
      ],
      if (_budgetCompleto == null) ...[
        const SizedBox(height: 8),
        Text(
          'Le transazioni programmate di YNAB non sono nei CSV: per averle '
          'tra le ricorrenti scegli anche Budget.yfull.',
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
      ],
    ];
  }

  String _vocePianificate(PianoYnab4 piano) {
    final variabili = piano.ricorrenze.where((r) => r.importo == 0).length;
    return '${piano.ricorrenze.length} ricorrenti dalle transazioni '
        'programmate'
        '${variabili == 0 ? '' : ', di cui $variabili con importo variabile '
                  '(lo scrivi a ogni conferma)'}';
  }
}
