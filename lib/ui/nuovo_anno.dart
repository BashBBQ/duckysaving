/// Finestra "Nuovo anno da questo budget": nome, mese di partenza, mese
/// modello e riporto del disponibile, poi crea il budget nuovo e lo apre.
library;

import 'package:material_ui/material_ui.dart';

import '../core/mese.dart';
import '../dati/archivio_budget.dart';
import '../dati/nuovo_anno.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Crea un budget nuovo partendo da quello aperto. [oggi] serve ai test.
Future<void> mostraNuovoAnno(BuildContext context, {DateTime? oggi}) async {
  final stato = StatoApp.leggi(context);
  final voce = stato.budget;
  if (stato.archivio == null || voce == null) return;
  final esito = await showDialog<({VoceBudget voce, Mese partenza})>(
    context: context,
    builder: (_) => _NuovoAnno(stato, voce, oggi ?? DateTime.now()),
  );
  if (esito == null) return;
  await stato.apriBudget(
    esito.voce,
    mese: esito.partenza,
    chiave: stato.chiave,
  );
}

class _NuovoAnno extends StatefulWidget {
  const _NuovoAnno(this.stato, this.voce, this.oggi);

  final StatoApp stato;
  final VoceBudget voce;
  final DateTime oggi;

  @override
  State<_NuovoAnno> createState() => _NuovoAnnoState();
}

class _NuovoAnnoState extends State<_NuovoAnno> {
  late final Mese _corrente = Mese.di(widget.oggi);
  late Mese _partenza = Mese(widget.oggi.year + 1, 1);

  /// `null`: nessun mese modello, nel budget nuovo va solo il riporto.
  Mese? _modello;
  late final _nome = TextEditingController(
    text: nomeNuovoAnno(widget.voce.nome, _partenza.anno),
  );
  late String _proposto = _nome.text;
  var _riporta = true;
  var _inCorso = false;
  String? _errore;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  /// I mesi da [primo] per [quanti] mesi.
  static List<Mese> _mesi(Mese primo, int quanti) {
    final mesi = [primo];
    while (mesi.length < quanti) {
      mesi.add(mesi.last.successivo);
    }
    return mesi;
  }

  void _scegliPartenza(Mese mese) => setState(() {
    _partenza = mese;
    // Il nome segue l'anno finché non lo si scrive a mano.
    if (_nome.text == _proposto) {
      _proposto = nomeNuovoAnno(widget.voce.nome, mese.anno);
      _nome.text = _proposto;
    }
  });

  Future<void> _crea() async {
    if (_inCorso) return;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    final stato = widget.stato;
    try {
      // Con un budget condiviso, prima si prendono le modifiche altrui.
      await stato.sincronizza();
      final nuova = await creaNuovoAnno(
        archivio: stato.archivio!,
        voce: widget.voce,
        db: stato.db,
        chiave: stato.chiave,
        nome: _nome.text,
        partenza: _partenza,
        modello: _modello,
        riporta: _riporta,
      );
      if (mounted) {
        Navigator.of(context).pop((voce: nuova, partenza: _partenza));
      }
    } on NomeBudgetNonValido catch (e) {
      _fallito(e.messaggio);
    } catch (e) {
      _fallito('Non riesco a creare il budget: $e');
    }
  }

  void _fallito(String errore) {
    if (!mounted) return;
    setState(() {
      _errore = errore;
      _inCorso = false;
    });
  }

  /// Menu di mesi; con [nessuno] la prima voce è "nessun mese" (`null`).
  Widget _scelta(
    String etichetta,
    Mese? valore,
    List<Mese> mesi,
    ValueChanged<Mese?> cambia, {
    String? nessuno,
  }) => DropdownButtonFormField<Mese?>(
    initialValue: valore,
    isExpanded: true,
    decoration: InputDecoration(labelText: etichetta),
    items: [
      if (nessuno != null) DropdownMenuItem(value: null, child: Text(nessuno)),
      for (final m in mesi) DropdownMenuItem(value: m, child: Text(m.nome)),
    ],
    onChanged: _inCorso ? null : cambia,
  );

  @override
  Widget build(BuildContext context) {
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    return AlertDialog(
      title: Text(
        'Nuovo anno da questo budget',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nome,
                enabled: !_inCorso,
                decoration: InputDecoration(
                  labelText: 'Nome del budget nuovo',
                  errorText: _errore,
                  errorMaxLines: 4,
                ),
              ),
              const SizedBox(height: 12),
              _scelta(
                'Mese di partenza',
                _partenza,
                _mesi(_corrente.indietro(11), 25),
                (m) => _scegliPartenza(m!),
              ),
              const SizedBox(height: 12),
              _scelta(
                'Importi assegnati come in',
                _modello,
                _mesi(_corrente.indietro(12), 13),
                (m) => setState(() => _modello = m),
                nessuno: _riporta
                    ? 'Nessun mese (solo riporto)'
                    : 'Nessun mese',
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Riporta il disponibile delle categorie'),
                subtitle: const Text(
                  'Quello accumulato si aggiunge all\'assegnato del mese di '
                  'partenza.',
                ),
                value: _riporta,
                onChanged: _inCorso
                    ? null
                    : (v) => setState(() => _riporta = v),
              ),
              const SizedBox(height: 8),
              Text(
                'Si copiano conti aperti, categorie, obiettivi ancora da '
                'raggiungere e transazioni ricorrenti. Ogni conto parte con '
                'il saldo che ha prima dell\'1 ${_partenza.nome}. Le '
                'transazioni non si copiano e questo budget non cambia.',
                style: tenue,
              ),
              const SizedBox(height: 8),
              Text(
                'Le banche collegate non si copiano: vanno ricollegate nel '
                'budget nuovo. Anche la condivisione va riattivata.',
                style: stile(dimensione: 13, peso: 600),
              ),
              const SizedBox(height: 8),
              Text(
                'Se dopo registri altri movimenti qui, correggi i saldi nel '
                'budget nuovo da «Modifica conto».',
                style: tenue,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _inCorso ? null : () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _inCorso ? null : _crea,
          child: const Text('Crea e apri'),
        ),
      ],
    );
  }
}
