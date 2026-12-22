// SPDX-License-Identifier: GPL-3.0-or-later
/// Budget protetti da password (DECISIONI.md, voce 38).
///
/// - **Chiave dei dati.** Ogni budget protetto ha una chiave casuale di 256
///   bit. Da questa si ricavano (HKDF-SHA256) la chiave del database, quella
///   dei file nella cartella condivisa e quella che firma la protezione.
/// - **Password.** Non si salva mai: con Argon2id e un sale casuale se ne
///   ricava una chiave che cifra (AES-256-GCM) la chiave dei dati. Il
///   risultato, [ProtezioneBudget], sta accanto al database
///   (`<file>.chiave`) e in `budget.json` della cartella condivisa. Una
///   password sbagliata non supera il controllo di GCM: non c'è altro modo di
///   aprire il budget, e nessun recupero.
/// - **Cambio della password.** Si cifra di nuovo solo la chiave dei dati:
///   database, backup e registri non cambiano, e gli altri dispositivi
///   ricevono la nuova protezione dalla cartella condivisa.
/// - **Database.** SQLite3MultipleCiphers (ChaCha20-Poly1305) con la chiave
///   del database; i backup fatti con `VACUUM INTO` restano cifrati.
/// - **Cartella condivisa.** Ogni riga di ogni file è cifrata a sé con
///   AES-256-GCM ([CartellaCifrata]), così il registro si può ancora scrivere
///   in coda.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'sincronizzazione.dart';

/// La password non apre il budget.
class PasswordErrata implements Exception {
  const PasswordErrata();

  @override
  String toString() => 'Password errata.';
}

/// Lunghezza minima di una password nuova.
const lunghezzaMinimaPassword = 8;

/// Problema di una password nuova; il testo lo sceglie l'interfaccia.
enum ErrorePasswordNuova { corta, nonCoincidono }

/// Controlla una password nuova: restituisce il problema o `null` se va bene.
ErrorePasswordNuova? controllaPasswordNuova(String password, String ripetuta) {
  if (password.length < lunghezzaMinimaPassword) {
    return ErrorePasswordNuova.corta;
  }
  if (password != ripetuta) return ErrorePasswordNuova.nonCoincidono;
  return null;
}

final _casuale = Random.secure();

Uint8List _byteCasuali(int n) =>
    Uint8List.fromList(List.generate(n, (_) => _casuale.nextInt(256)));

final _aes = AesGcm.with256bits();

/// Chiave di [scopo] ricavata dalla chiave dei dati.
Future<List<int>> _sottochiave(List<int> chiave, String scopo) async {
  final k = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
    secretKey: SecretKey(chiave),
    nonce: utf8.encode('duckysaving'),
    info: utf8.encode(scopo),
  );
  return k.extractBytes();
}

/// La chiave dei dati cifrata con la password, con i parametri per
/// ricavarla di nuovo.
class ProtezioneBudget {
  const ProtezioneBudget({
    required this.memoria,
    required this.iterazioni,
    required this.parallelismo,
    required this.sale,
    required this.chiaveCifrata,
    required this.modificata,
    required this.firma,
  });

  /// Parametri di Argon2id per le password nuove: 64 MiB, 3 passaggi.
  /// Ogni protezione salva i propri parametri, che si usano per
  /// sbloccarla: le protezioni scritte prima (2 passaggi) restano valide.
  /// Il cambio di password ([conPassword]) porta la protezione a questi
  /// valori.
  static const memoriaPredefinita = 65536;
  static const iterazioniPredefinite = 3;

  /// Memoria di Argon2id in KiB.
  final int memoria;
  final int iterazioni;
  final int parallelismo;
  final List<int> sale;

  /// Nonce (12 byte), chiave dei dati cifrata (32) e codice GCM (16).
  final List<int> chiaveCifrata;

  /// Quando è stata impostata la password (millisecondi): tra due
  /// protezioni dello stesso budget vale la più recente.
  final int modificata;

  /// HMAC-SHA256 dei campi qui sopra con una chiave ricavata dalla chiave
  /// dei dati: prova che la protezione l'ha scritta chi conosce il budget.
  final List<int> firma;

