// SPDX-License-Identifier: GPL-3.0-or-later
// Misura (non è un controllo di velocità): quanti byte passano su Dropbox per
// ogni modifica quando il registro è cresciuto per anni. Dropbox non sa
// aggiungere in coda, quindi chi scrive ricarica l'ultimo segmento intero; chi
// legge scarica solo la coda (DECISIONI.md, voce 78).
//
// Per vedere la tabella: `flutter test test/prestazioni/dropbox_registro_test.dart`
// (stampa a video). Il test fallisce se il costo di una modifica torna a
// crescere con la storia.
import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

import '../dati/dropbox_test.dart' show DropboxFinto;

/// Conta i byte di corpo caricati e scaricati.
class _Contatore {
  _Contatore(this.finto);
  final DropboxFinto finto;
  int su = 0;
  int giu = 0;
  int chiamate = 0;

  Future<RispostaHttp> invia(
    String metodo,
    Uri url,
    Map<String, String> testata,
    List<int> corpo,
  ) async {
    final r = await finto.invia(metodo, url, testata, corpo);
    chiamate++;
    if (url.path == '/2/files/upload') su += corpo.length;
    if (url.path == '/2/files/download') giu += r.corpo.length;
    return r;
  }

  void azzera() => su = giu = chiamate = 0;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('byte su Dropbox per modifica dopo N anni di registro', () async {
    final d = DropboxFinto();
    final cont = _Contatore(d);
    final c = ConnessioneDropbox(
      chiaveApp: 'k',
      tokenRinnovo: 'r1',
      invia: cont.invia,
    );
    // Un solo oggetto cartella per dispositivo, come nell'app (la cache delle
    // revisioni è per istanza).
    final cartellaA = CartellaDropbox(() async => c, '/DuckySaving');
    final cartellaB = CartellaDropbox(() async => c, '/DuckySaving');
    final a = DatabaseDuckySaving(NativeDatabase.memory());
    final b = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(a.close);
    addTearDown(b.close);
    final ra = RegistroSinc(a);
    final rb = RegistroSinc(b);
    final id = await caricaDatiEsempio(a);
    final conto = id.conti.values.first;
    final categorie = id.categorie.values.toList();
    final info = await ra.attiva('/DuckySaving');
    await ra.invia(cartellaA, nomeBudget: 'Misura');
    await rb.attiva('/DuckySaving', budgetId: info.budgetId);
    await rb.ricevi(cartellaB);

    // 5 movimenti al giorno: un uso diligente, con banca collegata.
    const perAnno = 5 * 365;
    var fatti = 0;
    Future<void> aggiungi(int n) async {
      await a.transaction(() async {
        for (var i = 0; i < n; i++, fatti++) {
          await a.aggiungiTransazione(
            contoId: conto,
            data: DateTime(2027, 1, 1).add(Duration(days: fatti ~/ 5)),
            importo: -1000 - fatti % 700,
            categoriaId: categorie[fatti % categorie.length],
            beneficiario: 'Negozio ${fatti % 40}',
            nota: fatti % 3 == 0 ? 'spesa della settimana' : null,
          );
        }
      });
    }

    final righe = <String>[];
    for (final anni in [0, 1, 2, 5, 10]) {
      final mancano = anni * perAnno - fatti;
      if (mancano > 0) {
        await aggiungi(mancano);
        await ra.invia(cartellaA, nomeBudget: 'Misura');
        await rb.ricevi(cartellaB);
      }
      // Il caso peggiore: l'ultimo segmento quasi pieno.
      for (final n in [1, 540]) {
        await aggiungi(n);
        await ra.invia(cartellaA, nomeBudget: 'Misura');
        await rb.ricevi(cartellaB);
      }
      // Una modifica sola, come nell'uso reale.
      cont.azzera();
      await aggiungi(1);
      await ra.invia(cartellaA, nomeBudget: 'Misura');
      final suA = cont.su;
      final giuA = cont.giu;
      cont.azzera();
      await rb.ricevi(cartellaB);
      final giuB = cont.giu;
      final registro = d.file.entries
          .where((e) => e.key.endsWith('.jsonl'))
          .map((e) => utf8.encode(e.value.testo).length)
          .fold(0, (x, y) => x + y);
      final riassunto = d.file.entries
          .where((e) => e.key.endsWith('.riassunto'))
          .map((e) => utf8.encode(e.value.testo).length)
          .fold(0, (x, y) => x + y);
      righe.add(
        '| $anni | $fatti | ${(registro / 1024).round()} | '
        '${(riassunto / 1024).round()} | ${(suA / 1024).round()} | '
        '${(giuA / 1024).round()} | ${(giuB / 1024).round()} |',
      );
      expect(suA, lessThan(ra.sogliaSegmento + 10 * 1024));
      if (anni >= 5) expect(giuB, lessThan(10 * 1024));
    }
    // ignore: avoid_print
    print(
      '\n| anni | movimenti | registro KB | riassunto KB | '
      'A carica KB/modifica | A scarica KB | B scarica KB/modifica |\n'
      '|---|---|---|---|---|---|---|\n${righe.join('\n')}\n',
    );
  }, timeout: const Timeout(Duration(minutes: 8)));
}
