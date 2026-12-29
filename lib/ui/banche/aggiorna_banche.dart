// SPDX-License-Identifier: GPL-3.0-or-later
/// Aggiornamento dei movimenti dalle banche collegate, raggiungibile da ogni
/// schermata: il tasto nella barra laterale (desktop) o in alto (telefono),
/// con la riga «Aggiornato alle 9:40, 3 nuovi movimenti».
library;

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../banche/enable_banking.dart';
import '../../banche/sessione_condivisa.dart';
import '../../core/movimenti_banca.dart'
    show inSospesoDaJson, movimentiDaJson, nonInEuro;
import '../../core/saldo_banca.dart';
import '../../dati/database.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';
import '../guscio.dart' show larghezzaDesktop;
import '../stato_app.dart';
import '../tema.dart';
import 'movimenti_scaricati.dart';
import 'schermata_banche.dart';

/// Apre Banche: sul desktop come sezione della barra laterale (che resta
/// visibile), sul telefono come schermata con la freccia indietro.
void apriBanche(BuildContext context) {
  if (MediaQuery.sizeOf(context).width >= larghezzaDesktop) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    StatoApp.leggi(context).sezione = Sezione.banche;
  } else {
    final percorso = MaterialPageRoute<void>(
      builder: (_) => const SchermataBanche(),
    );
    Navigator.of(context).push(percorso);
  }
}

/// Esito di un giro di scarico su una o più banche.
class EsitoScarico {
  const EsitoScarico({
    this.nuove = 0,
    this.abbinate = 0,
    this.senza = 0,
    this.dubbi = 0,
    this.giroconti = 0,
    this.problemi = const [],
    this.avvisi = const [],
    this.daRinnovare = const [],
  });

  final int nuove, abbinate, senza, dubbi, giroconti;

  /// Un blocco per ogni conto che non si è potuto scaricare: banca e conto,
  /// poi il motivo sulla riga sotto.
  final List<String> problemi;

  /// Cose da sapere che non sono errori: il conto è stato aggiornato (per
  /// esempio movimenti non in euro, che non si importano).
  final List<String> avvisi;

  /// Banche (una volta sola ciascuna) con il consenso da rinnovare in questo
  /// giro, anche se erano già segnate in rosso nella schermata Banche.
  final List<String> daRinnovare;

  /// Movimenti arrivati per la prima volta, di qualunque esito.
  int get nuovi => nuove + abbinate + dubbi;

  /// Il testo completo, per la schermata Banche.
  String riepilogo(AppLocalizations l) => [
    '${l.bnEsitoNuove(nuove, abbinate)}'
        '${dubbi > 0 ? l.bnEsitoDaAbbinare(dubbi) : ''}'
        '${giroconti > 0 ? l.bnEsitoTrasferimenti(giroconti) : ''}'
        '${senza > 0 ? l.bnEsitoDaCategorizzare(senza) : ''}.',
    if (problemi.isNotEmpty) l.bnContiNonAggiornati(problemi.length),
    ...problemi,
    if (avvisi.isNotEmpty) l.bnDaSapere,
    ...avvisi,
  ].join('\n\n');
}

String _problema(CollegamentoBanca c, String motivo) =>
    '${c.banca} · ${c.descrizione.trim()}\n$motivo';

/// «Aggiornato alle 9:40, 3 nuovi movimenti».
String testoAggiornato(AppLocalizations l, DateTime quando, int nuovi) {
  final ora = '${quando.hour}:${quando.minute.toString().padLeft(2, '0')}';
  return l.bnAggiornatoAlle(ora, l.bnNuoviMovimenti(nuovi));
}

/// Il client di Enable Banking con le credenziali del portachiavi.
Future<EnableBanking> clientBanca() async {
  final id = await segretiBanca.idApp();
  final pem = await segretiBanca.chiavePem();
  if (id == null || id.isEmpty || pem == null) {
    throw ErroreBanca(lCorrente.errBancaMancanoCredenziali);
  }
  return EnableBanking(
    idApp: id,
    chiave: leggiChiavePem(pem),
    trasporto: trasportoBanca,
  );
}

