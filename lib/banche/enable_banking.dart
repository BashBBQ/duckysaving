/// Client di Enable Banking (BANCHE.md): JWT RS256 firmato in locale con la
/// chiave privata dell'app, autorizzazione nel browser, scarico di conti e
/// movimenti. La chiave non lascia mai il dispositivo e non va mai nei log.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/asn1.dart';
import 'package:pointycastle/export.dart';

const indirizzoApi = 'https://api.enablebanking.com';
const indirizzoRitorno = 'https://bashbbq.github.io/duckysaving/callback';

/// Errore dell'API o della chiave, con un messaggio da mostrare.
class ErroreBanca implements Exception {
  const ErroreBanca(this.messaggio, {this.codice});
  final String messaggio;

  /// Codice di Enable Banking (per esempio `EXPIRED_SESSION`), se c'è.
  final String? codice;

  /// Vero se il consenso è scaduto o revocato: serve "Rinnova".
  bool get consensoScaduto => const {
    'EXPIRED_SESSION',
    'REVOKED_SESSION',
    'SESSION_DOES_NOT_EXIST',
    'CLOSED_SESSION',
  }.contains(codice);

  @override
  String toString() => messaggio;
}

// ---------------------------------------------------------------------------
// Chiave e JWT

/// Legge una chiave privata RSA in formato PEM, PKCS#8 (`BEGIN PRIVATE
/// KEY`) o PKCS#1 (`BEGIN RSA PRIVATE KEY`).
RSAPrivateKey leggiChiavePem(String pem) {
  final m = RegExp(
    r'-----BEGIN (RSA )?PRIVATE KEY-----([\s\S]*?)-----END (RSA )?PRIVATE KEY-----',
  ).firstMatch(pem);
  if (m == null) {
    throw const ErroreBanca(
      'Il file non contiene una chiave privata RSA in formato PEM.',
    );
  }
  try {
    var der = base64.decode(m.group(2)!.replaceAll(RegExp(r'\s'), ''));
    if (m.group(1) == null) {
      // PKCS#8: SEQUENCE { versione, algoritmo, OCTET STRING { PKCS#1 } }
      final esterna = ASN1Parser(der).nextObject() as ASN1Sequence;
      der = (esterna.elements![2] as ASN1OctetString).octets!;
    }
    final s = ASN1Parser(der).nextObject() as ASN1Sequence;
    BigInt n(int i) => (s.elements![i] as ASN1Integer).integer!;
    return RSAPrivateKey(n(1), n(3), n(4), n(5));
  } catch (_) {
    throw const ErroreBanca('La chiave privata non è leggibile.');
  }
}

String _b64(List<int> byte) => base64Url.encode(byte).replaceAll('=', '');

