// SPDX-License-Identifier: GPL-3.0-or-later
/// Collegamento diretto a Dropbox, per Android (DECISIONI.md, voce 3).
///
/// Su Android il client di Dropbox non sincronizza cartelle normali, quindi
/// l'app parla con le API di Dropbox. L'accesso usa OAuth2 con PKCE: nessuna
/// password nell'app e nessun segreto nel repository. La chiave dell'app
/// (pubblica) la crea il proprietario sul sito di Dropbox e la scrive nell'app.
/// Il permesso è "tutto Dropbox", non "cartella dell'app": solo così il
/// telefono legge la stessa cartella `Dropbox/DuckySaving` dei computer.
///
/// Il formato dei file è identico a quello della cartella locale
/// ([CartellaLocale]): `<cartella>/<id budget>/<dispositivo>.jsonl` ecc.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, listEquals, visibleForTesting;
import 'package:path_provider/path_provider.dart';

import '../banche/portachiavi.dart';
import '../l10n/contesto.dart';
import 'cartelle_budget.dart';
import 'sincronizzazione.dart';

/// Chiave (pubblica) dell'app Dropbox di DuckySaving, già inserita nella
/// schermata Sincronizzazione. Non è un segreto: con PKCE non serve la chiave
/// segreta. Si può sostituire dalla schermata con quella di un'altra app.
const chiaveAppPredefinita = '4p2i2xt0ldqjney';

/// Prefisso che, nelle impostazioni del budget, distingue una cartella di
/// Dropbox (`dropbox:/DuckySaving`) da un percorso del disco.
const prefissoDropbox = 'dropbox:';

/// Cartella di sincronizzazione per il valore salvato nel budget: un
/// percorso del disco oppure `dropbox:/Nome`. [connessione] dà l'accesso a
/// Dropbox quando serve.
CartellaSinc cartellaDa(
  String valore,
  Future<ConnessioneDropbox> Function() connessione,
) {
  if (valore.startsWith(prefissoDropbox)) {
    return CartellaPerId(
      CartellaDropbox(connessione, valore.substring(prefissoDropbox.length)),
    );
  }
  return CartellaPerId(CartellaLocale(valore));
}

/// Percorso Dropbox di una cartella scritta dall'utente: sempre con la barra
/// iniziale e senza quella finale. Vuoto se non c'è un nome.
String percorsoDropbox(String scritto) {
  final parti = scritto
      .replaceAll('\\', '/')
      .split('/')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty);
  return parti.isEmpty ? '' : '/${parti.join('/')}';
}

/// Errore di Dropbox o della rete, con un testo da mostrare.
class ErroreDropbox implements Exception {
  ErroreDropbox(this.messaggio);

  final String messaggio;

  @override
  String toString() => messaggio;
}

/// Risposta HTTP minima, per poter provare tutto senza rete.
class RispostaHttp {
  const RispostaHttp(this.stato, this.corpo, [this.intestazioni = const {}]);

  final int stato;
  final List<int> corpo;

  /// Nomi in minuscolo.
  final Map<String, String> intestazioni;

  String get testo => utf8.decode(corpo, allowMalformed: true);
}

/// Invia una richiesta HTTP.
typedef InviaHttp = Future<RispostaHttp> Function(
  String metodo,
  Uri url,
  Map<String, String> intestazioni,
  List<int> corpo,
);