/// Stato dello scarico, uno per tutta l'app: il tasto, la riga e la
/// schermata Banche vedono lo stesso giro in corso.
class AggiornatoreBanche extends ChangeNotifier {
  bool _inCorso = false;
  DateTime? _quando;
  int _nuovi = 0;

  bool get inCorso => _inCorso;

  /// Quando è finito l'ultimo giro; `null` se non ce n'è stato uno.
  DateTime? get quando => _quando;

  /// Movimenti nuovi dell'ultimo giro.
  int get nuovi => _nuovi;

  /// Scarica i movimenti di [collegamenti]. `null` se un altro giro è già in
  /// corso. Gli errori di una banca finiscono in [EsitoScarico.problemi]; chi
  /// manca di credenziali fa lanciare un [ErroreBanca].
  Future<EsitoScarico?> scarica(
    DatabaseDuckySaving db,
    List<CollegamentoBanca> collegamenti,
    AppLocalizations l, {
    SessioneCondivisa? condivisa,
  }) async {
    if (_inCorso) return null;
    _inCorso = true;
    notifyListeners();
    try {
      final client = await clientBanca();
      var nuove = 0, abbinate = 0, senza = 0, dubbi = 0;
      final idNuove = <String>[];
      final problemi = <String>[];
      final avvisi = <String>[];
      final daRinnovare = <String>[];
      void rinnova(CollegamentoBanca c) {
        if (!daRinnovare.contains(c.banca)) daRinnovare.add(c.banca);
      }

      // Un conto chiuso non riceve movimenti: niente chiamate alla banca.
      final chiusi = {
        for (final c in await db.select(db.conti).get())
          if (c.chiuso) c.id,
      };
      for (final c in collegamenti) {
        if (chiusi.contains(c.contoId)) continue;
        // Un altro dispositivo può aver rinnovato il consenso.
        await condivisa?.adotta(segretiBanca, c.id);
        final s = await segretiBanca.sessione(c.id);
        if (s == null || c.scadenzaConsenso.isBefore(DateTime.now())) {
          await segretiBanca.impostaDaRinnovare(c.id, true);
          rinnova(c);
          problemi.add(
            _problema(
              c,
              s == null && !c.scadenzaConsenso.isBefore(DateTime.now())
                  ? l.bnMancaSessione
                  : l.bnConsensoScadutoRinnova,
            ),
          );
          continue;
        }
        var dal = c.ultimoScarico == null
            ? DateTime.now().subtract(const Duration(days: giorniPrimoScarico))
            : c.ultimoScarico!.subtract(
                const Duration(days: giorniSovrapposizione),
              );
        if (c.dataInizio case final inizio? when inizio.isAfter(dal)) {
          dal = inizio;
        }
        try {
          var uid = s.uid;
          List<Object?> righe;
          try {
            righe = await client.movimenti(uid, dal);
          } on ErroreBanca catch (e) {
            // Sessione revocata: forse un altro dispositivo ne ha una nuova.
            if (!e.consensoScaduto ||
                condivisa == null ||
                !await condivisa.adotta(segretiBanca, c.id)) {
              rethrow;
            }
            uid = (await segretiBanca.sessione(c.id))!.uid;
            righe = await client.movimenti(uid, dal);
          }
          await _leggiSaldi(client, db, c, uid);
          final esito = await db.importaMovimentiBanca(
            c.contoId,
            movimentiDaJson(righe),
            uid: c.id,
          );
          nuove += esito.nuove;
          abbinate += esito.abbinate;
          senza += esito.daCategorizzare;
          dubbi += esito.daAbbinare;
          idNuove.addAll(esito.idNuove);
          final fuoriEuro = nonInEuro(righe);
          await segretiBanca.salvaNonInEuro(c.id, fuoriEuro);
          if (fuoriEuro > 0) {
            avvisi.add(_problema(c, l.bnNonInEuroAvviso(fuoriEuro)));
          }
          await segretiBanca.salvaErroreScarico(c.id, null);
          await segretiBanca.salvaSospesi(c.id, inSospesoDaJson(righe));
          await segretiBanca.impostaDaRinnovare(c.id, false);
        } on ErroreBanca catch (e) {
          if (e.consensoScaduto) {
            await segretiBanca.impostaDaRinnovare(c.id, true);
            rinnova(c);
          }
          problemi.add(_problema(c, e.messaggio));
          if (!e.consensoScaduto) {
            await segretiBanca.salvaErroreScarico(c.id, e.messaggio);
          }
        } catch (e) {
          // Qualunque altro errore resta di questo conto: gli altri si
          // scaricano e i trasferimenti si uniscono.
          debugPrint('Banche: ${c.banca}: $e');
          problemi.add(_problema(c, l.bnNonRiuscito('$e')));
          await segretiBanca.salvaErroreScarico(c.id, l.bnNonRiuscito('$e'));
        }
      }
      // Bonifici tra conti propri (per esempio da ING a Webank): l'uscita
      // e l'entrata diventano un trasferimento, non una spesa e un'entrata.
      final giroconti = await db.unisciTrasferimentiBanca(idNuove);
      await db.legaRicorrentiArrivate();
      final esito = EsitoScarico(
        nuove: nuove,
        abbinate: abbinate,
        senza: senza,
        dubbi: dubbi,
        giroconti: giroconti,
        problemi: problemi,
        avvisi: avvisi,
        daRinnovare: daRinnovare,
      );
      _quando = DateTime.now();
      _nuovi = esito.nuovi;
      return esito;
    } finally {
      _inCorso = false;
      notifyListeners();
    }
  }
}

