// SPDX-License-Identifier: GPL-3.0-or-later
/// Avviso nel Budget quando ci sono ricorrenti arrivate a scadenza e ancora
/// da confermare: finché non si confermano non contano nel Budget.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../formati.dart';
import '../ricorrenti/schermata_ricorrenti.dart';
import '../stato_app.dart';
import '../tema.dart';

/// "1 ricorrente da confermare", "3 ricorrenti da confermare".
String testoAvvisoRicorrenti(AppLocalizations l, int quante) =>
    l.avvisoRicorrentiTitolo(quante);

/// Seconda riga dell'avviso: da quando sono in attesa e perché contano.
String dettaglioAvvisoRicorrenti(
  AppLocalizations l,
  List<RigaDaConfermare> righe,
) {
  final prima = righe.first.scadenza.data;
  final dal = righe.length == 1
      ? l.avvisoRicorrentiScadenza(dataCompleta(prima))
      : l.avvisoRicorrentiAttesa(dataCompleta(prima));
  return l.avvisoRicorrentiDettaglio(dal, righe.length);
}

/// "Previste fino a fine mese 150,00 €": le uscite ricorrenti che devono
/// ancora cadere nel mese in corso. Compare solo se [mese] è il mese di oggi
/// e c'è qualcosa da pagare. Su desktop sta accanto a "Speso nel mese".
class SpesePreviste extends StatelessWidget {
  const SpesePreviste({super.key, required this.mese, this.telefono = false});

  final Mese mese;
  final bool telefono;

  @override
  Widget build(BuildContext context) {
    if (!mese.contiene(DateTime.now())) return const SizedBox.shrink();
    return Osserva<({int totale, int variabili})>(
      chiave: mese,
      carica: (db) => db.spesePreviste(),
      caricamento: const SizedBox.shrink(),
      builder: (context, previste) {
        if (previste.totale <= 0 && previste.variabili <= 0) {
          return const SizedBox.shrink();
        }
        final stileTenue = stile(dimensione: 13, colore: Colori.testoTenue);
        final variabili = previste.variabili;
        final testo = Text.rich(
          key: const Key('spese-previste'),
          TextSpan(
            style: stileTenue,
            children: [
              TextSpan(text: '${context.l.previsteFinoAFineMese} '),
              TextSpan(
                text: formattaImporto(previste.totale, conValuta: true),
                style: stile(dimensione: 13, peso: 600),
              ),
              if (variabili > 0)
                TextSpan(text: context.l.previsteVariabili(variabili)),
            ],
          ),
        );
        final toccabile = InkWell(
          onTap: () => mostraSpesePreviste(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: testo,
          ),
        );
        return telefono
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: toccabile,
                ),
              )
            : toccabile;
      },
    );
  }
}

/// L'elenco delle spese dietro "Previste fino a fine mese", con lo stesso
/// totale mostrato nel Budget.
Future<void> mostraSpesePreviste(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        contesto.l.previsteElencoTitolo,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        key: const Key('elenco-spese-previste'),
        width: 520,
        child: Osserva<List<SpesaPrevista>>(
          carica: (db) => db.elencoSpesePreviste(),
          caricamento: SizedBox(
            height: 120,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: contesto.l.caricamentoInCorso,
              ),
            ),
          ),
          builder: (context, spese) => _ElencoSpesePreviste(spese: spese),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contesto).pop(),
          child: Text(contesto.l.chiudi),
        ),
      ],
    ),
  );
}

class _ElencoSpesePreviste extends StatelessWidget {
  const _ElencoSpesePreviste({required this.spese});

  final List<SpesaPrevista> spese;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final totale = spese.fold(0, (s, x) => s + x.importo);
    final variabili = spese.where((x) => x.importo <= 0).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final s in spese)
                ListTile(
                  dense: true,
                  title: Text(
                    s.beneficiario ?? l.previsteSenzaBeneficiario,
                    style: stile(peso: 600),
                  ),
                  subtitle: Text(
                    [
                      dataCompleta(s.data),
                      s.conto,
                      if (s.categoria != null) s.categoria!,
                    ].join(' · '),
                    style: stile(dimensione: 12, colore: Colori.testoTenue),
                  ),
                  trailing: Text(
                    s.importo > 0
                        ? formattaImporto(s.importo, conValuta: true)
                        : l.previsteImportoVariabile,
                    style: stile(peso: 600),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Row(
            key: const Key('totale-spese-previste'),
            children: [
              Text(l.previsteTotale, style: stile(peso: 700)),
              const Spacer(),
              Text(
                formattaImporto(totale, conValuta: true) +
                    (variabili > 0 ? l.previsteVariabili(variabili) : ''),
                style: stile(peso: 700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// L'avviso: compare solo se ci sono scadenze in attesa. Su desktop il
/// pulsante porta alla sezione Ricorrenti, sul telefono apre la schermata.
class AvvisoRicorrenti extends StatelessWidget {
  const AvvisoRicorrenti({super.key, this.telefono = false});

  final bool telefono;

  @override
  Widget build(BuildContext context) {
    return Osserva<List<RigaDaConfermare>>(
      carica: (db) => db.elencoDaConfermare(),
      caricamento: const SizedBox.shrink(),
      builder: (context, righe) {
        if (righe.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: telefono
              ? const EdgeInsets.fromLTRB(12, 10, 12, 2)
              : const EdgeInsets.only(top: 16),
          child: _Avviso(righe: righe, telefono: telefono),
        );
      },
    );
  }
}

class _Avviso extends StatelessWidget {
  const _Avviso({required this.righe, required this.telefono});

  final List<RigaDaConfermare> righe;
  final bool telefono;

  void _apri(BuildContext context) {
    if (telefono) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SchermataRicorrenti()),
      );
    } else {
      StatoApp.leggi(context).sezione = Sezione.ricorrenti;
    }
  }

  @override
  Widget build(BuildContext context) {
    final testi = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          testoAvvisoRicorrenti(context.l, righe.length),
          style: stile(peso: 600, colore: Colori.accentoScuro),
        ),
        Text(
          dettaglioAvvisoRicorrenti(context.l, righe),
          style: stile(dimensione: 12, colore: Colori.testoTenue),
        ),
      ],
    );
    return Material(
      key: const Key('avviso-ricorrenti'),
      color: Colori.fondoAvviso,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.bordoAvviso),
        borderRadius: BorderRadius.circular(Colori.raggio + 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _apri(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.event_repeat, size: 20, color: Colori.accentoScuro),
              const SizedBox(width: 12),
              Expanded(child: testi),
              const SizedBox(width: 8),
              if (telefono)
                Icon(Icons.chevron_right, color: Colori.accentoScuro)
              else
                TextButton(
                  onPressed: () => _apri(context),
                  child: Text(context.l.vediEConferma),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
