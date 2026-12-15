/// "I miei budget": elenco dei budget del dispositivo, per aprirne un altro,
/// crearne uno nuovo, rinominarli ed eliminarli.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget.dart';
import '../dati/dropbox.dart';
import '../dati/sincronizzazione.dart';
import 'sincronizzazione/schermata_sincronizzazione.dart';
import 'copie_budget.dart';
import 'formati.dart';
import 'sincronizzazione/luce_sinc.dart';
import 'nuovo_anno.dart';
import 'password.dart';
import 'stato_app.dart';
import 'tema.dart';

/// Apre la finestra con l'elenco dei budget.
Future<void> mostraIMieiBudget(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _IMieiBudget());

/// Chiede il nome di un budget e lo passa a [salva], che lo usa o lancia
/// [NomeBudgetNonValido]; il messaggio compare sotto il campo. Restituisce
/// quello che restituisce [salva], o `null` se si annulla.
Future<T?> chiediNomeBudget<T>(
  BuildContext context, {
  required String titolo,
  required String azione,
  required Future<T> Function(String nome) salva,
  String iniziale = '',
}) {
  final campo = TextEditingController(text: iniziale);
  String? errore;
  var inCorso = false;
  return showDialog<T>(
    context: context,
    builder: (contesto) => StatefulBuilder(
      builder: (contesto, aggiorna) {
        Future<void> conferma() async {
          if (inCorso) return;
          aggiorna(() => inCorso = true);
          try {
            final esito = await salva(campo.text);
            if (contesto.mounted) Navigator.of(contesto).pop(esito);
          } on NomeBudgetNonValido catch (e) {
            aggiorna(() {
              errore = e.messaggio;
              inCorso = false;
            });
          }
        }

        return AlertDialog(
          title: Text(
            titolo,
            style: stile(dimensione: 20, peso: 700, titolo: true),
          ),
          content: SizedBox(
            width: 400,
            child: TextField(
              controller: campo,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nome del budget',
                errorText: errore,
              ),
              onSubmitted: (_) => conferma(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contesto).pop(),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: inCorso ? null : conferma,
              child: Text(azione),
            ),
          ],
        );
      },
    ),
  );
}

/// Crea un budget vuoto e lo apre: si arriva alla schermata di benvenuto.
Future<void> creaNuovoBudget(BuildContext context) async {
  final stato = StatoApp.leggi(context);
  final archivio = stato.archivio;
  if (archivio == null) return;
  final voce = await chiediNomeBudget<VoceBudget>(
    context,
    titolo: 'Nuovo budget',
    azione: 'Crea e apri',
    salva: archivio.crea,
  );
  if (voce != null) await stato.apriBudget(voce);
}

enum _Azione {
  rinomina,
  proteggi,
  cambiaPassword,
  togliPassword,
  nuovoAnno,
  copie,
  backup,
  elimina,
}

/// Mette o toglie la password del budget aperto con [cambia]. Se il budget
/// è condiviso, la condivisione ricomincia con un id nuovo (cifrata o in
/// chiaro) e i file di prima si tolgono dalla cartella condivisa: gli altri
/// dispositivi lo riaprono da "Apri un budget condiviso". Restituisce un
/// avviso da mostrare, o `null`.
Future<String?> _cambiaCifratura(
  StatoApp stato,
  Future<void> Function() cambia,
) async {
  final db = stato.db;
  final info = await RegistroSinc(db).info();
  if (info.attiva) await stato.sincronizza();
  await stato.fermaSinc();
  await cambia();
  String? avviso;
  if (info.attiva) {
    final vecchioId = await RegistroSinc(db).ricomincia();
    try {
      await RegistroSinc.ritira(
        cartellaDa(info.cartella!, DropboxSalvato.richiedi),
        vecchioId!,
      );
    } catch (e) {
      avviso =
          'Non sono riuscito a togliere i file di prima dalla cartella '
          'condivisa ($e): cancella a mano la sottocartella $vecchioId.';
    }
  }
  final archivio = stato.archivio;
  final budget = stato.budget;
  if (archivio != null && budget != null) {
    try {
      await archivio.backup(budget, db);
    } catch (e) {
      debugPrint('Backup non riuscito dopo il cambio di budget: $e');
    }
  }
  await stato.avviaSinc();
  return avviso;
}

