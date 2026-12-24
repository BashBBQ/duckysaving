// SPDX-License-Identifier: GPL-3.0-or-later
/// "I miei budget": elenco dei budget del dispositivo, per aprirne un altro,
/// crearne uno nuovo, rinominarli ed eliminarli.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget.dart';
import '../dati/dropbox.dart';
import '../dati/sincronizzazione.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'sincronizzazione/schermata_sincronizzazione.dart';
import 'copie_budget.dart';
import 'formati.dart';
import 'impronta.dart';
import 'notifiche.dart';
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
                labelText: contesto.l.nomeDelBudget,
                errorText: errore,
              ),
              onSubmitted: (_) => conferma(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contesto).pop(),
              child: Text(contesto.l.annulla),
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
    titolo: context.l.nuovoBudget,
    azione: context.l.creaEApri,
    salva: archivio.crea,
  );
  if (voce != null) await stato.apriBudget(voce);
}

enum _Azione {
  rinomina,
  proteggi,
  cambiaPassword,
  togliPassword,
  impronta,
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
  AppLocalizations l,
  StatoApp stato,
  Future<void> Function() cambia,
) async {
  final db = stato.db;
  final info = await RegistroSinc(db).info();
  if (info.attiva) await stato.sincronizza();
  await stato.fermaSinc();
  String? avviso;
  try {
    await cambia();
    if (info.attiva) {
      final vecchioId = await RegistroSinc(db).ricomincia();
      try {
        await RegistroSinc.ritira(
          cartellaDa(info.cartella!, DropboxSalvato.richiedi),
          vecchioId!,
        );
      } catch (e) {
        avviso = l.nonRiuscitoTogliereFile('$e', '$vecchioId');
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
  } finally {
    // Anche se [cambia] fallisce la sincronizzazione deve ripartire.
    await stato.avviaSinc();
  }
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

  /// Vero se il telefono ha un'impronta da usare, e i budget (per id) che si
  /// aprono già così.
  bool _improntaDisponibile = false;
  Set<String> _conImpronta = const {};

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  ArchivioBudget get _archivio => StatoApp.leggi(context).archivio!;

  Future<void> _ricarica() async {
    final voci = await _archivio.elenco();
    if (!mounted) return;
    setState(() => _voci = voci);
    final disponibile = await sbloccoImpronta.disponibile();
    final conImpronta = {
      if (disponibile)
        for (final v in voci)
          if (await sbloccoImpronta.attiva(v.id)) v.id,
    };
    if (!mounted) return;
    setState(() {
      _improntaDisponibile = disponibile;
      _conImpronta = conImpronta;
    });
  }

  /// Passa al budget [voce]. Se non si può aprire (per esempio perché è di
  /// una versione più recente dell'app) resta aperto quello di prima e
  /// l'errore compare in fondo all'elenco, senza toccare gli altri budget.
  Future<void> _apri(VoceBudget voce) async {
    final l = context.l;
    final stato = StatoApp.leggi(context);
    setState(() => _errore = null);
    try {
      await stato.apriBudget(voce);
    } catch (e) {
      if (mounted) {
        setState(
          () => _errore = testoErroreApertura(l, e, l.nonRiescoAprireBudget),
        );
      }
    }
  }

  Future<void> _rinomina(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final nuova = await chiediNomeBudget<VoceBudget>(
      context,
      titolo: context.l.rinominaBudget,
      azione: context.l.salva,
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
    final l = context.l;
    final giorni = await _archivio.backupDisponibili(voce);
    if (!mounted) return;
    final giorno = await showDialog<DateTime>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          l.backupDiNome(voce.nome),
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
                      ? l.backupNessuno
                      : l.backupSpiega(ArchivioBudget.backupDaTenere),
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
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.annulla)),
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
              impronta: (_archivio, voce),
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
        setState(
          () => _errore = testoErroreApertura(l, e, l.nonRiescoAprireBackup),
        );
      }
    }
    if (mounted) await _ricarica();
  }

  Future<void> _proteggi(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final l = context.l;
    final condiviso = (await RegistroSinc(stato.db).info()).attiva;
    if (!mounted) return;
    final avviso = await chiediPasswordNuova<String?>(
      context,
      titolo: l.proteggiNome(voce.nome),
      azione: l.proteggi,
      conVecchia: false,
      spiegazione: l.proteggiSpiega(condiviso ? l.proteggiExtraCondiviso : ''),
      esegui: (_, nuova) => _cambiaCifratura(l, stato, () async {
        final chiave = await _archivio.proteggi(voce, stato.db, nuova!);
        stato.protezioneCambiata(chiave);
      }),
    );
    _dopo(avviso);
  }

  Future<void> _cambiaPassword(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final l = context.l;
    final fatto = await chiediPasswordNuova<bool>(
      context,
      titolo: l.cambiaPasswordTitolo,
      azione: l.cambia,
      conVecchia: true,
      spiegazione: l.cambiaPasswordSpiega,
      esegui: (vecchia, nuova) async {
        await _archivio.cambiaPassword(voce, vecchia!, nuova!);
        stato.protezioneCambiata(stato.chiave);
        await stato.avviaSinc();
        return true;
      },
    );
    if (fatto == true) _dopo(null, conferma: l.passwordCambiata);
  }

  Future<void> _togliPassword(VoceBudget voce) async {
    final stato = StatoApp.leggi(context);
    final l = context.l;
    final condiviso = (await RegistroSinc(stato.db).info()).attiva;
    if (!mounted) return;
    final avviso = await chiediPasswordNuova<String?>(
      context,
      titolo: l.togliPassword,
      azione: l.togliPassword,
      conVecchia: true,
      conNuova: false,
      spiegazione: l.togliPasswordSpiega(
        condiviso ? l.togliPasswordExtraCondiviso : '',
      ),
      esegui: (vecchia, _) => _cambiaCifratura(l, stato, () async {
        await _archivio.togliPassword(voce, stato.db, vecchia!);
        await sbloccoImpronta.togli(voce.id);
        stato.protezioneCambiata(null);
      }),
    );
    _dopo(avviso);
  }

  /// Attiva lo sblocco con l'impronta per [voce], o lo toglie. Per attivarlo
  /// serve la password, anche a budget aperto: chi ha in mano il telefono
  /// sbloccato non deve poter aggiungere la propria impronta.
  Future<void> _cambiaImpronta(VoceBudget voce) async {
    final l = context.l;
    if (_conImpronta.contains(voce.id)) {
      await sbloccoImpronta.togli(voce.id);
      _dopo(null, conferma: l.improntaDisattivata(voce.nome));
      return;
    }
    final chiave = await chiediPasswordBudget(
      context,
      nome: voce.nome,
      sblocca: (password) => _archivio.sblocca(voce, password),
    );
    if (chiave == null || !mounted) return;
    try {
      final salvata = await sbloccoImpronta.salva(voce.id, chiave, (
        titolo: l.improntaAttivaTitolo,
        budget: voce.nome,
        annulla: l.annulla,
      ));
      if (salvata) _dopo(null, conferma: l.improntaAttivata(voce.nome));
    } catch (e) {
      _dopo(l.improntaErrore('$e'));
    }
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
    final l = context.l;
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
          errore = l.nonCondivisoNienteEliminato(voce.nome);
        } else {
          errore = await _eliminaCondiviso(l, voce, info);
        }
      }
      if (errore == null) {
        await archivio.elimina(voce);
        await sbloccoImpronta.togli(voce.id);
        await notifiche.togli(voce.id);
      }
    } catch (e) {
      errore = l.nonRiescoEliminare(voce.nome, '$e');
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
    final l = context.l;
    return showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => AlertDialog(
          title: Text(l.eliminareNome(voce.nome)),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.eliminareBudgetSpiega),
                  if (altri.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      l.cartellaUsataAnche(altri.map((n) => '"$n"').join(', ')),
                    ),
                  ],
                  if (offriCondivisa) ...[
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: anche,
                      onChanged: (v) => aggiorna(() => anche = v ?? false),
                      title: Text(l.eliminaAncheCondivisa),
                      subtitle: Text(
                        l.eliminaAncheCondivisaSub(
                          protetto ? l.eliminaAncheCondivisaProtetto : '',
                        ),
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
              child: Text(l.annulla),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colori.errore),
              onPressed: () => Navigator.pop(c, anche),
              child: Text(l.elimina),
            ),
          ],
        ),
      ),
    );
  }

  /// Cancella [voce] dalla cartella condivisa, con una finestra di attesa
  /// che non si chiude (intanto il budget non si deve aprire). Restituisce
  /// l'errore da mostrare, o `null` se è andata.
  Future<String?> _eliminaCondiviso(
    AppLocalizations l,
    VoceBudget voce,
    InfoSinc info,
  ) async {
    final navigatore = Navigator.of(context, rootNavigator: true);
    final attesa = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(semanticsLabel: l.eliminazioneInCorso),
              const SizedBox(width: 20),
              Expanded(child: Text(l.eliminoDallaCartella)),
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
      return l.nonRiuscitoEliminareCondivisa(voce.nome, '$e');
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
        context.l.iMieiBudget,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SizedBox(
        width: 420,
        child: voci == null
            ? SizedBox(
                height: 80,
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: context.l.caricamentoInCorso,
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
                      context.l.iMieiBudgetSpiega,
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
                        style: stile(dimensione: 13, colore: Colori.errore),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l.chiudi),
        ),
        if (sincronizzazioneDisponibile)
          OutlinedButton.icon(
            icon: const Icon(Icons.folder_shared_outlined, size: 18),
            onPressed: () => apriBudgetCondiviso(context),
            label: Text(context.l.apriBudgetCondiviso),
          ),
        FilledButton.icon(
          icon: const Icon(Icons.add, size: 18),
          onPressed: () => creaNuovoBudget(context),
          label: Text(context.l.nuovoBudget),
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
                if (aperto) context.l.apertoOra,
                if (protetto) context.l.protettoDaPassword,
              ].join(' · '),
            )
          : null,
      onTap: aperto ? null : () => _apri(v),
      trailing: PopupMenuButton<_Azione>(
        tooltip: context.l.altreAzioni,
        onSelected: (azione) => switch (azione) {
          _Azione.rinomina => _rinomina(v),
          _Azione.proteggi => _proteggi(v),
          _Azione.cambiaPassword => _cambiaPassword(v),
          _Azione.togliPassword => _togliPassword(v),
          _Azione.impronta => _cambiaImpronta(v),
          _Azione.nuovoAnno => mostraNuovoAnno(context),
          _Azione.copie => mostraCopieBudget(context),
          _Azione.backup => _ripristina(v),
          _Azione.elimina => _elimina(v),
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: _Azione.rinomina,
            child: Text(context.l.rinomina),
          ),
          // La password si mette, cambia e toglie sul budget aperto.
          if (!protetto)
            PopupMenuItem(
              value: _Azione.proteggi,
              enabled: aperto,
              child: Text(
                aperto
                    ? context.l.proteggiConPassword
                    : context.l.proteggiConPasswordApriPrima,
              ),
            )
          else ...[
            PopupMenuItem(
              value: _Azione.cambiaPassword,
              enabled: aperto,
              child: Text(
                aperto
                    ? context.l.cambiaPasswordTitolo
                    : context.l.cambiaPasswordApriPrima,
              ),
            ),
            PopupMenuItem(
              value: _Azione.togliPassword,
              enabled: aperto,
              child: Text(
                aperto
                    ? context.l.togliPassword
                    : context.l.togliPasswordApriPrima,
              ),
            ),
            if (_improntaDisponibile)
              CheckedPopupMenuItem(
                value: _Azione.impronta,
                checked: _conImpronta.contains(v.id),
                child: Text(context.l.improntaSblocca),
              ),
          ],
          PopupMenuItem(
            value: _Azione.nuovoAnno,
            enabled: aperto,
            child: Text(
              aperto ? context.l.nuovoAnnoTitolo : context.l.nuovoAnnoApriPrima,
            ),
          ),
          PopupMenuItem(
            value: _Azione.copie,
            enabled: aperto,
            child: Text(
              aperto
                  ? context.l.copieSalvaRipristina
                  : context.l.copieApriPrima,
            ),
          ),
          PopupMenuItem(
            value: _Azione.backup,
            child: Text(context.l.apriUnBackup),
          ),
          PopupMenuItem(
            value: _Azione.elimina,
            // Il budget aperto si elimina dopo averne aperto un altro.
            enabled: !aperto && !soloUno,
            child: Text(
              aperto && !soloUno
                  ? context.l.eliminaApriPrimaAltro
                  : context.l.elimina,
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
        message: context.l.iMieiBudget,
        child: InkWell(
          borderRadius: BorderRadius.circular(Colori.raggio),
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
                Icon(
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
