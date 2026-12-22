// SPDX-License-Identifier: GPL-3.0-or-later
/// Controllo facoltativo degli aggiornamenti (DECISIONI.md, voce 30).
///
/// L'app legge un piccolo file pubblico, [indirizzoVersione], con l'ultima
/// versione pubblicata: il repository del codice è privato, quindi l'API
/// delle release di GitHub non è leggibile senza token. Si scarica solo quel
/// file, senza inviare dati. Senza rete, senza file o con qualsiasi risposta
/// inattesa il risultato è semplicemente "nessun aggiornamento": non lancia
/// mai errori e non blocca mai l'uso dell'app.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// File pubblico con l'ultima versione, aggiornato a ogni release con
/// `dart run tool/versione_json.dart` (vedi `docs/RELEASE.md`).
const indirizzoVersione = 'https://bashbbq.github.io/duckysaving/versione.json';

/// Una versione più recente di quella installata.
class Aggiornamento {
  const Aggiornamento({
    required this.versione,
    required this.pagina,
    this.note,
  });

  /// Versione disponibile, senza il prefisso "v".
  final String versione;

  /// Pagina di download, da aprire nel browser.
  final Uri pagina;

  /// Note brevi sulla versione, se ci sono.
  final String? note;
}

/// Estrae i numeri principali di una versione ("v1.2.3+4" → [1, 2, 3]).
/// Restituisce null se non somiglia a una versione.
List<int>? analizzaVersione(String testo) {
  final m = RegExp(r'^\s*v?(\d+(?:\.\d+)*)').firstMatch(testo);
  if (m == null) return null;
  return m.group(1)!.split('.').map(int.parse).toList();
}

/// Vero se [candidata] è strettamente più recente di [installata].
bool piuRecente(String candidata, String installata) {
  final a = analizzaVersione(candidata);
  final b = analizzaVersione(installata);
  if (a == null || b == null) return false;
  final n = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Legge `versione.json` (`{"versione": "0.1.3", "pagina": "https://…",
/// "note": "…"}`) e dice se c'è un aggiornamento.
Aggiornamento? aggiornamentoDaRisposta(String json, String installata) {
  try {
    final dati = jsonDecode(json);
    if (dati is! Map) return null;
    final versione = dati['versione'];
    final pagina = dati['pagina'];
    final note = dati['note'];
    if (versione is! String || pagina is! String) return null;
    final uri = Uri.tryParse(pagina);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    if (!piuRecente(versione, installata)) return null;
    return Aggiornamento(
      versione: versione.trim().replaceFirst(RegExp('^v'), ''),
      pagina: uri,
      note: note is String && note.trim().isNotEmpty ? note.trim() : null,
    );
  } catch (_) {
    return null;
  }
}

/// Scarica il file della versione; null se non raggiungibile.
typedef ScaricaVersione = Future<String?> Function();

/// Dimensione massima della risposta: il vero `versione.json` è di poche
/// centinaia di byte, e un server impazzito non deve riempire la memoria.
const maxVersioneByte = 64 * 1024;

/// Tempo massimo dell'intero controllo (connessione, risposta e lettura).
/// Un limite tra un pezzo e il successivo non basta: un server che manda
/// pochi byte ogni pochi secondi terrebbe aperta la richiesta per ore.
const limiteScaricoVersione = Duration(seconds: 30);

/// [indirizzo] e [limite] servono solo ai test; una risposta più grande di
/// [maxVersioneByte], o che non finisce entro [limite], dà `null`.
Future<String?> scaricaVersionePubblica({
  String? indirizzo,
  Duration limite = limiteScaricoVersione,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    return await _leggiVersione(
      client,
      indirizzo ?? indirizzoVersione,
    ).timeout(limite);
  } catch (_) {
    return null;
  } finally {
    // Chiude anche la lettura rimasta in corso dopo lo scadere del limite.
    client.close(force: true);
  }
}

Future<String?> _leggiVersione(HttpClient client, String indirizzo) async {
  final richiesta = await client.getUrl(Uri.parse(indirizzo));
  richiesta.headers.set('User-Agent', 'DuckySaving');
  final risposta = await richiesta.close();
  if (risposta.statusCode != 200 || risposta.contentLength > maxVersioneByte) {
    await risposta.drain<void>().catchError((_) {});
    return null;
  }
  final byte = <int>[];
  await for (final pezzo in risposta) {
    byte.addAll(pezzo);
    // Anche senza `Content-Length` (o con uno falso) si smette di leggere.
    if (byte.length > maxVersioneByte) return null;
  }
  return utf8.decode(byte);
}

/// Versione dell'app installata, da `pubspec.yaml`.
Future<String> versioneInstallata() async =>
    (await PackageInfo.fromPlatform()).version;

/// Versione con il numero di build, da mostrare ("0.1.9 (build 10)").
Future<String> versioneConBuild() async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (build ${info.buildNumber})';
}

