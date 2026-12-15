/// "Copie del budget": salvare a mano una copia del budget aperto e
/// tornarci se qualcosa va storto.
library;

import 'package:material_ui/material_ui.dart';

import '../dati/registro_errori.dart';
import 'formati.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Apre la finestra delle copie del budget aperto.
Future<void> mostraCopieBudget(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _CopieBudget());

/// Giorno e ora di una copia, per esempio «01/12/2026 alle 10:30».
String momentoCopia(DateTime m) =>
    '${dataCompleta(m)} alle ${dueCifre(m.hour)}:${dueCifre(m.minute)}';

class _CopieBudget extends StatefulWidget {
  const _CopieBudget();

  @override
  State<_CopieBudget> createState() => _CopieBudgetState();
}

class _CopieBudgetState extends State<_CopieBudget> {
  List<DateTime>? _copie;
  String? _messaggio;
  bool _inCorso = false;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  Future<void> _ricarica() async {
    final stato = StatoApp.leggi(context);
    final copie = await stato.archivio!.copie(stato.budget!);
    if (mounted) setState(() => _copie = copie);
  }

  Future<void> _lavora(Future<String> Function() azione) async {
    if (_inCorso) return;
    setState(() => _inCorso = true);
    String messaggio;
    try {
      messaggio = await azione();
    } catch (e) {
      messaggio = spazioEsaurito(e)
          ? 'Non ci sono riuscito: lo spazio su disco è esaurito.'
          : 'Non ci sono riuscito: $e';
    }
    if (!mounted) return;
    setState(() {
      _inCorso = false;
      _messaggio = messaggio;
    });
    await _ricarica();
  }

  Future<void> _salva() => _lavora(() async {
    final stato = StatoApp.leggi(context);
    final m = await stato.archivio!.salvaCopia(stato.budget!, stato.db);
    return 'Copia salvata: ${momentoCopia(m)}.';
  });

  Future<void> _ripristina(DateTime momento) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tornare a questa copia?'),
        content: Text(
          'Il budget torna com\'era il ${momentoCopia(momento)}. '
          'Prima salvo una copia di com\'è adesso, così puoi tornare '
          'indietro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Ripristina'),
          ),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await _lavora(() async {
      final stato = StatoApp.leggi(context);
      final prima = await stato.archivio!.ripristinaCopia(
        stato.budget!,
        stato.db,
        momento,
        chiave: stato.chiave,
      );
      return 'Budget riportato al ${momentoCopia(momento)}. Com\'era prima '
          'è nella copia del ${momentoCopia(prima)}.';
    });
  }

  Future<void> _elimina(DateTime momento) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminare la copia?'),
        content: Text('La copia del ${momentoCopia(momento)} non si recupera.'),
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
    if (si != true || !mounted) return;
    await _lavora(() async {
      final stato = StatoApp.leggi(context);
      await stato.archivio!.eliminaCopia(stato.budget!, momento);
      return 'Copia del ${momentoCopia(momento)} eliminata.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final copie = _copie;
    return AlertDialog(
      title: Text(
        'Copie del budget',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Salva una copia prima di un cambiamento grosso: se qualcosa '
                'va storto, il budget torna com\'era. Le copie restano '
                'finché non le elimini, sul dispositivo e fuori dalla '
                'sincronizzazione.',
                style: stile(dimensione: 13, colore: Colori.testoTenue),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _inCorso ? null : _salva,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Salva una copia ora'),
                ),
              ),
            ),
            if (_messaggio != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  _messaggio!,
                  style: stile(dimensione: 13, colore: Colori.accentoScuro),
                ),
              ),
            const SizedBox(height: 8),
            if (copie == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Caricamento in corso',
                  ),
                ),
              )
            else if (copie.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Non ci sono ancora copie.',
                  style: stile(colore: Colori.testoTenue),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final m in copie)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(momentoCopia(m)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: _inCorso ? null : () => _ripristina(m),
                              child: const Text('Ripristina'),
                            ),
                            IconButton(
                              tooltip: 'Elimina la copia',
                              onPressed: _inCorso ? null : () => _elimina(m),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Chiudi'),
        ),
      ],
    );
  }
}
