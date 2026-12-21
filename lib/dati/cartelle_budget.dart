// SPDX-License-Identifier: GPL-3.0-or-later
/// Nomi leggibili delle sottocartelle dei budget condivisi.
///
/// Nella cartella condivisa ogni budget ha una sottocartella. All'inizio si
/// chiamava solo con l'id (`1111aaaa-…`); ora può avere anche il nome del
/// budget (`1111aaaa-…_prova_generale`). L'id resta l'identificativo vero:
/// si riconosce dal prefisso, mai dal nome.
///
/// La cartella si rinomina solo quando tutti i dispositivi che scrivono in
/// quel budget sanno riconoscere i nomi nuovi (`"cartelle": 1` nel loro
/// `<dispositivo>.json`): una versione vecchia dell'app cercherebbe ancora
/// la cartella col solo id, la ricreerebbe e il budget si dividerebbe in due.
library;

import 'dart:convert';

import 'sincronizzazione.dart';

/// Versione del formato dei nomi delle cartelle che questo dispositivo
/// dichiara nel suo `<dispositivo>.json`.
const versioneCartelle = 1;

/// Lunghezza massima della parte col nome.
const lunghezzaNomeCartella = 40;

const _accenti = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', //
  'ñ': 'n', 'ç': 'c', 'ß': 'ss', 'æ': 'ae', 'œ': 'oe', 'ÿ': 'y', 'ý': 'y',
};

/// Il nome del budget come parte di un nome di cartella valido su Windows,
/// Linux, Android e Dropbox: minuscole, lettere accentate senza accento,
/// tutto il resto (spazi compresi) come `_`, senza `_` doppi o ai bordi,
/// al massimo [lunghezzaNomeCartella] caratteri. Può essere vuoto.
String nomeSicuro(String nome) {
  final b = StringBuffer();
  for (final c in nome.toLowerCase().split('')) {
    final s = _accenti[c] ?? c;
    b.write(RegExp(r'^[a-z0-9]+$').hasMatch(s) ? s : '_');
  }
  var r = b.toString().replaceAll(RegExp('_+'), '_');
  r = r.replaceAll(RegExp(r'^_|_$'), '');
  if (r.length > lunghezzaNomeCartella) {
    r = r.substring(0, lunghezzaNomeCartella).replaceAll(RegExp(r'_$'), '');
  }
  return r;
}

/// Nome della sottocartella del budget [id] chiamato [nome]: `id_nome`, o
/// solo l'id se il nome non ha caratteri utilizzabili.
String nomeCartellaBudget(String id, String nome) {
  final s = nomeSicuro(nome);
  return s.isEmpty ? id : '${id}_$s';
}

final _conNome = RegExp(
  r'^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})_.+$',
);

/// Id del budget della sottocartella [cartella]: il prefisso UUID se dopo
/// c'è `_nome`, altrimenti il nome intero (cartelle vecchie o di prova).
String idDaCartella(String cartella) =>
    _conNome.firstMatch(cartella.toLowerCase())?.group(1) ?? cartella;

/// Una [CartellaSinc] che sa anche rinominare una sottocartella. Lavora coi
/// nomi veri delle sottocartelle, non con gli id.
abstract interface class CartellaRinominabile implements CartellaSinc {
  /// Rinomina la sottocartella [da] in [a] in un colpo solo. Non sovrascrive
  /// nulla: se [a] esiste già, dà errore.
  Future<void> rinominaSottocartella(String da, String a);
}

/// Una [CartellaSinc] che lavora per id di budget: trova la sottocartella
/// dal prefisso, qualunque nome abbia dopo l'id.
class CartellaPerId implements CartellaSinc {
  CartellaPerId(this.interna);

  final CartellaRinominabile interna;

  /// Sottocartella di ogni id, dall'ultimo elenco.
  Map<String, String>? _sotto;

  @override
  String get descrizione => interna.descrizione;