  /// Protegge con [password] una chiave dei dati nuova. Restituisce la
  /// protezione e la chiave.
  static Future<(ProtezioneBudget, Uint8List)> nuova(
    String password, {
    int memoria = memoriaPredefinita,
    int iterazioni = iterazioniPredefinite,
  }) async {
    final chiave = _byteCasuali(32);
    final p = await proteggi(
      chiave,
      password,
      memoria: memoria,
      iterazioni: iterazioni,
    );
    return (p, chiave);
  }

  /// Cifra [chiave] con [password] (sale nuovo).
  static Future<ProtezioneBudget> proteggi(
    List<int> chiave,
    String password, {
    int memoria = memoriaPredefinita,
    int iterazioni = iterazioniPredefinite,
    DateTime? ora,
  }) async {
    final sale = _byteCasuali(16);
    final kek = await _daPassword(password, sale, memoria, iterazioni, 1);
    final nonce = _byteCasuali(12);
    final scatola = await _aes.encrypt(
      chiave,
      secretKey: SecretKey(kek),
      nonce: nonce,
      aad: utf8.encode('duckysaving-chiave-1'),
    );
    final senzaFirma = ProtezioneBudget(
      memoria: memoria,
      iterazioni: iterazioni,
      parallelismo: 1,
      sale: sale,
      chiaveCifrata: scatola.concatenation(),
      modificata: (ora ?? DateTime.now()).millisecondsSinceEpoch,
      firma: const [],
    );
    return senzaFirma._conFirma(await senzaFirma._calcolaFirma(chiave));
  }

  ProtezioneBudget _conFirma(List<int> firma) => ProtezioneBudget(
    memoria: memoria,
    iterazioni: iterazioni,
    parallelismo: parallelismo,
    sale: sale,
    chiaveCifrata: chiaveCifrata,
    modificata: modificata,
    firma: firma,
  );

  /// La stessa chiave dei dati protetta con un'altra password, con i
  /// parametri di Argon2id predefiniti (non quelli della protezione di prima).
  ///
  /// L'istante di modifica è sempre successivo a quello della protezione di
  /// partenza, anche se l'orologio è fermo o torna indietro: altrimenti due
  /// cambi ravvicinati risulterebbero contemporanei e gli altri dispositivi
  /// terrebbero la password vecchia.
  Future<ProtezioneBudget> conPassword(
    List<int> chiave,
    String password, {
    DateTime? ora,
  }) {
    final adesso = (ora ?? DateTime.now()).millisecondsSinceEpoch;
    return proteggi(
      chiave,
      password,
      ora: DateTime.fromMillisecondsSinceEpoch(
        adesso > modificata ? adesso : modificata + 1,
      ),
    );
  }

  /// Ricava la chiave dei dati da [password]; lancia [PasswordErrata].
  Future<Uint8List> sblocca(String password) async {
    final kek = await _daPassword(
      password,
      sale,
      memoria,
      iterazioni,
      parallelismo,
    );
    try {
      final chiaro = await _aes.decrypt(
        SecretBox.fromConcatenation(
          chiaveCifrata,
          nonceLength: 12,
          macLength: 16,
        ),
        secretKey: SecretKey(kek),
        aad: utf8.encode('duckysaving-chiave-1'),
      );
      return Uint8List.fromList(chiaro);
    } on SecretBoxAuthenticationError {
      throw const PasswordErrata();
    }
  }

  /// Vero se la firma è valida per la chiave dei dati [chiave].
  Future<bool> firmataCon(List<int> chiave) async {
    final attesa = await _calcolaFirma(chiave);
    if (attesa.length != firma.length) return false;
    var diversi = 0;
    for (var i = 0; i < attesa.length; i++) {
      diversi |= attesa[i] ^ firma[i];
    }
    return diversi == 0;
  }

  Future<List<int>> _calcolaFirma(List<int> chiave) async {
    final k = await _sottochiave(chiave, 'firma');
    final testo = jsonEncode(_campi());
    final mac = await Hmac.sha256().calculateMac(
      utf8.encode(testo),
      secretKey: SecretKey(k),
    );
    return mac.bytes;
  }

  Map<String, Object?> _campi() => {
    'versione': 1,
    'kdf': 'argon2id',
    'memoria': memoria,
    'iterazioni': iterazioni,
    'parallelismo': parallelismo,
    'sale': base64.encode(sale),
    'chiave': base64.encode(chiaveCifrata),
    'modificata': modificata,
  };

  Map<String, Object?> json() => {..._campi(), 'firma': base64.encode(firma)};

