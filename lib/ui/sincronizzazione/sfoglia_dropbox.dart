// SPDX-License-Identifier: GPL-3.0-or-later
/// Finestra per scegliere una cartella di Dropbox senza scriverne il percorso.
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/dropbox.dart';
import '../../l10n/contesto.dart';

/// Nome di una sottocartella di budget: l'id, da solo o seguito dal nome.
final _cartellaDiBudget = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(_.*)?$',
);

/// Quante sottocartelle si controllano al massimo, per cercare i budget.
const _daControllare = 60;

/// Apre la finestra e restituisce il percorso scelto (`/DuckySaving`), o
/// `null` se si chiude senza scegliere.
Future<String?> sfogliaDropbox(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => const Dialog.fullscreen(child: _SfogliaDropbox()),
);

class _SfogliaDropbox extends StatefulWidget {
  const _SfogliaDropbox();

  @override
  State<_SfogliaDropbox> createState() => _SfogliaDropboxState();
}

class _SfogliaDropboxState extends State<_SfogliaDropbox> {
  /// Cartella mostrata; vuota per l'inizio di Dropbox.
  String _percorso = '';

  /// Sottocartelle, senza quelle dei singoli budget.
  List<String>? _cartelle;

  /// Budget che stanno direttamente nella cartella mostrata.
  int _budget = 0;

  /// Sottocartelle che contengono budget.
  final _conBudget = <String>{};

  String? _errore;

  /// Cambia a ogni lettura: le risposte di quelle vecchie si scartano.
  int _giro = 0;

  @override
  void initState() {
    super.initState();
    _apri('');
  }

  Future<List<String>> _sottocartelle(String percorso) async {
    final connessione = await DropboxSalvato.richiedi();
    return [
      for (final v in await connessione.elenca(percorso))
        if (v['.tag'] == 'folder') v['name'] as String,
    ];
  }

  Future<void> _apri(String percorso) async {
    final giro = ++_giro;
    setState(() {
      _percorso = percorso;
      _cartelle = null;
      _budget = 0;
      _conBudget.clear();
      _errore = null;
    });
    bool superato() => !mounted || giro != _giro;
    final List<String> tutte;
    try {
      tutte = await _sottocartelle(percorso);
    } catch (e) {
      if (superato()) return;
      setState(
        () => _errore = e is ErroreDropbox
            ? e.messaggio
            : context.l.sncNonRiescoLeggereDropbox,
      );
      return;
    }
    if (superato()) return;
    final cartelle = [
      for (final c in tutte)
        if (!_cartellaDiBudget.hasMatch(c)) c,
    ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    setState(() {
      _cartelle = cartelle;
      _budget = tutte.length - cartelle.length;
    });
    // Una alla volta, dopo aver mostrato l'elenco: serve solo a evidenziare.
    for (final c in cartelle.take(_daControllare)) {
      try {
        final dentro = await _sottocartelle('$percorso/$c');
        if (superato()) return;
        if (dentro.any(_cartellaDiBudget.hasMatch)) {
          setState(() => _conBudget.add(c));
        }
      } catch (_) {
        // Senza evidenza: la cartella si può comunque aprire.
        return;
      }
    }
  }

  void _su() => _apri(_percorso.substring(0, _percorso.lastIndexOf('/')));

  @override
  Widget build(BuildContext context) {
    final inCima = _percorso.isEmpty;
    return PopScope<String>(
      // Il tasto indietro risale di una cartella prima di chiudere.
      canPop: inCima,
      onPopInvokedWithResult: (chiusa, _) {
        if (!chiusa) _su();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.l.chiudi,
            icon: const Icon(Icons.close),
            // pop e non maybePop: chiude anche da una sottocartella.
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(context.l.sncScegliCartella),
        ),
        body: Column(
          children: [
            ListTile(
              leading: IconButton(
                tooltip: context.l.sncCartellaSuperiore,
                icon: const Icon(Icons.arrow_upward),
                onPressed: inCima ? null : _su,
              ),
              title: Text(inCima ? 'Dropbox' : 'Dropbox$_percorso'),
              subtitle: _budget == 0
                  ? null
                  : Text(context.l.sncContieneBudget(_budget)),
            ),
            const Divider(height: 1),
            Expanded(child: _elenco(context)),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: inCima || _errore != null || _cartelle == null
                  ? null
                  : () => Navigator.pop(context, _percorso),
              child: Text(context.l.sncScegliQuesta),
            ),
          ),
        ),
      ),
    );
  }

  Widget _elenco(BuildContext context) {
    final errore = _errore;
    if (errore != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(errore, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(context.l.sncPuoiChiudere, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _apri(_percorso),
                child: Text(context.l.sncRiprova),
              ),
            ],
          ),
        ),
      );
    }
    final cartelle = _cartelle;
    if (cartelle == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (cartelle.isEmpty) {
      return Center(child: Text(context.l.sncNessunaSottocartella));
    }
    final colore = Theme.of(context).colorScheme.primary;
    return ListView.builder(
      itemCount: cartelle.length,
      itemBuilder: (_, i) {
        final nome = cartelle[i];
        final piena = _conBudget.contains(nome);
        return ListTile(
          leading: Icon(
            piena ? Icons.folder_special : Icons.folder_outlined,
            color: piena ? colore : null,
          ),
          title: Text(
            nome,
            style: piena ? const TextStyle(fontWeight: FontWeight.bold) : null,
          ),
          subtitle: piena
              ? Text(
                  context.l.sncContieneBudgetCondivisi,
                  style: TextStyle(color: colore),
                )
              : null,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _apri('$_percorso/$nome'),
        );
      },
    );
  }
}