/// Invio vero, con `dart:io`.
Future<RispostaHttp> inviaHttpReale(
  String metodo,
  Uri url,
  Map<String, String> intestazioni,
  List<int> corpo, {
  Duration attesa = const Duration(minutes: 2),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final richiesta = await client.openUrl(metodo, url);
    intestazioni.forEach(richiesta.headers.set);
    richiesta.contentLength = corpo.length;
    richiesta.add(corpo);
    final risposta = await richiesta.close().timeout(attesa);
    // Il limite vale anche per il corpo: tra un pezzo e il successivo.
    final byte = await risposta
        .timeout(attesa)
        .fold<List<int>>(<int>[], (a, b) => a..addAll(b));
    final testata = <String, String>{};
    risposta.headers.forEach(
      (nome, valori) => testata[nome] = valori.join(','),
    );
    return RispostaHttp(risposta.statusCode, byte, testata);
  } on SocketException {
    throw ErroreDropbox(lCorrente.errDbxNonRaggiungibile);
  } on TimeoutException {
    throw ErroreDropbox(lCorrente.errDbxNonRisponde);
  } on HttpException {
    throw ErroreDropbox(lCorrente.errDbxInterrotta);
  } on HandshakeException {
    throw ErroreDropbox(lCorrente.errDbxNonSicura);
  } finally {
    client.close(force: true);
  }
}

/// Chiave dell'app e token di accesso di questo telefono. Si salva in un file
/// della cartella privata dell'app, fuori dai budget: non finisce nei backup
/// dei budget né nella sincronizzazione.
class ConnessioneDropbox {
  ConnessioneDropbox({
    required this.chiaveApp,
    required this.tokenRinnovo,
    InviaHttp? invia,
    DateTime Function()? adesso,
  }) : _invia = invia ?? inviaHttpReale,
       _adesso = adesso ?? DateTime.now;

  final String chiaveApp;
  final String tokenRinnovo;
  final InviaHttp _invia;
  final DateTime Function() _adesso;

  String? _accesso;
  DateTime? _scadenza;

  static final _api = Uri.parse('https://api.dropboxapi.com');
  static final _contenuto = Uri.parse('https://content.dropboxapi.com');

  /// Token di accesso valido, rinnovato quando serve.
  Future<String> _token({bool rinnova = false}) async {
    final ancora = _scadenza;
    if (!rinnova &&
        _accesso != null &&
        ancora != null &&
        _adesso().isBefore(ancora)) {
      return _accesso!;
    }
    final r = await _invia(
      'POST',
      Uri.parse('https://api.dropboxapi.com/oauth2/token'),
      {'content-type': 'application/x-www-form-urlencoded'},
      utf8.encode(
        Uri(
          queryParameters: {
            'grant_type': 'refresh_token',
            'refresh_token': tokenRinnovo,
            'client_id': chiaveApp,
          },
        ).query,
      ),
    );
    if (r.stato == 400 || r.stato == 401) {
      throw ErroreDropbox(lCorrente.errDbxAccessoNonValido);
    }
    final j = _json(r);
    final token = j['access_token'];
    if (token is! String) {
      throw ErroreDropbox(lCorrente.errDbxRispostaNonValida);
    }
    _accesso = token;
    final secondi = (j['expires_in'] as int?) ?? 14400;
    // Un minuto di margine.
    _scadenza = _adesso().add(Duration(seconds: max(secondi - 60, 30)));
    return token;
  }

  static Map<String, Object?> _json(RispostaHttp r) {
    try {
      final j = jsonDecode(r.testo);
      if (j is Map<String, Object?>) return j;
    } catch (e) {
      debugPrint('Dropbox: risposta non in JSON (${r.stato}): $e');
    }
    throw ErroreDropbox(lCorrente.errDbxRispostaNonValidaStato(r.stato));
  }

  /// Argomenti in un'intestazione HTTP: Dropbox vuole JSON in ASCII.
  static String _ascii(Object? argomenti) {
    final s = StringBuffer();
    for (final c in jsonEncode(argomenti).runes) {
      if (c < 0x7f && c >= 0x20) {
        s.writeCharCode(c);
      } else if (c <= 0xffff) {
        s.write('\\u${c.toRadixString(16).padLeft(4, '0')}');
      } else {
        final v = c - 0x10000;
        s.write(
          '\\u${(0xd800 + (v >> 10)).toRadixString(16)}'
          '\\u${(0xdc00 + (v & 0x3ff)).toRadixString(16)}',
        );
      }
    }
    return s.toString();
  }