  /// Legge una protezione; `null` se il formato non è riconosciuto.
  static ProtezioneBudget? daJson(Object? j) {
    try {
      if (j case {
        'versione': 1,
        'kdf': 'argon2id',
        'memoria': final int memoria,
        'iterazioni': final int iterazioni,
        'parallelismo': final int parallelismo,
        'sale': final String sale,
        'chiave': final String chiave,
        'modificata': final int modificata,
        'firma': final String firma,
      }) {
        // Parametri assurdi (file rovinato o scritto da altri) non devono
        // bloccare l'app per minuti o esaurire la memoria. Memoria in KiB:
        // al massimo 262144 (256 MiB); l'app scrive 64 MiB, le protezioni
        // vecchie usano meno.
        if (memoria < 8192 || memoria > 262144) return null;
        if (iterazioni < 1 || iterazioni > 10) return null;
        if (parallelismo < 1 || parallelismo > 8) return null;
        final c = base64.decode(chiave);
        if (c.length != 12 + 32 + 16) return null;
        return ProtezioneBudget(
          memoria: memoria,
          iterazioni: iterazioni,
          parallelismo: parallelismo,
          sale: base64.decode(sale),
          chiaveCifrata: c,
          modificata: modificata,
          firma: base64.decode(firma),
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ProtezioneBudget &&
      jsonEncode(other.json()) == jsonEncode(json());

  @override
  int get hashCode => jsonEncode(json()).hashCode;
}

/// Argon2id in un isolate a parte: dura qualche decimo di secondo e
/// l'interfaccia non deve fermarsi.
Future<List<int>> _daPassword(
  String password,
  List<int> sale,
  int memoria,
  int iterazioni,
  int parallelismo,
) => Isolate.run(() async {
  final argon = Argon2id(
    parallelism: parallelismo,
    memory: memoria,
    iterations: iterazioni,
    hashLength: 32,
  );
  final k = await argon.deriveKeyFromPassword(password: password, nonce: sale);
  return k.extractBytes();
});

/// Testo da passare a `PRAGMA key` per il database di un budget protetto:
/// la chiave del database in esadecimale.
Future<String> chiaveDatabase(List<int> chiave) async {
  final k = await _sottochiave(chiave, 'database');
  return k.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Cifra e decifra righe di testo per la cartella condivisa.
class Cifrario {
  Cifrario._(this._chiave);

  static Future<Cifrario> da(List<int> chiave) async =>
      Cifrario._(SecretKey(await _sottochiave(chiave, 'cartella')));

  final SecretKey _chiave;

  static const _prefisso = 'dsc1:';

  /// Una riga cifrata: `dsc1:` e in base64 nonce, testo cifrato e codice.
  /// [contesto] (budget e file) è autenticato: una riga spostata in un altro
  /// file non si decifra.
  Future<String> cifra(String testo, String contesto) async {
    final scatola = await _aes.encrypt(
      utf8.encode(testo),
      secretKey: _chiave,
      nonce: _byteCasuali(12),
      aad: utf8.encode(contesto),
    );
    return '$_prefisso${base64.encode(scatola.concatenation())}';
  }

  /// Il testo di una riga cifrata; `null` se non è valida (incompleta,
  /// rovinata o cifrata con un'altra chiave).
  Future<String?> decifra(String riga, String contesto) async {
    if (!riga.startsWith(_prefisso)) return null;
    try {
      final chiaro = await _aes.decrypt(
        SecretBox.fromConcatenation(
          base64.decode(riga.substring(_prefisso.length)),
          nonceLength: 12,
          macLength: 16,
        ),
        secretKey: _chiave,
        aad: utf8.encode(contesto),
      );
      return utf8.decode(chiaro);
    } catch (_) {
      return null;
    }
  }
}

/// Una [CartellaSinc] i cui file sono cifrati riga per riga con la chiave
/// del budget. `budget.json` resta leggibile solo in parte: l'id, la
/// protezione (per chi deve sbloccare il budget) e il resto cifrato.
class CartellaCifrata implements CartellaSinc {
  CartellaCifrata(
    this.interna, {
    required this.cifrario,
    required this.chiave,
    required this.protezione,
    this.protezioneCambiata,
  });

  final CartellaSinc interna;
  final Cifrario cifrario;

  /// Chiave dei dati, per controllare la firma delle protezioni nuove.
  final List<int> chiave;

  /// Protezione attuale del budget, scritta in `budget.json`.
  ProtezioneBudget protezione;

  /// Chiamata quando arriva dalla cartella una protezione più recente
  /// (password cambiata su un altro dispositivo).
  final Future<void> Function(ProtezioneBudget)? protezioneCambiata;

  static String _contesto(String budget, String nome) => '$budget/$nome';

  /// Ultima versione letta di ogni file, cifrata e in chiaro: i registri si
  /// rileggono a ogni giro e decifrarli di nuovo bloccherebbe l'interfaccia.
  final _letti = <String, ({String cifrato, String chiaro})>{};

  @override
  String get descrizione => interna.descrizione;

  @override
  Future<List<String>> budget() => interna.budget();

  @override
  Future<List<String>> elenca(String budget) => interna.elenca(budget);

  @override
  Future<int?> dimensione(String budget, String nome) =>
      interna.dimensione(budget, nome);

  @override
  Future<void> elimina(String budget, String nome) =>
      interna.elimina(budget, nome);

  Future<String> _cifraRighe(String budget, String nome, String testo) async {
    final out = StringBuffer();
    final righe = testo.split('\n');
    for (var i = 0; i < righe.length; i++) {
      final r = righe[i];
      if (r.isNotEmpty) {
        out.write(await cifrario.cifra(r, _contesto(budget, nome)));
      }
      if (i < righe.length - 1) out.write('\n');
    }
    return out.toString();
  }

  @override
  Future<String?> leggi(String budget, String nome) async {
    final testo = await interna.leggi(budget, nome);
    if (testo == null) return null;
    if (nome == 'budget.json') {
      try {
        final j = jsonDecode(testo);
        if (j case {'dati': final String dati}) {
          return await cifrario.decifra(dati, _contesto(budget, nome));
        }
      } catch (e) {
        debugPrint('budget.json cifrato di $budget non leggibile: $e');
      }
      return null;
    }
    final letto = _letti[_contesto(budget, nome)];
    if (letto != null && letto.cifrato == testo) return letto.chiaro;
    final out = StringBuffer();
    var completo = true;
    // Una riga che non si decifra si salta: quella scritta a metà si rilegge
    // al giro dopo (il file non va in cache), una rovinata non deve
    // nascondere le successive.
    for (final r in const LineSplitter().convert(testo)) {
      if (r.trim().isEmpty) continue;
      final chiaro = await cifrario.decifra(r, _contesto(budget, nome));
      if (chiaro == null) {
        completo = false;
        continue;
      }
      out.writeln(chiaro);
    }
    final chiaro = out.toString();
    if (completo) {
      _letti[_contesto(budget, nome)] = (cifrato: testo, chiaro: chiaro);
    }
    return chiaro;
  }

  @override
  Future<void> scrivi(String budget, String nome, String contenuto) async {
    if (nome == 'budget.json') {
      await interna.scrivi(
        budget,
        nome,
        jsonEncode({
          'id': budget,
          'protezione': protezione.json(),
          'dati': await cifrario.cifra(contenuto, _contesto(budget, nome)),
        }),
      );
      return;
    }
    await interna.scrivi(
      budget,
      nome,
      await _cifraRighe(budget, nome, contenuto),
    );
  }

  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) async =>
      interna.aggiungi(
        budget,
        nome,
        await _cifraRighe(budget, nome, contenuto),
      );

  /// Allinea la protezione con quella in `budget.json`: se nella cartella
  /// ce n'è una più recente firmata con la chiave del budget la adotta,
  /// se è più vecchia ci scrive la propria. Lascia stare le altre.
  Future<void> allineaProtezione(String budget) async {
    final testo = await interna.leggi(budget, 'budget.json');
    if (testo == null) return;
    final Object? j;
    try {
      j = jsonDecode(testo);
    } catch (_) {
      return;
    }
    if (j is! Map<String, Object?>) return;
    if (j['sostituito'] == true) {
      throw BudgetSostituito(eliminato: j['eliminato'] == true);
    }
    final remota = ProtezioneBudget.daJson(j['protezione']);
    if (remota == null || remota == protezione) return;
    if (remota.modificata > protezione.modificata) {
      if (!await remota.firmataCon(chiave)) return;
      protezione = remota;
      await protezioneCambiata?.call(remota);
    } else if (j['dati'] is String) {
      await interna.scrivi(
        budget,
        'budget.json',
        jsonEncode({...j, 'protezione': protezione.json()}),
      );
    }
  }
}
