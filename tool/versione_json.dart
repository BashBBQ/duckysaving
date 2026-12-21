// SPDX-License-Identifier: GPL-3.0-or-later
// Prepara (e con --pubblica carica) il file pubblico versione.json che l'app
// legge per sapere se c'è una versione nuova (DECISIONI.md, voce 30).
//
//   dart run tool/versione_json.dart --note "Correzioni varie"
//   dart run tool/versione_json.dart --note "Correzioni varie" --pubblica
//
// Opzioni: --versione X (predefinita: quella di pubspec.yaml),
// --pagina URL (predefinita: la release pubblica duckysaving-vX in
// BashBBQ/bashbbq.github.io, dove stanno zip e APK; vedi docs/RELEASE.md).
// Il file si scrive in build/dist/versione.json; --pubblica lo carica con
// `gh` in BashBBQ/bashbbq.github.io, duckysaving/versione.json.
import 'dart:convert';
import 'dart:io';

const _repoPagine = 'BashBBQ/bashbbq.github.io';
const _percorso = 'duckysaving/versione.json';

String? _opzione(List<String> args, String nome) {
  final i = args.indexOf(nome);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

Future<void> main(List<String> args) async {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final daPubspec = RegExp(
    r'^version:\s*([0-9.]+)',
    multiLine: true,
  ).firstMatch(pubspec)?.group(1);
  final versione = _opzione(args, '--versione') ?? daPubspec;
  if (versione == null) {
    stderr.writeln('Versione non trovata in pubspec.yaml.');
    exit(1);
  }
  final pagina =
      _opzione(args, '--pagina') ??
      'https://github.com/BashBBQ/bashbbq.github.io/releases/tag/duckysaving-v$versione';
  final contenuto =
      '${const JsonEncoder.withIndent('  ').convert({'versione': versione, 'pagina': pagina, 'note': _opzione(args, '--note') ?? ''})}\n';
  final file = File('build/dist/versione.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(contenuto);
  stdout.write(contenuto);
  stdout.writeln('Scritto ${file.path}');
  if (!args.contains('--pubblica')) return;

  // Se il file esiste già serve il suo sha per sostituirlo.
  final esistente = await Process.run('gh', [
    'api',
    'repos/$_repoPagine/contents/$_percorso',
    '--jq',
    '.sha',
  ], runInShell: true);
  final sha = esistente.exitCode == 0
      ? (esistente.stdout as String).trim()
      : '';
  final corpo = File('build/dist/versione_richiesta.json')
    ..writeAsStringSync(
      jsonEncode({
        'message': 'DuckySaving: versione $versione',
        'content': base64Encode(utf8.encode(contenuto)),
        if (sha.isNotEmpty) 'sha': sha,
      }),
    );
  final r = await Process.run('gh', [
    'api',
    '-X',
    'PUT',
    'repos/$_repoPagine/contents/$_percorso',
    '--input',
    corpo.path,
    '--silent',
  ], runInShell: true);
  corpo.deleteSync();
  if (r.exitCode != 0) {
    stderr.writeln('Caricamento non riuscito: ${r.stderr}');
    exit(1);
  }
  stdout.writeln(
    'Pubblicato: https://bashbbq.github.io/$_percorso '
    '(GitHub Pages lo aggiorna in un paio di minuti).',
  );
}
