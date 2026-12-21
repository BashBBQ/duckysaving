// SPDX-License-Identifier: GPL-3.0-or-later
/// "Copie del budget": salvare a mano una copia del budget aperto e
/// tornarci se qualcosa va storto.
library;

import 'package:material_ui/material_ui.dart';

import '../dati/database.dart' show BudgetDaVersionePiuNuova;
import '../dati/registro_errori.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'formati.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Apre la finestra delle copie del budget aperto.
Future<void> mostraCopieBudget(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _CopieBudget());

/// Giorno e ora di una copia, per esempio «01/12/2026 alle 10:30».
String momentoCopia(AppLocalizations l, DateTime m) => l.momentoCopia(
  dataCompleta(m),
  '${dueCifre(m.hour)}:${dueCifre(m.minute)}',
);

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
    final l = context.l;
    String messaggio;
    try {
      messaggio = await azione();
    } catch (e) {
      messaggio = e is BudgetDaVersionePiuNuova
          ? e.testo(l)
          : spazioEsaurito(e)
          ? l.nonCiSonoRiuscitoDisco
          : l.nonCiSonoRiuscito('$e');
    }
    if (!mounted) return;
    setState(() {
      _inCorso = false;
      _messaggio = messaggio;
    });
    await _ricarica();
  }

  Future<void> _salva() {
    final l = context.l;
    return _lavora(() async {
      final stato = StatoApp.leggi(context);
      final m = await stato.archivio!.salvaCopia(stato.budget!, stato.db);
      return l.copiaSalvata(momentoCopia(l, m));
    });
  }

  Future<void> _ripristina(DateTime momento) async {
    final l = context.l;
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l.tornareCopiaTitolo),
        content: Text(c.l.tornareCopiaTesto(momentoCopia(c.l, momento))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l.ripristina),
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
      return l.budgetRiportato(
        momentoCopia(l, momento),
        momentoCopia(l, prima),
      );
    });
  }

  Future<void> _elimina(DateTime momento) async {
    final l = context.l;
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.l.eliminareCopiaTitolo),
        content: Text(c.l.eliminareCopiaTesto(momentoCopia(c.l, momento))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.l.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(c.l.elimina),
          ),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await _lavora(() async {
      final stato = StatoApp.leggi(context);
      await stato.archivio!.eliminaCopia(stato.budget!, momento);
      return l.copiaEliminata(momentoCopia(l, momento));
    });
  }

  @override
  Widget build(BuildContext context) {
    final copie = _copie;
    return AlertDialog(
      title: Text(
        context.l.copieBudget,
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
                context.l.copieSpiega,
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
                  label: Text(context.l.salvaCopiaOra),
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
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: context.l.caricamentoInCorso,
                  ),
                ),
              )
            else if (copie.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  context.l.nessunaCopia,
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
                        title: Text(momentoCopia(context.l, m)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: _inCorso ? null : () => _ripristina(m),
                              child: Text(context.l.ripristina),
                            ),
                            IconButton(
                              tooltip: context.l.eliminaCopia,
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
          child: Text(context.l.chiudi),
        ),
      ],
    );
  }
}