class _IMieiBudget extends StatefulWidget {
  const _IMieiBudget();

  @override
  State<_IMieiBudget> createState() => _IMieiBudgetState();
}

class _IMieiBudgetState extends State<_IMieiBudget> {
  List<VoceBudget>? _voci;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  ArchivioBudget get _archivio => StatoApp.leggi(context).archivio!;

  Future<void> _ricarica() async {
    final voci = await _archivio.elenco();
    if (mounted) setState(() => _voci = voci);
  }

  Future<void> _rinomina(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final nuova = await chiediNomeBudget<VoceBudget>(
      context,
      titolo: 'Rinomina budget',
      azione: 'Salva',
      iniziale: voce.nome,
      salva: (nome) => _archivio.rinomina(voce, nome),
    );
    if (nuova == null) return;
    stato.budgetRinominato(nuova);
    await _ricarica();
  }

  /// Sceglie un backup di [voce] e lo apre come budget nuovo.
  Future<void> _ripristina(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final giorni = await _archivio.backupDisponibili(voce);
    if (!mounted) return;
    final giorno = await showDialog<DateTime>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          'Backup di "${voce.nome}"',
          style: stile(dimensione: 20, peso: 700, titolo: true),
        ),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  giorni.isEmpty
                      ? 'Non ci sono ancora backup: se ne fa uno al giorno, '
                            'quando si apre il budget.'
                      : 'Ogni giorno, quando si apre il budget, se ne salva '
                            'una copia; restano le ultime '
                            '${ArchivioBudget.backupDaTenere}. Il backup si '
                            'apre come un budget nuovo: questo non cambia.',
                  style: stile(dimensione: 13, colore: Colori.testoTenue),
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final g in giorni)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(dataCompleta(g)),
                        onTap: () => Navigator.pop(c, g),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    if (giorno == null || !mounted) return;
    Uint8List? chiave;
    if (_archivio.protetto(voce)) {
      chiave = voce.id == stato.budget?.id
          ? stato.chiave
          : await chiediPasswordBudget(
              context,
              nome: voce.nome,
              sblocca: (password) => _archivio.sblocca(voce, password),
            );
      if (chiave == null) return;
    }
    try {
      final nuova = await _archivio.ripristinaBackup(
        voce,
        giorno,
        chiave: chiave,
      );
      await stato.apriBudget(nuova, chiave: chiave);
    } catch (e) {
      if (mounted) {
        setState(() => _errore = 'Non riesco ad aprire il backup: $e');
      }
    }
    if (mounted) await _ricarica();
  }

  Future<void> _proteggi(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final condiviso = (await RegistroSinc(stato.db).info()).attiva;
    if (!mounted) return;
    final avviso = await chiediPasswordNuova<String?>(
      context,
      titolo: 'Proteggi "${voce.nome}"',
      azione: 'Proteggi',
      conVecchia: false,
      spiegazione:
          'Il budget viene cifrato su questo dispositivo e si apre solo con '
          'la password. I backup e le copie salvate a mano di prima, non '
          'cifrati, vengono eliminati.'
          '${condiviso ? ' La cartella condivisa si rifà da capo, cifrata: '
                    'sugli altri dispositivi il budget va riaperto da "Apri '
                    'un budget condiviso", con la stessa password.' : ''}'
          '\n\nAttenzione: la password non si può recuperare. Se la '
          'dimentichi, i dati di questo budget sono persi.',
      esegui: (_, nuova) => _cambiaCifratura(stato, () async {
        final chiave = await _archivio.proteggi(voce, stato.db, nuova!);
        stato.protezioneCambiata(chiave);
      }),
    );
    _dopo(avviso);
  }

  Future<void> _cambiaPassword(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final fatto = await chiediPasswordNuova<bool>(
      context,
      titolo: 'Cambia la password',
      azione: 'Cambia',
      conVecchia: true,
      spiegazione:
          'La password nuova vale anche sugli altri dispositivi che '
          'condividono questo budget, appena si allineano. I dati e i '
          'backup non cambiano.',
      esegui: (vecchia, nuova) async {
        await _archivio.cambiaPassword(voce, vecchia!, nuova!);
        stato.protezioneCambiata(stato.chiave);
        await stato.avviaSinc();
        return true;
      },
    );
    if (fatto == true) _dopo(null, conferma: 'Password cambiata.');
  }

  Future<void> _togliPassword(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final condiviso = (await RegistroSinc(stato.db).info()).attiva;
    if (!mounted) return;
    final avviso = await chiediPasswordNuova<String?>(
      context,
      titolo: 'Togli la password',
      azione: 'Togli la password',
      conVecchia: true,
      conNuova: false,
      spiegazione:
          'Il budget torna in chiaro su questo dispositivo e si apre senza '
          'password. I backup e le copie salvate a mano di prima, cifrati, '
          'vengono eliminati.'
          '${condiviso ? ' La cartella condivisa si rifà da capo, in '
                    'chiaro: sugli altri dispositivi il budget va riaperto '
                    'da "Apri un budget condiviso".' : ''}',
      esegui: (vecchia, _) => _cambiaCifratura(stato, () async {
        await _archivio.togliPassword(voce, stato.db, vecchia!);
        stato.protezioneCambiata(null);
      }),
    );
    _dopo(avviso);
  }

  void _dopo(String? avviso, {String? conferma}) {
    if (!mounted) return;
    setState(() => _errore = avviso);
    if (conferma != null) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(conferma)));
    }
    _ricarica();
  }

  Future<void> _elimina(VoceBudget voce) async {
    final archivio = _archivio;
    final stato = StatoApp.leggi(context);
    final protetto = archivio.protetto(voce);
    // Di un budget protetto non si può sapere se è condiviso senza la
    // password: l'opzione si offre comunque.
    InfoSinc? info;
    if (!protetto && sincronizzazioneDisponibile) {
      try {
        info = await archivio.condivisione(voce);
      } catch (e) {
        // Un database rovinato si deve poter eliminare lo stesso.
        debugPrint('Condivisione di "${voce.nome}" non leggibile: $e');
      }
    }
    var altri = const <String>[];
    if (info != null && info.attiva) {
      altri = await archivio.altriSulCondiviso(
        voce,
        info.budgetId!,
        aperto: stato.budget,
        dbAperto: stato.db,
      );
    }
    if (!mounted) return;
    final offri =
        sincronizzazioneDisponibile &&
        altri.isEmpty &&
        (protetto || (info?.attiva ?? false));
    final anche = await _confermaEliminazione(
      voce,
      offriCondivisa: offri,
      protetto: protetto,
      altri: altri,
    );
    if (anche == null || !mounted) return;
    String? errore;
    try {
      if (anche) {
        Uint8List? chiave;
        if (protetto) {
          chiave = await chiediPasswordBudget(
            context,
            nome: voce.nome,
            sblocca: (password) => archivio.sblocca(voce, password),
          );
          if (chiave == null || !mounted) return;
          info = await archivio.condivisione(voce, chiave: chiave);
          if (!mounted) return;
        }
        if (!info!.attiva) {
          errore =
              '"${voce.nome}" non è condiviso: non ho eliminato nulla. Per '
              'toglierlo da questo dispositivo eliminalo senza la spunta.';
        } else {
          errore = await _eliminaCondiviso(voce, info);
        }
      }
      if (errore == null) await archivio.elimina(voce);
    } catch (e) {
      errore = 'Non riesco a eliminare "${voce.nome}": $e';
    }
    if (!mounted) return;
    setState(() => _errore = errore);
    await _ricarica();
  }

  /// Chiede conferma: `null` se si annulla, altrimenti vero se il budget va
  /// eliminato anche dalla cartella condivisa.
  Future<bool?> _confermaEliminazione(
    VoceBudget voce, {
    required bool offriCondivisa,
    required bool protetto,
    required List<String> altri,
  }) {
    var anche = false;
    return showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => AlertDialog(
          title: Text('Eliminare "${voce.nome}"?'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Conti, categorie, transazioni e importi assegnati di '
                    'questo budget vengono cancellati da questo dispositivo. '
                    'Non si può annullare.',
                  ),
                  if (altri.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'La sua cartella condivisa la usa anche '
                      '${altri.map((n) => '"$n"').join(', ')}: resta dov\'è.',
                    ),
                  ],
                  if (offriCondivisa) ...[
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: anche,
                      onChanged: (v) => aggiorna(() => anche = v ?? false),
                      title: const Text(
                        'Elimina anche dalla cartella condivisa',
                      ),
                      subtitle: Text(
                        'È irreversibile: i dati del budget vengono cancellati '
                        'dalla cartella e gli altri dispositivi perderanno il '
                        'budget condiviso (a loro resta solo la copia che hanno '
                        'già).'
                        '${protetto ? ' Il budget è protetto: serve la sua '
                                  'password.' : ''}',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Annulla'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB3261E),
              ),
              onPressed: () => Navigator.pop(c, anche),
              child: const Text('Elimina'),
            ),
          ],
        ),
      ),
    );
  }

  /// Cancella [voce] dalla cartella condivisa, con una finestra di attesa
  /// che non si chiude (intanto il budget non si deve aprire). Restituisce
  /// l'errore da mostrare, o `null` se è andata.
  Future<String?> _eliminaCondiviso(VoceBudget voce, InfoSinc info) async {
    final navigatore = Navigator.of(context, rootNavigator: true);
    final attesa = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(
                semanticsLabel: 'Eliminazione in corso',
              ),
              SizedBox(width: 20),
              Expanded(child: Text('Elimino dalla cartella condivisa…')),
            ],
          ),
        ),
      ),
    );
    unawaited(navigatore.push(attesa));
    try {
      await RegistroSinc.eliminaCondiviso(
        cartellaDa(info.cartella!, DropboxSalvato.richiedi),
        info.budgetId!,
      );
      return null;
    } catch (e) {
      return 'Non sono riuscito a eliminare "${voce.nome}" dalla cartella '
          'condivisa ($e). Il budget resta su questo dispositivo; nella '
          'cartella può essere stato cancellato solo in parte. Riprova quando '
          'la cartella è raggiungibile, oppure eliminalo senza la spunta.';
    } finally {
      if (attesa.isActive) navigatore.removeRoute(attesa);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final voci = _voci;
    final aperto = stato.budget?.id;
    return AlertDialog(
      title: Text(
        'I miei budget',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SizedBox(
        width: 420,
        child: voci == null
            ? const SizedBox(
                height: 80,
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Caricamento in corso',
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Ogni budget ha conti, categorie e transazioni suoi. '
                      'Restano tutti su questo dispositivo.',
                      style: stile(dimensione: 13, colore: Colori.testoTenue),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final v in voci)
                          _riga(
                            v,
                            aperto: v.id == aperto,
                            soloUno: voci.length == 1,
                          ),
                      ],
                    ),
                  ),
                  if (_errore != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _errore!,
                        style: stile(
                          dimensione: 13,
                          colore: const Color(0xFFB3261E),
                        ),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Chiudi'),
        ),
        if (sincronizzazioneDisponibile)
          OutlinedButton.icon(
            icon: const Icon(Icons.folder_shared_outlined, size: 18),
            onPressed: () => apriBudgetCondiviso(context),
            label: const Text('Apri un budget condiviso'),
          ),
        FilledButton.icon(
          icon: const Icon(Icons.add, size: 18),
          onPressed: () => creaNuovoBudget(context),
          label: const Text('Nuovo budget'),
        ),
      ],
    );
  }

  Widget _riga(VoceBudget v, {required bool aperto, required bool soloUno}) {
    final protetto = _archivio.protetto(v);
    return ListTile(
      leading: Icon(
        aperto
            ? Icons.check_circle
            : protetto
            ? Icons.lock_outline
            : Icons.account_balance_wallet_outlined,
        color: aperto ? Colori.accento : Colori.testoTenue,
      ),
      title: Text(v.nome, style: stile(peso: aperto ? 600 : 400)),
      subtitle: aperto || protetto
          ? Text(
              [
                if (aperto) 'Aperto ora',
                if (protetto) 'Protetto da password',
              ].join(' · '),
            )
          : null,
      onTap: aperto ? null : () => StatoApp.leggi(context).apriBudget(v),
      trailing: PopupMenuButton<_Azione>(
        tooltip: 'Altre azioni',
        onSelected: (azione) => switch (azione) {
          _Azione.rinomina => _rinomina(v),
          _Azione.proteggi => _proteggi(v),
          _Azione.cambiaPassword => _cambiaPassword(v),
          _Azione.togliPassword => _togliPassword(v),
          _Azione.nuovoAnno => mostraNuovoAnno(context),
          _Azione.copie => mostraCopieBudget(context),
          _Azione.backup => _ripristina(v),
          _Azione.elimina => _elimina(v),
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: _Azione.rinomina, child: Text('Rinomina')),
          // La password si mette, cambia e toglie sul budget aperto.
          if (!protetto)
            PopupMenuItem(
              value: _Azione.proteggi,
              enabled: aperto,
              child: Text(
                aperto
                    ? 'Proteggi con password'
                    : 'Proteggi con password (aprilo prima)',
              ),
            )
          else ...[
            PopupMenuItem(
              value: _Azione.cambiaPassword,
              enabled: aperto,
              child: Text(
                aperto
                    ? 'Cambia la password'
                    : 'Cambia la password (aprilo prima)',
              ),
            ),
            PopupMenuItem(
              value: _Azione.togliPassword,
              enabled: aperto,
              child: Text(
                aperto
                    ? 'Togli la password'
                    : 'Togli la password (aprilo prima)',
              ),
            ),
          ],
          PopupMenuItem(
            value: _Azione.nuovoAnno,
            enabled: aperto,
            child: Text(
              aperto
                  ? 'Nuovo anno da questo budget'
                  : 'Nuovo anno da questo budget (aprilo prima)',
            ),
          ),
          PopupMenuItem(
            value: _Azione.copie,
            enabled: aperto,
            child: Text(
              aperto
                  ? 'Copie del budget (salva o ripristina)'
                  : 'Copie del budget (aprilo prima)',
            ),
          ),
          const PopupMenuItem(
            value: _Azione.backup,
            child: Text('Apri un backup'),
          ),
          PopupMenuItem(
            value: _Azione.elimina,
            // Il budget aperto si elimina dopo averne aperto un altro.
            enabled: !aperto && !soloUno,
            child: Text(
              aperto && !soloUno ? 'Elimina (apri prima un altro)' : 'Elimina',
            ),
          ),
        ],
      ),
    );
  }
}

/// Nome del budget aperto in cima alla barra laterale; toccandolo si apre
/// "I miei budget". Non compare se l'app non gestisce più budget.
class BudgetApertoBarra extends StatelessWidget {
  const BudgetApertoBarra({super.key});

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final budget = stato.budget;
    if (!stato.budgetMultipli || budget == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Tooltip(
        message: 'I miei budget',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => mostraIMieiBudget(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    budget.nome,
                    overflow: TextOverflow.ellipsis,
                    style: stile(dimensione: 14, colore: Colori.barraTesto),
                  ),
                ),
                const LuceSincronizzazione(),
                const Icon(
                  Icons.unfold_more,
                  size: 18,
                  color: Colori.barraTestoTenue,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
