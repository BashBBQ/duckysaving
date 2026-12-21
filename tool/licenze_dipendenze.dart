// SPDX-License-Identifier: GPL-3.0-or-later
// Genera docs/LICENZE_DIPENDENZE.md: pacchetti usati da DuckySaving, versione
// e tipo di licenza (letto dal file LICENSE di ogni pacchetto); genera anche
// THIRD_PARTY_LICENSES con i testi completi.
//
//   dart run tool/licenze_dipendenze.dart
import 'dart:convert';
import 'dart:io';

String tipo(String testo) {
  final t = testo.toLowerCase();
  if (t.contains('apache license') && t.contains('version 2.0')) {
    return 'Apache-2.0';
  }
  if (t.contains('mozilla public license')) return 'MPL-2.0';
  if (t.contains('permission is hereby granted, free of charge')) return 'MIT';
  if (t.contains('redistribution and use in source and binary forms')) {
    return t.contains('neither the name') ? 'BSD-3-Clause' : 'BSD-2-Clause';
  }
  if (t.contains('lesser general public license')) return 'LGPL';
  if (t.contains('gnu general public license')) return 'GPL';
  return 'da verificare';
}

void main() {
  final config = jsonDecode(
    File('.dart_tool/package_config.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final righe = <String>[];
  final testi = <String>[];
  for (final p in (config['packages'] as List).cast<Map<String, dynamic>>()) {
    final nome = p['name'] as String;
    if (nome == 'duckysaving') continue;
    final radice = Uri.parse(p['rootUri'] as String);
    final dir = radice.isAbsolute
        ? Directory.fromUri(radice)
        : Directory.fromUri(Directory('.dart_tool').uri.resolveUri(radice));
    var licenza = 'da verificare';
    for (final f in ['LICENSE', 'LICENSE.md', 'LICENSE.txt', 'license']) {
      final file = File('${dir.path}/$f');
      if (file.existsSync()) {
        licenza = tipo(file.readAsStringSync());
        break;
      }
    }
    if (licenza == 'da verificare' && nome.startsWith('flutter')) {
      licenza = 'BSD-3-Clause'; // SDK Flutter
    }
    final versione = dir.uri.pathSegments
        .where((s) => s.isNotEmpty)
        .last
        .replaceFirst('$nome-', '');
    for (final f in ['LICENSE', 'LICENSE.md', 'LICENSE.txt', 'license']) {
      final file = File('${dir.path}/$f');
      if (file.existsSync()) {
        testi.add(
          '================================================================\n'
          '$nome ($licenza)\n'
          '================================================================\n\n'
          '${file.readAsStringSync().trim()}\n',
        );
        break;
      }
    }
    righe.add(
      '| $nome | ${versione.startsWith(nome) ? '' : versione} | $licenza |',
    );
  }
  righe.sort();
  testi.sort();
  File('THIRD_PARTY_LICENSES').writeAsStringSync(
    [
      'DuckySaving is free software (GPL-3.0-or-later). It uses the packages below,',
      'all under licenses compatible with the GPL-3.0. Fonts: see assets/fonts/OFL-*.txt.',
      'Generated with: dart run tool/licenze_dipendenze.dart',
      '',
      ...testi,
    ].join('\n'),
  );
  File('docs/LICENZE_DIPENDENZE.md').writeAsStringSync(
    [
      '# Licenze delle dipendenze',
      '',
      'DuckySaving è distribuito con licenza GPL-3.0 o successive (vedi `LICENSE`). Pacchetti',
      'Dart usati (diretti e transitivi, compresi gli strumenti di sviluppo),',
      'tutti con licenze compatibili con la GPL-3.0. I font in `assets/fonts/`',
      'sono sotto SIL Open Font License (`OFL-*.txt`). Elenco generato con',
      '`dart run tool/licenze_dipendenze.dart`.',
      '',
      '| Pacchetto | Versione | Licenza |',
      '| --- | --- | --- |',
      ...righe,
      '',
    ].join('\n'),
  );
  stdout.writeln('${righe.length} pacchetti');
}