  Future<RispostaHttp> _chiama(
    Uri base,
    String percorso, {
    Object? argomenti,
    List<int>? contenuto,
    bool argomentiInTesta = false,
    Map<String, String> testata = const {},
  }) async {
    var rinnova = false;
    for (var tentativo = 0; ; tentativo++) {
      final r = await _invia(
        'POST',
        base.replace(path: percorso),
        {
          ...testata,
          'authorization': 'Bearer ${await _token(rinnova: rinnova)}',
          if (argomentiInTesta) ...{
            'dropbox-api-arg': _ascii(argomenti),
            'content-type': 'application/octet-stream',
          } else
            'content-type': 'application/json',
        },
        argomentiInTesta
            ? (contenuto ?? const [])
            : utf8.encode(jsonEncode(argomenti)),
      );
      if (r.stato == 401 && tentativo == 0) {
        // Solo un 401 dice che il token non vale più.
        rinnova = true;
        continue;
      }
      rinnova = false;
      if (r.stato == 429 && tentativo < 4) {
        final attesa = int.tryParse(r.intestazioni['retry-after'] ?? '') ?? 2;
        await Future<void>.delayed(Duration(seconds: min(attesa, 30)));
        continue;
      }
      if (r.stato >= 500 && tentativo < 2) {
        await Future<void>.delayed(const Duration(seconds: 2));
        continue;
      }
      return r;
    }
  }

  static bool _nonTrovato(RispostaHttp r) =>
      r.stato == 409 && r.testo.contains('not_found');

  static ErroreDropbox _errore(RispostaHttp r) {
    if (r.stato == 401) {
      return ErroreDropbox(lCorrente.errDbxAccessoNonValido);
    }
    if (r.testo.contains('insufficient_space')) {
      return ErroreDropbox(lCorrente.errDbxSpazio);
    }
    if (r.testo.contains('missing_scope')) {
      return ErroreDropbox(lCorrente.errDbxPermessi);
    }
    return ErroreDropbox(lCorrente.errDbxErroreStato(r.stato));
  }

  /// Metadati di un file: `rev` e `size`; `null` se non c'è.
  Future<Map<String, Object?>?> metadati(String percorso) async {
    final r = await _chiama(
      _api,
      '/2/files/get_metadata',
      argomenti: {'path': percorso},
    );
    if (_nonTrovato(r)) return null;
    if (r.stato != 200) throw _errore(r);
    return _json(r);
  }

  /// Elimina un file; non fa niente se non c'è.
  Future<void> eliminaFile(String percorso) async {
    final r = await _chiama(
      _api,
      '/2/files/delete_v2',
      argomenti: {'path': percorso},
    );
    if (_nonTrovato(r)) return;
    if (r.stato != 200) throw _errore(r);
  }

  /// Sposta (rinomina) [da] in [a], senza sovrascrivere nulla.
  Future<void> sposta(String da, String a) async {
    final r = await _chiama(
      _api,
      '/2/files/move_v2',
      argomenti: {'from_path': da, 'to_path': a, 'autorename': false},
    );
    if (r.stato != 200) throw _errore(r);
  }

  /// Voci di una cartella (file e sottocartelle); lista vuota se non c'è.
  Future<List<Map<String, Object?>>> elenca(String percorso) async {
    var r = await _chiama(
      _api,
      '/2/files/list_folder',
      argomenti: {'path': percorso, 'limit': 2000},
    );
    final voci = <Map<String, Object?>>[];
    while (true) {
      if (_nonTrovato(r)) return [];
      if (r.stato != 200) throw _errore(r);
      final j = _json(r);
      voci.addAll([
        for (final e in (j['entries'] as List?) ?? [])
          e as Map<String, Object?>,
      ]);
      if (j['has_more'] != true) return voci;
      r = await _chiama(
        _api,
        '/2/files/list_folder/continue',
        argomenti: {'cursor': j['cursor']},
      );
    }
  }