/// JWT per l'API: header `kid` = id dell'app, `iss` `enablebanking.com`,
/// `aud` `api.enablebanking.com`, validità di un'ora (massimo 24).
String creaJwt({
  required String idApp,
  required RSAPrivateKey chiave,
  DateTime? ora,
  Duration durata = const Duration(hours: 1),
}) {
  final iat = (ora ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
  final header = _b64(
    utf8.encode(jsonEncode({'typ': 'JWT', 'alg': 'RS256', 'kid': idApp})),
  );
  final corpo = _b64(
    utf8.encode(
      jsonEncode({
        'iss': 'enablebanking.com',
        'aud': 'api.enablebanking.com',
        'iat': iat,
        'exp': iat + durata.inSeconds,
      }),
    ),
  );
  final firmatario = RSASigner(SHA256Digest(), '0609608648016503040201')
    ..init(true, PrivateKeyParameter<RSAPrivateKey>(chiave));
  final firma = firmatario.generateSignature(
    Uint8List.fromList(utf8.encode('$header.$corpo')),
  );
  return '$header.$corpo.${_b64(firma.bytes)}';
}

/// `state` casuale per l'autorizzazione.
String statoCasuale() {
  final r = Random.secure();
  return _b64([for (var i = 0; i < 18; i++) r.nextInt(256)]);
}

/// Legge il codice incollato dall'utente: il codice da solo oppure
/// l'indirizzo intero della pagina di ritorno (`...?code=...&state=...`).
/// Se nell'indirizzo c'è uno `state` diverso da [statoAtteso], o un errore
/// della banca, lancia [ErroreBanca].
String codiceDaIncollato(String testo, {required String statoAtteso}) {
  final t = testo.trim();
  if (t.isEmpty) throw const ErroreBanca('Incolla il codice.');
  final uri = Uri.tryParse(t);
  if (uri != null && uri.hasQuery && uri.queryParameters.isNotEmpty) {
    final q = uri.queryParameters;
    if (q['error'] case final e?) {
      throw ErroreBanca(
        'La banca ha rifiutato l\'accesso: ${q['error_description'] ?? e}.',
      );
    }
    if (q['state'] case final s? when s != statoAtteso) {
      throw const ErroreBanca(
        'Il codice viene da un\'altra richiesta: ripeti il collegamento.',
      );
    }
    if (q['code'] case final c? when c.isNotEmpty) return c;
    throw const ErroreBanca('Nell\'indirizzo non c\'è il codice.');
  }
  if (t.contains(RegExp(r'\s'))) {
    throw const ErroreBanca('Il codice non deve contenere spazi.');
  }
  return t;
}

// ---------------------------------------------------------------------------
// API

/// Conto restituito da `POST /sessions`.
class ContoBanca {
  const ContoBanca({
    required this.uid,
    required this.hash,
    required this.descrizione,
  });

  /// Chiave per i movimenti, valida finché la sessione è attiva.
  final String uid;

  /// `identification_hash`: stabile tra una sessione e l'altra.
  final String hash;
  final String descrizione;
}

/// Sessione autorizzata.
class SessioneBanca {
  const SessioneBanca({
    required this.id,
    required this.conti,
    required this.scadenza,
  });
  final String id;
  final List<ContoBanca> conti;
  final DateTime scadenza;
}

/// Esegue una richiesta HTTP e restituisce stato e corpo. Sostituibile nei
/// test.
typedef Trasporto = Future<({int stato, String corpo})> Function(
  String metodo,
  Uri indirizzo,
  Map<String, String> intestazioni,
  String? corpo,
);

Future<({int stato, String corpo})> trasportoHttp(
  String metodo,
  Uri indirizzo,
  Map<String, String> intestazioni,
  String? corpo, {
  Duration attesa = const Duration(seconds: 60),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final r = await client.openUrl(metodo, indirizzo);
    intestazioni.forEach(r.headers.set);
    if (corpo != null) r.add(utf8.encode(corpo));
    final risposta = await r.close().timeout(attesa);
    // Il limite vale anche per il corpo: tra un pezzo e il successivo.
    final testo = await risposta.timeout(attesa).transform(utf8.decoder).join();
    return (stato: risposta.statusCode, corpo: testo);
  } on SocketException {
    throw const ErroreBanca('Nessuna connessione: riprova quando c\'è rete.');
  } on TimeoutException {
    throw const ErroreBanca('La banca non risponde: riprova tra poco.');
  } on TlsException {
    throw const ErroreBanca('Connessione non sicura: riprova.');
  } on HttpException {
    throw const ErroreBanca('Connessione interrotta: riprova.');
  } on FormatException {
    throw const ErroreBanca('Risposta di Enable Banking non leggibile.');
  } finally {
    client.close(force: true);
  }
}

class EnableBanking {
  EnableBanking({
    required this.idApp,
    required this.chiave,
    Trasporto? trasporto,
    DateTime Function()? orologio,
  }) : _trasporto = trasporto ?? trasportoHttp,
       _ora = orologio ?? DateTime.now;

  final String idApp;
  final RSAPrivateKey chiave;
  final Trasporto _trasporto;
  final DateTime Function() _ora;

  Future<Map<String, Object?>> _chiama(
    String metodo,
    String percorso, {
    Map<String, String>? query,
    Map<String, Object?>? corpo,
  }) async {
    final uri = Uri.parse(
      '$indirizzoApi$percorso',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
    final r = await _trasporto(metodo, uri, {
      'Authorization':
          'Bearer ${creaJwt(idApp: idApp, chiave: chiave, ora: _ora())}',
      'Accept': 'application/json',
      if (corpo != null) 'Content-Type': 'application/json',
    }, corpo == null ? null : jsonEncode(corpo));
    Object? json;
    try {
      json = r.corpo.isEmpty ? <String, Object?>{} : jsonDecode(r.corpo);
    } on FormatException {
      json = null;
    }
    if (r.stato < 200 || r.stato >= 300) {
      final m = json is Map ? json : const {};
      final codice = m['error'] as String?;
      final testo = m['message'] as String? ?? 'errore ${r.stato}';
      throw ErroreBanca(switch (codice) {
        'EXPIRED_SESSION' ||
        'REVOKED_SESSION' ||
        'SESSION_DOES_NOT_EXIST' => 'Consenso scaduto: premi «Rinnova».',
        'ALREADY_AUTHORIZED' || 'EXPIRED_AUTHORIZATION_CODE' =>
          'Questo codice è già stato usato o è scaduto: vale una volta '
              'sola. Premi di nuovo «Collega banca», autorizza e incolla il '
              'codice nuovo.',
        'ASPSP_RATE_LIMIT_EXCEEDED' =>
          'La banca limita gli accessi: riprova più tardi.',
        _ when r.stato == 401 =>
          'Enable Banking non accetta la chiave o l\'id dell\'app ($testo).',
        _ => 'Enable Banking: $testo',
      }, codice: codice);
    }
    if (json is! Map<String, Object?>) {
      throw const ErroreBanca('Risposta di Enable Banking non leggibile.');
    }
    return json;
  }

  /// Cerca la banca [cerca] in `/aspsps` (nome esatto, poi senza badare
  /// alle maiuscole, poi che inizia così) e ne restituisce il nome esatto e
  /// la durata massima del consenso.
  Future<({String nome, Duration? durata})> trovaBanca(
    String cerca, {
    String paese = 'IT',
  }) async {
    final r = await _chiama(
      'GET',
      '/aspsps',
      query: {'country': paese, 'psu_type': 'personal'},
    );
    final banche = [
      for (final a in (r['aspsps'] as List? ?? const []))
        if (a is Map && a['name'] is String) a,
    ];
    final c = cerca.toLowerCase();
    for (final prova in <bool Function(String)>[
      (n) => n == cerca,
      (n) => n.toLowerCase() == c,
      (n) => n.toLowerCase().startsWith('$c '),
    ]) {
      for (final a in banche) {
        final nome = a['name'] as String;
        if (!prova(nome)) continue;
        final secondi = a['maximum_consent_validity'];
        return (
          nome: nome,
          durata: secondi is int ? Duration(seconds: secondi) : null,
        );
      }
    }
    throw ErroreBanca('$cerca non è nell\'elenco delle banche ($paese).');
  }

  /// Avvia l'autorizzazione e restituisce l'indirizzo da aprire nel browser.
  Future<Uri> avviaAutorizzazione({
    required String banca,
    required String stato,
    required DateTime scadenza,
    String paese = 'IT',
  }) async {
    final r = await _chiama(
      'POST',
      '/auth',
      corpo: {
        'access': {'valid_until': scadenza.toUtc().toIso8601String()},
        'aspsp': {'name': banca, 'country': paese},
        'state': stato,
        'redirect_url': indirizzoRitorno,
        'psu_type': 'personal',
        'language': 'it',
      },
    );
    final url = r['url'];
    if (url is! String) {
      throw const ErroreBanca('Manca l\'indirizzo della banca.');
    }
    return Uri.parse(url);
  }

  /// Scambia il codice con una sessione e i suoi conti.
  ///
  /// Un conto senza `uid` non dà movimenti (bloccato, chiuso o non esposto
  /// dalla banca). Se `POST /sessions` non dà conti consultabili, si rilegge
  /// la sessione con `GET /sessions/{id}`: alcune banche (per esempio con la
  /// conferma nella loro app) li rendono disponibili solo dopo. Senza conti,
  /// l'errore dice lo stato della sessione e quanti conti la banca ha dato.
  Future<SessioneBanca> creaSessione(String codice) async {
    final r = await _chiama('POST', '/sessions', corpo: {'code': codice});
    final id = r['session_id'];
    if (id is! String) throw const ErroreBanca('Manca la sessione.');
    final accesso = r['access'];
    final scadenza = accesso is Map
        ? DateTime.tryParse('${accesso['valid_until']}')
        : null;
    final dati = [
      for (final c in (r['accounts'] as List? ?? const []))
        if (c is Map) c,
    ];
    var conti = [
      for (final c in dati)
        if (c['uid'] is String)
          ContoBanca(
            uid: c['uid'] as String,
            hash: (c['identification_hash'] as String?) ?? c['uid'] as String,
            descrizione: _descrizione(c),
          ),
    ];
    if (conti.isEmpty) {
      final letta = await _rileggiSessione(id, dati);
      conti = letta.conti;
      if (conti.isEmpty) {
        throw ErroreBanca(
          'La banca non ha restituito conti consultabili '
          '(stato della sessione: ${letta.stato ?? '?'}; conti nella '
          'risposta: ${dati.length}, senza accesso ai movimenti: '
          '${dati.where((c) => c['uid'] is! String).length}). Nella pagina '
          'della banca scegli i conti da condividere e conferma anche '
          'nell\'app della banca, se lo chiede; poi riprova.',
          codice: 'NESSUN_CONTO',
        );
      }
    }
    return SessioneBanca(
      id: id,
      scadenza: (scadenza ?? _ora().add(const Duration(days: 90))).toLocal(),
      conti: conti,
    );
  }

  /// Conti di una sessione da `GET /sessions/{id}` (`accounts_data`), con la
  /// descrizione presa da [dati] (la risposta di `POST /sessions`) o, se
  /// manca, da `/accounts/{uid}/details`.
  Future<({String? stato, List<ContoBanca> conti})> _rileggiSessione(
    String id,
    List<Map<Object?, Object?>> dati,
  ) async {
    final Map<String, Object?> r;
    try {
      r = await _chiama('GET', '/sessions/${Uri.encodeComponent(id)}');
    } on ErroreBanca {
      return (stato: null, conti: const <ContoBanca>[]);
    }
    final perHash = {
      for (final c in dati)
        if (c['identification_hash'] case final String h) h: c,
    };
    final conti = <ContoBanca>[];
    for (final a in (r['accounts_data'] as List? ?? const [])) {
      if (a is! Map || a['uid'] is! String) continue;
      final uid = a['uid'] as String;
      final hash = (a['identification_hash'] as String?) ?? uid;
      var descrizione = perHash[hash] == null
          ? null
          : _descrizione(perHash[hash]!);
      if (descrizione == null) {
        try {
          descrizione = _descrizione(
            await _chiama(
              'GET',
              '/accounts/${Uri.encodeComponent(uid)}/details',
            ),
          );
        } on ErroreBanca {
          descrizione = 'Conto';
        }
      }
      conti.add(ContoBanca(uid: uid, hash: hash, descrizione: descrizione));
    }
    return (stato: r['status'] as String?, conti: conti);
  }

  static String _descrizione(Map<Object?, Object?> c) {
    final nome = (c['name'] ?? c['product']) as String?;
    final id = c['account_id'];
    final iban = id is Map ? id['iban'] as String? : null;
    final coda = iban == null || iban.length < 4
        ? null
        : '…${iban.substring(iban.length - 4)}';
    return [?nome, ?coda].join(' ').trim().isEmpty
        ? 'Conto'
        : [?nome, ?coda].join(' ');
  }

  /// Movimenti del conto [uid] dal giorno [dal], tutte le pagine.
  Future<List<Object?>> movimenti(String uid, DateTime dal) async {
    final righe = <Object?>[];
    String? continua;
    final data =
        '${dal.year.toString().padLeft(4, '0')}-'
        '${dal.month.toString().padLeft(2, '0')}-'
        '${dal.day.toString().padLeft(2, '0')}';
    for (var pagina = 0; pagina < 100; pagina++) {
      final r = await _chiama(
        'GET',
        '/accounts/${Uri.encodeComponent(uid)}/transactions',
        query: {'date_from': data, 'continuation_key': ?continua},
      );
      righe.addAll(r['transactions'] as List? ?? const []);
      continua = r['continuation_key'] as String?;
      if (continua == null || continua.isEmpty) break;
    }
    return righe;
  }

  /// Saldi del conto [uid] (`/accounts/{uid}/balances`), come li dà la banca.
  Future<List<Object?>> saldi(String uid) async {
    final r = await _chiama(
      'GET',
      '/accounts/${Uri.encodeComponent(uid)}/balances',
    );
    return r['balances'] as List? ?? const [];
  }

  /// Chiude la sessione (e, se possibile, il consenso presso la banca).
  Future<void> chiudiSessione(String id) async {
    await _chiama('DELETE', '/sessions/${Uri.encodeComponent(id)}');
  }
}
