// SPDX-License-Identifier: GPL-3.0-or-later
/// Lettura di un foglio Google dal suo link, senza accedere all'account:
/// si scarica l'esportazione `.xlsx` che Google offre per i fogli condivisi
/// con "Chiunque abbia il link" (o pubblicati sul web).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'tabella.dart';

/// Indirizzo da cui scaricare come `.xlsx` il foglio Google di [link], o
/// `null` se il link non è di un foglio Google.
///
/// Accetta il link copiato dalla barra del browser o da "Condividi"
/// (`…/spreadsheets/d/<id>/edit…`) e quello di "Pubblica sul web"
/// (`…/spreadsheets/d/e/<id>/pubhtml`).
Uri? linkEsportazioneGoogle(String link) {
  final testo = link.trim();
  final pubblicato = RegExp(
    r'docs\.google\.com/spreadsheets/d/e/([A-Za-z0-9_-]+)',
  ).firstMatch(testo);
  if (pubblicato != null) {
    return Uri.https(
      'docs.google.com',
      '/spreadsheets/d/e/${pubblicato.group(1)}/pub',
      {'output': 'xlsx'},
    );
  }
  final condiviso = RegExp(
    r'docs\.google\.com/spreadsheets/(?:u/\d+/)?d/([A-Za-z0-9_-]+)',
  ).firstMatch(testo);
  if (condiviso == null) return null;
  return Uri.https(
    'docs.google.com',
    '/spreadsheets/d/${condiviso.group(1)}/export',
    {'format': 'xlsx'},
  );
}

/// Oltre questa dimensione lo scaricamento si ferma: un foglio di budget
/// è molto più piccolo, e così un link sbagliato non riempie la memoria.
const dimensioneMassimaFoglio = 50 * 1024 * 1024;

/// Scarica [indirizzo] e ne dà lo stato e i byte; si ferma oltre
/// [dimensioneMassimaFoglio]. È la parte che usa la rete vera.
typedef ScaricaFoglio = Future<({int stato, Uint8List corpo})> Function(
  Uri indirizzo,
);

Future<({int stato, Uint8List corpo})> _scaricaReale(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    // Un solo limite per intestazioni e contenuto: una connessione che si
    // ferma a metà non deve tenere la schermata in attesa.
    return await () async {
      final richiesta = await client.getUrl(uri);
      final risposta = await richiesta.close();
      final byte = BytesBuilder(copy: false);
      await for (final pezzo in risposta) {
        byte.add(pezzo);
        if (byte.length > dimensioneMassimaFoglio) {
          throw FoglioNonValido((l) => l.impErrGoogleTroppoGrande);
        }
      }
      return (stato: risposta.statusCode, corpo: byte.takeBytes());
    }().timeout(const Duration(seconds: 120));
  } finally {
    client.close(force: true);
  }
}

/// Scarica il foglio Google di [link] come `.xlsx`. [scarica] sostituisce
/// la rete vera nei test.
///
/// Se il foglio non è condiviso con chi ha il link, Google risponde con la
/// pagina di accesso: lo si riconosce perché non è un file `.xlsx`.
Future<Uint8List> scaricaFoglioGoogle(
  String link, {
  ScaricaFoglio scarica = _scaricaReale,
}) async {
  final uri = linkEsportazioneGoogle(link);
  if (uri == null) {
    throw FoglioNonValido((l) => l.impErrLinkNonGoogle);
  }
  try {
    final risposta = await scarica(uri);
    final contenuto = risposta.corpo;
    if (risposta.stato == 200 && sembraXlsx(contenuto)) return contenuto;
    if (risposta.stato == 404) {
      throw FoglioNonValido((l) => l.impErrGoogleNonEsiste);
    }
    throw FoglioNonValido((l) => l.impErrGoogleNonDato);
  } on SocketException {
    throw FoglioNonValido((l) => l.impErrGoogleRete);
  } on TimeoutException {
    throw FoglioNonValido((l) => l.impErrGoogleRete);
  } on HttpException catch (e) {
    throw FoglioNonValido((l) => l.impErrScaricamento(e.message));
  }
}