  /// Contenuto di un file, con la sua revisione; `null` se non c'è.
  Future<({String testo, String? rev})?> scarica(String percorso) async {
    final r = await _chiama(
      _contenuto,
      '/2/files/download',
      argomenti: {'path': percorso},
      argomentiInTesta: true,
    );
    if (_nonTrovato(r)) return null;
    if (r.stato != 200) throw _errore(r);
    return (testo: r.testo, rev: _revScaricata(r, percorso));
  }

  /// Come [scarica], ma se il file è [noto] con altre righe in coda scarica
  /// solo quelle. Riparte un po' prima della fine di [noto]: se quei byte non
  /// coincidono, o Dropbox non accetta `Range`, vale il file intero.
  Future<({String testo, String? rev})?> scaricaCoda(
    String percorso,
    String noto,
  ) async {
    final byte = utf8.encode(noto);
    final inizio = max(byte.length - _sovrapposti, 0);
    final r = await _chiama(
      _contenuto,
      '/2/files/download',
      argomenti: {'path': percorso},
      argomentiInTesta: true,
      // Compresso, un pezzo di file non si potrebbe confrontare.
      testata: {'range': 'bytes=$inizio-', 'accept-encoding': 'identity'},
    );
    if (r.stato == 200) {
      return (testo: r.testo, rev: _revScaricata(r, percorso));
    }
    final coda = byte.length - inizio;
    if (r.stato == 206 &&
        (r.intestazioni['content-range'] ?? '').startsWith('bytes $inizio-') &&
        r.corpo.length >= coda &&
        listEquals(r.corpo.sublist(0, coda), byte.sublist(inizio))) {
      final nuovi = utf8.decode(r.corpo.sublist(coda), allowMalformed: true);
      return (testo: '$noto$nuovi', rev: _revScaricata(r, percorso));
    }
    return scarica(percorso);
  }

  /// Byte già noti riscaricati da [scaricaCoda] per il confronto.
  static const _sovrapposti = 1024;

  static String? _revScaricata(RispostaHttp r, String percorso) {
    try {
      final j = jsonDecode(r.intestazioni['dropbox-api-result'] ?? '');
      if (j is Map<String, Object?>) return j['rev'] as String?;
    } catch (e) {
      debugPrint('Dropbox: revisione di $percorso non leggibile: $e');
    }
    return null;
  }

  /// Scrive (sostituendolo) un file; restituisce la nuova revisione.
  Future<String?> carica(String percorso, String contenuto) async {
    final r = await _chiama(
      _contenuto,
      '/2/files/upload',
      argomenti: {
        'path': percorso,
        'mode': 'overwrite',
        'autorename': false,
        'mute': true,
      },
      contenuto: utf8.encode(contenuto),
      argomentiInTesta: true,
    );
    if (r.stato != 200) throw _errore(r);
    return _json(r)['rev'] as String?;
  }

  // -------------------------------------------------------------------
  // Autorizzazione (OAuth2 con PKCE, senza indirizzo di ritorno: Dropbox
  // mostra un codice da incollare nell'app)

  /// Verifica casuale e sua impronta, per l'autorizzazione.
  static ({String verifica, String impronta}) nuovaVerifica([Random? caso]) {
    final r = caso ?? Random.secure();
    final verifica = base64Url
        .encode([for (var i = 0; i < 48; i++) r.nextInt(256)])
        .replaceAll('=', '');
    return (verifica: verifica, impronta: _impronta(verifica));
  }

  static String _impronta(String verifica) => base64Url
      .encode(sha256.convert(ascii.encode(verifica)).bytes)
      .replaceAll('=', '');

  /// Indirizzo da aprire nel browser per dare il permesso a DuckySaving.
  static Uri indirizzoAutorizzazione(String chiaveApp, String impronta) =>
      Uri.https('www.dropbox.com', '/oauth2/authorize', {
        'client_id': chiaveApp,
        'response_type': 'code',
        'code_challenge': impronta,
        'code_challenge_method': 'S256',
        'token_access_type': 'offline',
      });