/// Impostazioni dell'avviso, salvate sul dispositivo.
class PreferenzeAggiornamento {
  const PreferenzeAggiornamento({this.attivo = true, this.rimandatoIl});

  /// Interruttore "Controlla aggiornamenti".
  final bool attivo;

  /// Giorno in cui si è scelto "Più tardi".
  final DateTime? rimandatoIl;

  PreferenzeAggiornamento copia({bool? attivo, DateTime? rimandatoIl}) =>
      PreferenzeAggiornamento(
        attivo: attivo ?? this.attivo,
        rimandatoIl: rimandatoIl ?? this.rimandatoIl,
      );

  Map<String, Object?> toJson() => {
    'attivo': attivo,
    'rimandatoIl': rimandatoIl?.toIso8601String(),
  };

  static PreferenzeAggiornamento daJson(Object? j) {
    if (j is! Map) return const PreferenzeAggiornamento();
    final rimandato = j['rimandatoIl'];
    return PreferenzeAggiornamento(
      attivo: j['attivo'] is bool ? j['attivo'] as bool : true,
      rimandatoIl: rimandato is String ? DateTime.tryParse(rimandato) : null,
    );
  }
}

/// Le preferenze nel file `aggiornamenti.json` della cartella privata
/// dell'app. Errori di lettura o scrittura non contano: si usano i valori
/// predefiniti (controllo attivo).
class ImpostazioniAggiornamento {
  ImpostazioniAggiornamento._();

  static PreferenzeAggiornamento? _corrente;
  static bool _soloMemoria = false;

  static Future<File> _file() async => File(
    '${(await getApplicationSupportDirectory()).path}/aggiornamenti.json',
  );

  static Future<PreferenzeAggiornamento> leggi() async {
    final c = _corrente;
    if (c != null) return c;
    var p = const PreferenzeAggiornamento();
    if (!_soloMemoria) {
      try {
        final f = await _file();
        if (await f.exists()) {
          p = PreferenzeAggiornamento.daJson(
            jsonDecode(await f.readAsString()),
          );
        }
      } catch (e) {
        debugPrint('Preferenze di aggiornamento non leggibili: $e');
      }
    }
    return _corrente = p;
  }

  static Future<void> salva(PreferenzeAggiornamento p) async {
    _corrente = p;
    if (_soloMemoria) return;
    try {
      await (await _file()).writeAsString(jsonEncode(p.toJson()));
    } catch (e) {
      debugPrint('Preferenze di aggiornamento non salvate: $e');
    }
  }

  /// Solo per i test: preferenze in memoria, senza toccare il disco.
  static void provaImposta(PreferenzeAggiornamento? p) {
    _corrente = p;
    _soloMemoria = true;
  }
}

bool _stessoGiorno(DateTime a, DateTime b) {
  final x = a.toLocal();
  final y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// Controllo completo e silenzioso: niente se l'interruttore è spento o se
/// oggi si è scelto "Più tardi". Il file si scarica ogni volta: riusando la
/// risposta del giorno, una release uscita dopo il primo avvio non si vedeva.
Future<Aggiornamento?> controllaAggiornamento({
  ScaricaVersione scarica = scaricaVersionePubblica,
  Future<String> Function() versione = versioneInstallata,
  Future<PreferenzeAggiornamento> Function() leggi =
      ImpostazioniAggiornamento.leggi,
  DateTime Function() adesso = DateTime.now,
}) async {
  try {
    final p = await leggi();
    if (!p.attivo) return null;
    final rimandato = p.rimandatoIl;
    if (rimandato != null && _stessoGiorno(rimandato, adesso())) return null;
    final json = await scarica();
    if (json == null) return null;
    return aggiornamentoDaRisposta(json, await versione());
  } catch (_) {
    return null;
  }
}

/// "Più tardi": niente avviso fino a domani.
Future<void> rimandaAggiornamento({
  Future<PreferenzeAggiornamento> Function() leggi =
      ImpostazioniAggiornamento.leggi,
  Future<void> Function(PreferenzeAggiornamento) salva =
      ImpostazioniAggiornamento.salva,
  DateTime Function() adesso = DateTime.now,
}) async {
  try {
    await salva((await leggi()).copia(rimandatoIl: adesso()));
  } catch (e) {
    debugPrint('Rinvio dell\'aggiornamento non salvato: $e');
  }
}