/// Legge i saldi della banca e li scrive nel budget (si sincronizzano). Un
/// errore qui non ferma lo scarico: se la banca non li dà, resta il saldo di
/// prima (anche quello vecchio del portachiavi), oppure «nessun saldo» se non
/// ce n'era.
Future<void> _leggiSaldi(
  EnableBanking client,
  DatabaseDuckySaving db,
  CollegamentoBanca c,
  String uid,
) async {
  final ora = DateTime.now();
  try {
    final saldi = saldiDaJson(await client.saldi(uid), quando: ora);
    await db.salvaSaldiBanca(c.id, saldi);
  } on ErroreBanca {
    if (c.saldi == null && await segretiBanca.saldi(c.id) == null) {
      await db.salvaSaldiBanca(c.id, SaldiBanca(letti: ora));
    }
  }
}

/// Problema con la banca, in una finestra che resta finché non si chiude.
/// Con [daRinnovare] (le banche il cui consenso va rinnovato) la finestra le
/// elenca e offre «Rinnova»: vale `true` se si preme quel tasto.
Future<bool> mostraProblemaBanca(
  BuildContext context,
  String testo, {
  List<String> daRinnovare = const [],
}) async {
  debugPrint('Banche: $testo');
  final rinnova = daRinnovare.isNotEmpty;
  final scelta = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      // Con tante banche il testo è lungo: deve poter scorrere.
      scrollable: true,
      title: Text(
        rinnova ? context.l.bnBancheDaRinnovare : context.l.bnProblemaBanca,
        style: TextStyle(color: Colori.errore),
      ),
      content: SizedBox(
        width: 480,
        child: SelectableText(
          rinnova
              ? '${context.l.bnDaRinnovareElenco(daRinnovare.join(', '))}\n\n$testo'
              : testo,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: testo)),
          child: Text(context.l.bnCopia),
        ),
        if (rinnova)
          FilledButton(
            key: const Key('rinnova-banche'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l.bnRinnova),
          ),
        rinnova
            ? TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l.chiudi),
              )
            : FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l.chiudi),
              ),
      ],
    ),
  );
  return scelta ?? false;
}

void apriMovimentiScaricati(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => const SchermataMovimentiScaricati()),
);