  /// Scambia il codice mostrato da Dropbox con un token di rinnovo.
  static Future<ConnessioneDropbox> collega({
    required String chiaveApp,
    required String codice,
    required String verifica,
    InviaHttp? invia,
  }) async {
    final i = invia ?? inviaHttpReale;
    final r = await i(
      'POST',
      Uri.parse('https://api.dropboxapi.com/oauth2/token'),
      {'content-type': 'application/x-www-form-urlencoded'},
      utf8.encode(
        Uri(
          queryParameters: {
            'code': codice.trim(),
            'grant_type': 'authorization_code',
            'code_verifier': verifica,
            'client_id': chiaveApp,
          },
        ).query,
      ),
    );
    if (r.stato != 200) {
      throw ErroreDropbox(lCorrente.errDbxCodiceNonAccettato);
    }
    final token = _json(r)['refresh_token'];
    if (token is! String) {
      throw ErroreDropbox(lCorrente.errDbxNoRefresh);
    }
    return ConnessioneDropbox(
      chiaveApp: chiaveApp,
      tokenRinnovo: token,
      invia: invia,
    );
  }

  // -------------------------------------------------------------------
  // Salvataggio sul telefono

  static Future<ConnessioneDropbox?> daFile(
    File file, {
    InviaHttp? invia,
  }) async {
    try {
      if (!await file.exists()) return null;
      return _daTesto(await file.readAsString(), invia);
    } catch (e) {
      debugPrint('Dropbox: connessione salvata non leggibile: $e');
    }
    return null;
  }

  static ConnessioneDropbox? _daTesto(String testo, InviaHttp? invia) {
    try {
      final j = jsonDecode(testo);
      if (j case {'chiave': final String c, 'rinnovo': final String t}) {
        return ConnessioneDropbox(chiaveApp: c, tokenRinnovo: t, invia: invia);
      }
    } on FormatException catch (e) {
      // Senza il testo dell'errore, che conterrebbe il token.
      debugPrint('Dropbox: connessione salvata non leggibile: ${e.message}');
    }
    return null;
  }

  String get _comeJson =>
      jsonEncode({'chiave': chiaveApp, 'rinnovo': tokenRinnovo});

  Future<void> salva(File file) => _scriviRiservato(file, _comeJson);

  static Future<void> dimentica(File file) async {
    if (await file.exists()) await file.delete();
  }
}

/// Scrive un file che solo l'utente può leggere (permessi 600). Su Windows
/// vale la protezione della cartella dell'utente.
Future<void> _scriviRiservato(File file, String contenuto) async {
  await file.parent.create(recursive: true);
  if (!Platform.isWindows) {
    // I permessi si stringono prima di scrivere il segreto.
    await file.writeAsString('', mode: FileMode.append);
    try {
      final r = await Process.run('chmod', ['600', file.path]);
      if (r.exitCode != 0) debugPrint('Dropbox: chmod fallito: ${r.stderr}');
    } on ProcessException catch (e) {
      debugPrint('Dropbox: chmod non disponibile: $e');
    }
  }
  await file.writeAsString(contenuto, flush: true);
}

/// Dove si tiene il collegamento a Dropbox: nel portachiavi di sistema o,
/// se non è disponibile, in [file] con permessi 600. Il file, quando c'è,
/// vale più del portachiavi: è un salvataggio di prima (da spostare) o
/// fatto mentre il portachiavi non rispondeva.
class ArchivioDropbox {
  ArchivioDropbox(this.portachiavi, this.file, {this.invia});

  final Portachiavi portachiavi;
  final File file;
  final InviaHttp? invia;

  static const chiave = 'dropbox.connessione';

  /// Contenuto del file dopo uno scollegamento che il portachiavi non ha
  /// potuto registrare: il token rimasto lì non va più usato.
  static const _scollegato = '{"scollegato":true}';