  /// Rilegge le sottocartelle presenti. Se per lo stesso id ce ne sono più
  /// di una (un dispositivo ha scritto nella vecchia mentre un altro la
  /// rinominava), vince quella con `budget.json`, poi quella col nome.
  Future<Map<String, String>> _aggiorna() async {
    final perId = <String, List<String>>{};
    for (final c in await interna.budget()) {
      (perId[idDaCartella(c)] ??= []).add(c);
    }
    final r = <String, String>{};
    for (final MapEntry(key: id, value: cartelle) in perId.entries) {
      if (cartelle.length == 1) {
        r[id] = cartelle.single;
        continue;
      }
      final conBudget = [
        for (final c in cartelle)
          if (await interna.leggi(c, 'budget.json') != null) c,
      ];
      final scelte = (conBudget.isEmpty ? cartelle : conBudget)..sort();
      r[id] = scelte.lastWhere((c) => c != id, orElse: () => scelte.last);
    }
    return _sotto = r;
  }

  Future<String> _cartella(String id) async =>
      (_sotto ?? await _aggiorna())[id] ?? id;

  @override
  Future<String?> leggi(String budget, String nome) async =>
      interna.leggi(await _cartella(budget), nome);

  @override
  Future<void> scrivi(String budget, String nome, String contenuto) async =>
      interna.scrivi(await _cartella(budget), nome, contenuto);

  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) async =>
      interna.aggiungi(await _cartella(budget), nome, contenuto);

  @override
  Future<int?> dimensione(String budget, String nome) async =>
      interna.dimensione(await _cartella(budget), nome);

  @override
  Future<void> elimina(String budget, String nome) async =>
      interna.elimina(await _cartella(budget), nome);

  /// L'elenco dei file si chiede a ogni giro della sincronizzazione: è il
  /// momento di accorgersi di una cartella rinominata da un altro
  /// dispositivo.
  @override
  Future<List<String>> elenca(String budget) async {
    await _aggiorna();
    return interna.elenca(await _cartella(budget));
  }

  @override
  Future<List<String>> budget() async => (await _aggiorna()).keys.toList();

  /// Dà alla sottocartella del budget [id] il nome [nome], se serve e se
  /// tutti i dispositivi del budget riconoscono i nomi nuovi. Restituisce
  /// `true` se l'ha rinominata. Un errore (file in uso su Windows, rete) non
  /// ferma nulla: si riprova al giro dopo. La rinomina è un'unica
  /// operazione, quindi un'app chiusa a metà non lascia mezze cartelle.
  Future<bool> allineaNome(String id, String nome) async {
    // Solo gli id UUID: per gli altri il prefisso non si riconoscerebbe.
    if (idDaCartella('${id}_x') != id) return false;
    final mappa = await _aggiorna();
    final attuale = mappa[id];
    if (attuale == null) return false;
    final voluta = nomeCartellaBudget(id, nome);
    if (attuale == voluta) return false;
    // Nessuna collisione: un'altra cartella con quel nome non si tocca.
    if ((await interna.budget()).contains(voluta)) return false;
    if (!await _tuttiAggiornati(attuale)) return false;
    try {
      await interna.rinominaSottocartella(attuale, voluta);
    } catch (_) {
      return false;
    }
    _sotto = {...mappa, id: voluta};
    return true;
  }

  /// Vero se ogni dispositivo che ha scritto nella sottocartella dichiara
  /// di riconoscere i nomi nuovi.
  Future<bool> _tuttiAggiornati(String cartella) async {
    var dispositivi = 0;
    for (final f in await interna.elenca(cartella)) {
      if (!f.endsWith('.json') || f == 'budget.json') continue;
      dispositivi++;
      final testo = await interna.leggi(cartella, f);
      if (testo == null) return false;
      try {
        if (jsonDecode(testo) case {'cartelle': final int v}
            when v >= versioneCartelle) {
          continue;
        }
      } on FormatException {
        // File illeggibile o cifrato: per prudenza non si rinomina.
      }
      return false;
    }
    return dispositivi > 0;
  }
}