/// Un tocco: aggiorna tutte le banche collegate. Sul telefono l'esito esce in
/// una barra in basso che porta a «Movimenti scaricati»; sul desktop lo
/// mostra la riga nella barra laterale ([conAvviso] falso).
Future<void> aggiornaTutteLeBanche(
  BuildContext context, {
  bool conAvviso = true,
}) async {
  final stato = StatoApp.leggi(context);
  final aggiornatore = stato.aggiornatoreBanche;
  if (aggiornatore.inCorso) return;
  final db = stato.db;
  final messaggi = ScaffoldMessenger.maybeOf(context);
  var collegamenti = await db.elencoCollegamentiBanca();
  // La prima volta si sceglie da quando importare.
  for (final c in collegamenti) {
    if (c.ultimoScarico == null && !c.inizioScelto) {
      if (!context.mounted) return;
      final scelta = await scegliDataInizio(context, c);
      if (scelta == null) return;
      await db.impostaDataInizio(c.id, scelta.data);
    }
  }
  collegamenti = await db.elencoCollegamentiBanca();
  if (!context.mounted) return;
  try {
    final condivisa = await stato.sessioneCondivisa();
    if (!context.mounted) return;
    final esito = await aggiornatore.scarica(
      db,
      collegamenti,
      context.l,
      condivisa: condivisa,
    );
    if (esito == null || !context.mounted) return;
    if (esito.problemi.isNotEmpty) {
      final rinnova = await mostraProblemaBanca(
        context,
        esito.riepilogo(context.l),
        daRinnovare: esito.daRinnovare,
      );
      // Dal desktop o dal telefono: si apre Banche, dove «Rinnova» è sulla riga.
      if (rinnova && context.mounted) {
        apriBanche(context);
      }
    } else if (conAvviso) {
      messaggi
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              testoAggiornato(context.l, aggiornatore.quando!, esito.nuovi),
            ),
            action: SnackBarAction(
              label: context.l.bnVedi,
              onPressed: () => apriMovimentiScaricati(context),
            ),
          ),
        );
    }
  } on ErroreBanca catch (e) {
    if (context.mounted) await mostraProblemaBanca(context, e.messaggio);
  } catch (e) {
    if (context.mounted) {
      await mostraProblemaBanca(context, context.l.bnNonRiuscito('$e'));
    }
  }
}

/// Icona di aggiornamento: compare con almeno una banca collegata e
/// diventa un indicatore mentre scarica. [chiaro] per lo sfondo scuro della
/// barra laterale.
class PulsanteAggiornaBanche extends StatelessWidget {
  const PulsanteAggiornaBanche({
    super.key,
    this.chiaro = false,
    this.conAvviso = true,
  });

  final bool chiaro;
  final bool conAvviso;

  @override
  Widget build(BuildContext context) {
    final aggiornatore = StatoApp.leggi(context).aggiornatoreBanche;
    return Osserva<int>(
      carica: (db) async => (await db.elencoCollegamentiBanca()).length,
      caricamento: const SizedBox.shrink(),
      builder: (context, quante) {
        if (quante == 0) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: aggiornatore,
          builder: (context, _) => aggiornatore.inCorso
              ? Tooltip(
                  message: context.l.bnScaricoMovimenti,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: context.l.caricamentoInCorso,
                      ),
                    ),
                  ),
                )
              : IconButton(
                  key: const Key('aggiorna-banche'),
                  tooltip: quante == 1
                      ? context.l.bnAggiornaDallaBanca
                      : context.l.bnAggiornaDalleBanche,
                  color: chiaro ? Colori.barraTestoTenue : null,
                  icon: const Icon(Icons.sync),
                  onPressed: () =>
                      aggiornaTutteLeBanche(context, conAvviso: conAvviso),
                ),
        );
      },
    );
  }
}

/// Sotto il nome nella barra laterale: l'esito dell'ultimo aggiornamento,
/// che porta a «Movimenti scaricati».
class RigaAggiornamentoBanche extends StatelessWidget {
  const RigaAggiornamentoBanche({super.key});

  @override
  Widget build(BuildContext context) {
    final aggiornatore = StatoApp.leggi(context).aggiornatoreBanche;
    return ListenableBuilder(
      listenable: aggiornatore,
      builder: (context, _) {
        final quando = aggiornatore.quando;
        if (quando == null || aggiornatore.inCorso) {
          return const SizedBox.shrink();
        }
        return InkWell(
          key: const Key('riga-aggiornato'),
          onTap: () => apriMovimentiScaricati(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Text(
              testoAggiornato(context.l, quando, aggiornatore.nuovi),
              style: stile(dimensione: 12, colore: Colori.barraTestoTenue),
            ),
          ),
        );
      },
    );
  }
}