  /// Il collegamento salvato. [certo] è falso se il portachiavi non ha
  /// risposto: conviene richiederlo più tardi.
  Future<({ConnessioneDropbox? connessione, bool certo})> leggi() async {
    if (await file.exists()) {
      if (await _eScollegato()) {
        if (await _elimina()) await ConnessioneDropbox.dimentica(file);
        return (connessione: null, certo: true);
      }
      final dalFile = await ConnessioneDropbox.daFile(file, invia: invia);
      if (dalFile != null) {
        // Il file si cancella solo dopo aver riletto il valore.
        if (await _nelPortachiavi(dalFile._comeJson)) {
          await ConnessioneDropbox.dimentica(file);
        } else {
          await _scriviRiservato(file, dalFile._comeJson);
        }
        return (connessione: dalFile, certo: true);
      }
    }
    try {
      final testo = await portachiavi.leggi(chiave);
      return (
        connessione: testo == null
            ? null
            : ConnessioneDropbox._daTesto(testo, invia),
        certo: true,
      );
    } catch (e) {
      debugPrint('Dropbox: portachiavi non disponibile: $e');
      return (connessione: null, certo: false);
    }
  }

  Future<void> salva(ConnessioneDropbox c) async {
    if (await _nelPortachiavi(c._comeJson)) {
      await ConnessioneDropbox.dimentica(file);
    } else {
      await c.salva(file);
    }
  }

  Future<void> dimentica() async {
    if (await _elimina()) {
      await ConnessioneDropbox.dimentica(file);
    } else {
      await _scriviRiservato(file, _scollegato);
    }
  }

  Future<bool> _eScollegato() async {
    try {
      return await file.readAsString() == _scollegato;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _nelPortachiavi(String valore) async {
    try {
      await portachiavi.scrivi(chiave, valore);
      return await portachiavi.leggi(chiave) == valore;
    } catch (e) {
      debugPrint('Dropbox: portachiavi non disponibile: $e');
      return false;
    }
  }

  Future<bool> _elimina() async {
    try {
      await portachiavi.elimina(chiave);
      return true;
    } catch (e) {
      debugPrint('Dropbox: portachiavi non disponibile: $e');
      return false;
    }
  }
}

/// Una cartella di Dropbox usata come cartella condivisa dei budget.
class CartellaDropbox implements CartellaRinominabile {
  CartellaDropbox(this._connessione, this.radice);

  final Future<ConnessioneDropbox> Function() _connessione;

  /// Percorso nello spazio Dropbox, per esempio `/DuckySaving`.
  final String radice;

  /// Ultimo contenuto noto di ogni file, con la sua revisione: i registri
  /// degli altri dispositivi si riscaricano solo se sono cambiati, e il
  /// proprio registro non va riletto per aggiungervi in coda.
  final _noto = <String, ({String rev, String testo})>{};

  /// Revisioni viste nell'ultimo elenco di ogni cartella.
  final _riviste = <String, String>{};

  @override
  String get descrizione => 'Dropbox $radice';

  String _percorso(String budget, [String? nome]) =>
      '$radice/$budget${nome == null ? '' : '/$nome'}';

  @override
  Future<String?> leggi(String budget, String nome) async {
    final p = _percorso(budget, nome);
    final c = await _connessione();
    final rev = _riviste[p];
    final noto = _noto[p];
    if (rev != null && noto != null && noto.rev == rev) return noto.testo;
    // I registri crescono solo in coda: gli altri file si riscrivono interi.
    final f = noto != null && nome.endsWith('.jsonl')
        ? await c.scaricaCoda(p, noto.testo)
        : await c.scarica(p);
    if (f == null) return null;
    if (f.rev != null) _noto[p] = (rev: f.rev!, testo: f.testo);
    return f.testo;
  }

  @override
  Future<void> scrivi(String budget, String nome, String contenuto) async {
    final p = _percorso(budget, nome);
    final rev = await (await _connessione()).carica(p, contenuto);
    if (rev != null) {
      _noto[p] = (rev: rev, testo: contenuto);
    } else {
      _noto.remove(p);
    }
  }

  /// Dropbox non sa aggiungere in coda: si riscrive il file intero. Ogni
  /// file ha un solo scrittore, quindi non si perde nulla.
  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) async {
    final p = _percorso(budget, nome);
    final c = await _connessione();
    final noto = _noto[p];
    final meta = await c.metadati(p);
    String attuale;
    if (meta == null) {
      attuale = '';
    } else if (noto != null && noto.rev == meta['rev']) {
      attuale = noto.testo;
    } else {
      attuale = (await c.scarica(p))?.testo ?? '';
    }
    await scrivi(budget, nome, attuale + contenuto);
  }

  @override
  Future<int?> dimensione(String budget, String nome) async {
    final meta = await (await _connessione()).metadati(_percorso(budget, nome));
    if (meta == null) return null;
    final byte = meta['size'];
    return byte is int ? byte : null;
  }

  @override
  Future<void> elimina(String budget, String nome) async {
    final p = _percorso(budget, nome);
    _noto.remove(p);
    _riviste.remove(p);
    await (await _connessione()).eliminaFile(p);
  }

  @override
  Future<List<String>> elenca(String budget) async {
    final voci = await (await _connessione()).elenca(_percorso(budget));
    final nomi = <String>[];
    for (final v in voci) {
      if (v['.tag'] != 'file') continue;
      final nome = v['name'] as String;
      nomi.add(nome);
      final rev = v['rev'];
      if (rev is String) _riviste[_percorso(budget, nome)] = rev;
    }
    // I file spariti (cancellati da un altro dispositivo, o cartella
    // sparita) non devono più passare per «invariati» in `leggi`.
    final cartella = '${_percorso(budget)}/';
    final presenti = {for (final n in nomi) _percorso(budget, n)};
    _riviste.removeWhere(
      (k, _) => k.startsWith(cartella) && !presenti.contains(k),
    );
    return nomi;
  }

  @override
  Future<void> rinominaSottocartella(String da, String a) async {
    await (await _connessione()).sposta(_percorso(da), _percorso(a));
    final vecchio = '${_percorso(da)}/';
    _noto.removeWhere((k, _) => k.startsWith(vecchio));
    _riviste.removeWhere((k, _) => k.startsWith(vecchio));
  }

  @override
  Future<List<String>> budget() async {
    final voci = await (await _connessione()).elenca(radice);
    return [
      for (final v in voci)
        if (v['.tag'] == 'folder') v['name'] as String,
    ];
  }
}

/// Il collegamento a Dropbox di questo telefono: uno solo, valido per tutti i
/// budget. Sta nel portachiavi di sistema; senza portachiavi, in
/// `dropbox.json` nella cartella privata dell'app (vedi [ArchivioDropbox]).
class DropboxSalvato {
  DropboxSalvato._();

