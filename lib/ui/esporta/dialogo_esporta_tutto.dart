/// Finestra «Esporta in Excel» di Altro: periodo, anonimizzazione e
/// salvataggio nella cartella scelta.
library;

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../formati.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'esporta.dart' show salvaEsportazione;
import 'esporta_tutto.dart';

/// Apre la finestra. [salva] si sostituisce nei test.
Future<void> mostraEsportaTutto(
  BuildContext context, {
  Future<bool> Function(Uint8List byte, String nome) salva = salvaEsportazione,
}) => showDialog<void>(
  context: context,
  builder: (_) => _EsportaTutto(salva: salva),
);

class _EsportaTutto extends StatefulWidget {
  const _EsportaTutto({required this.salva});

  final Future<bool> Function(Uint8List byte, String nome) salva;

  @override
  State<_EsportaTutto> createState() => _EsportaTuttoState();
}

class _EsportaTuttoState extends State<_EsportaTutto> {
  bool _tutto = true;
  late DateTime _da;
  late DateTime _a;
  bool _anonimo = false;
  bool _inCorso = false;
  String? _errore;

  @override
  void initState() {
    super.initState();
    final oggi = DateTime.now();
    _a = DateTime(oggi.year, oggi.month, oggi.day);
    _da = DateTime(oggi.year, 1, 1);
  }

  Future<void> _scegli(bool inizio) async {
    final scelta = await showDatePicker(
      context: context,
      initialDate: inizio ? _da : _a,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (scelta == null || !mounted) return;
    setState(() {
      if (inizio) {
        _da = scelta;
        if (_a.isBefore(_da)) _a = _da;
      } else {
        _a = scelta;
        if (_a.isBefore(_da)) _da = _a;
      }
    });
  }

  Future<void> _esporta() async {
    if (_inCorso) return;
    final stato = StatoApp.leggi(context);
    final messaggi = ScaffoldMessenger.of(context);
    final navigatore = Navigator.of(context);
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    try {
      final byte = await esportaTuttoInExcel(
        stato.db,
        nomeBudget: stato.budget?.nome ?? 'DuckySaving',
        da: _tutto ? null : _da,
        a: _tutto ? null : _a,
        anonimo: _anonimo,
      );
      final salvato = await widget.salva(
        byte,
        nomeFileTutto(stato.budget?.nome, DateTime.now()),
      );
      if (!salvato) {
        if (mounted) setState(() => _inCorso = false);
        return;
      }
      navigatore.pop();
      messaggi.showSnackBar(
        const SnackBar(content: Text('Budget esportato in Excel.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _inCorso = false;
          _errore = 'Esportazione non riuscita: $e';
        });
      }
    }
  }

  Widget _data(String etichetta, DateTime giorno, bool inizio) => Expanded(
    child: InkWell(
      onTap: _tutto ? null : () => _scegli(inizio),
      child: InputDecorator(
        decoration: InputDecoration(labelText: etichetta, enabled: !_tutto),
        child: Text(dataCompleta(giorno)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Esporta in Excel',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tutto il budget in un file .xlsx: transazioni, budget per '
              'mese, conti, categorie, ricorrenti e informazioni. Importi in '
              'euro con due decimali, date aaaa-mm-gg. Il file resta sul '
              'dispositivo, nella cartella che scegli.',
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 16),
            Text('Periodo', style: stile(peso: 600)),
            RadioGroup<bool>(
              groupValue: _tutto,
              onChanged: (v) => setState(() => _tutto = v!),
              child: const Column(
                children: [
                  RadioListTile(
                    value: true,
                    title: Text('Tutto'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile(
                    value: false,
                    title: Text('Da una data a un\'altra'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            Row(
              children: [
                _data('Dal', _da, true),
                const SizedBox(width: 12),
                _data('Al', _a, false),
              ],
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('anonimizza'),
              value: _anonimo,
              onChanged: (v) => setState(() => _anonimo = v!),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Anonimizza beneficiari e note'),
              subtitle: const Text(
                'I beneficiari diventano «Beneficiario 1», «Beneficiario 2»…; '
                'le note si tolgono. Conti e categorie restano.',
              ),
            ),
            if (_errore != null)
              Text(_errore!, style: stile(colore: coloriDisponibile(-1).testo)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _inCorso ? null : _esporta,
          child: Text(_inCorso ? 'Esporto…' : 'Esporta'),
        ),
      ],
    );
  }
}
