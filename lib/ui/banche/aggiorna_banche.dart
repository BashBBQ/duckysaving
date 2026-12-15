/// Aggiornamento dei movimenti dalle banche collegate, raggiungibile da ogni
/// schermata: il tasto nella barra laterale (desktop) o in alto (telefono),
/// con la riga «Aggiornato alle 9:40, 3 nuovi movimenti».
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../banche/enable_banking.dart';
import '../../core/movimenti_banca.dart'
    show inSospesoDaJson, movimentiDaJson, nonInEuro;
import '../../core/saldo_banca.dart';
import '../../dati/database.dart';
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
  String get riepilogo => [
    'Nuove: $nuove, confermate dalla banca: $abbinate'
        '${dubbi > 0 ? ', da abbinare: $dubbi' : ''}'
        '${giroconti > 0 ? ', trasferimenti tra i tuoi conti: $giroconti' : ''}'
        '${senza > 0 ? ', da categorizzare: $senza' : ''}.',
    if (problemi.isNotEmpty) 'Conti non aggiornati: ${problemi.length}',
    ...problemi,
    if (avvisi.isNotEmpty) 'Da sapere (conti aggiornati comunque):',
    ...avvisi,
  ].join('\n\n');
}

String _problema(CollegamentoBanca c, String motivo) =>
    '${c.banca} · ${c.descrizione.trim()}\n$motivo';

/// «Aggiornato alle 9:40, 3 nuovi movimenti».
String testoAggiornato(DateTime quando, int nuovi) {
  final ora = '${quando.hour}:${quando.minute.toString().padLeft(2, '0')}';
  final movimenti = switch (nuovi) {
    0 => 'nessun nuovo movimento',
    1 => '1 nuovo movimento',
    _ => '$nuovi nuovi movimenti',
  };
  return 'Aggiornato alle $ora, $movimenti';
}

/// Il client di Enable Banking con le credenziali del portachiavi.
Future<EnableBanking> clientBanca() async {
  final id = await segretiBanca.idApp();
  final pem = await segretiBanca.chiavePem();
  if (id == null || id.isEmpty || pem == null) {
    throw const ErroreBanca(
      'Prima inserisci l\'Application ID e importa la chiave .pem.',
    );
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
  ) async {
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
        final s = await segretiBanca.sessione(c.id);
        if (s == null || c.scadenzaConsenso.isBefore(DateTime.now())) {
          await segretiBanca.impostaDaRinnovare(c.id, true);
          rinnova(c);
          problemi.add(
            _problema(
              c,
              s == null && !c.scadenzaConsenso.isBefore(DateTime.now())
                  ? 'Manca la sessione su questo dispositivo: premi «Rinnova».'
                  : 'Consenso scaduto: premi «Rinnova».',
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
          final righe = await client.movimenti(s.uid, dal);
          await _leggiSaldi(client, c.id, s.uid);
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
            avvisi.add(
              _problema(
                c,
                fuoriEuro == 1
                    ? '1 movimento non in euro non importato: il collegamento '
                          'e il consenso sono a posto.'
                    : '$fuoriEuro movimenti non in euro non importati: il '
                          'collegamento e il consenso sono a posto.',
              ),
            );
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
          problemi.add(_problema(c, 'Non riuscito: $e'));
          await segretiBanca.salvaErroreScarico(c.id, 'Non riuscito: $e');
        }
      }
      // Bonifici tra conti propri (per esempio da ING a Webank): l'uscita
      // e l'entrata diventano un trasferimento, non una spesa e un'entrata.
      final giroconti = await db.unisciTrasferimentiBanca(idNuove);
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

/// Legge i saldi della banca e li tiene sul dispositivo. Un errore qui non
/// ferma lo scarico: se la banca non li dà, resta il saldo di prima, oppure
/// «nessun saldo» se non ce n'era.
Future<void> _leggiSaldi(EnableBanking client, String id, String uid) async {
  final ora = DateTime.now();
  try {
    final saldi = saldiDaJson(await client.saldi(uid), quando: ora);
    await segretiBanca.salvaSaldi(id, saldi);
  } on ErroreBanca {
    if (await segretiBanca.saldi(id) == null) {
      await segretiBanca.salvaSaldi(id, SaldiBanca(letti: ora));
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
        rinnova ? 'Banche da rinnovare' : 'Problema con la banca',
        style: const TextStyle(color: Colori.errore),
      ),
      content: SizedBox(
        width: 480,
        child: SelectableText(
          rinnova
              ? 'Da rinnovare: ${daRinnovare.join(', ')}.\n\n$testo'
              : testo,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(text: testo)),
          child: const Text('Copia'),
        ),
        if (rinnova)
          FilledButton(
            key: const Key('rinnova-banche'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Rinnova'),
          ),
        rinnova
            ? TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Chiudi'),
              )
            : FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Chiudi'),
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
    final esito = await aggiornatore.scarica(db, collegamenti);
    if (esito == null || !context.mounted) return;
    if (esito.problemi.isNotEmpty) {
      final rinnova = await mostraProblemaBanca(
        context,
        esito.riepilogo,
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
            content: Text(testoAggiornato(aggiornatore.quando!, esito.nuovi)),
            action: SnackBarAction(
              label: 'Vedi',
              onPressed: () => apriMovimentiScaricati(context),
            ),
          ),
        );
    }
  } on ErroreBanca catch (e) {
    if (context.mounted) await mostraProblemaBanca(context, e.messaggio);
  } catch (e) {
    if (context.mounted) await mostraProblemaBanca(context, 'Non riuscito: $e');
  }
}

/// Icona di aggiornamento: compare solo sul desktop (su Android le banche non
/// sono supportate, DECISIONI 42) con almeno una banca collegata e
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
    // I collegamenti arrivano anche sul telefono con la sincronizzazione, ma
    // lì mancano le credenziali.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    final aggiornatore = StatoApp.leggi(context).aggiornatoreBanche;
    return Osserva<int>(
      carica: (db) async => (await db.elencoCollegamentiBanca()).length,
      caricamento: const SizedBox.shrink(),
      builder: (context, quante) {
        if (quante == 0) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: aggiornatore,
          builder: (context, _) => aggiornatore.inCorso
              ? const Tooltip(
                  message: 'Scarico i movimenti…',
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Caricamento in corso',
                      ),
                    ),
                  ),
                )
              : IconButton(
                  key: const Key('aggiorna-banche'),
                  tooltip: quante == 1
                      ? 'Aggiorna dalla banca'
                      : 'Aggiorna dalle banche',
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
              testoAggiornato(quando, aggiornatore.nuovi),
              style: stile(dimensione: 12, colore: Colori.barraTestoTenue),
            ),
          ),
        );
      },
    );
  }
}