  static ConnessioneDropbox? _corrente;
  static bool _letto = false;

  static Future<ArchivioDropbox> _archivio() async => ArchivioDropbox(
    const PortachiaviSistema(),
    File('${(await getApplicationSupportDirectory()).path}/dropbox.json'),
  );

  /// Il collegamento attuale, `null` se Dropbox non è collegato.
  static Future<ConnessioneDropbox?> corrente() async {
    if (!_letto) {
      final salvata = await (await _archivio()).leggi();
      // Un'altra chiamata (collega, scollega) può aver già deciso.
      if (_letto) return _corrente;
      _corrente = salvata.connessione;
      _letto = salvata.certo;
    }
    return _corrente;
  }

  /// Solo per i test: imposta il collegamento senza toccare il disco.
  @visibleForTesting
  static void provaImposta(ConnessioneDropbox? c) {
    _corrente = c;
    _letto = true;
  }

  /// Come [corrente], ma con un errore comprensibile se non c'è.
  static Future<ConnessioneDropbox> richiedi() async =>
      await corrente() ?? (throw ErroreDropbox(lCorrente.errDbxNonCollegato));

  static Future<void> imposta(ConnessioneDropbox c) async {
    await (await _archivio()).salva(c);
    _corrente = c;
    _letto = true;
  }

  static Future<void> scollega() async {
    await (await _archivio()).dimentica();
    _corrente = null;
    _letto = true;
  }
}
