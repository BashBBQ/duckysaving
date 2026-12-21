// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/report/immagine_flusso.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('il nome del file toglie i caratteri vietati', () {
    expect(
      nomeFileImmagine('Il flusso delle uscite'),
      'Il flusso delle uscite.png',
    );
    expect(nomeFileImmagine('a/b:c'), 'a b c.png');
    expect(nomeFileImmagine('  '), 'Diagramma.png');
  });

  testWidgets('il pulsante crea un PNG e lo consegna', (tester) async {
    Uint8List? ricevuto;
    String? nome;
    final vecchia = consegnaImmagineFlusso;
    consegnaImmagineFlusso = (png, n, _) async {
      ricevuto = png;
      nome = n;
      return true;
    };
    addTearDown(() => consegnaImmagineFlusso = vecchia);

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DiagrammaConImmagine(
            titolo: 'Il flusso delle entrate',
            diagramma: SizedBox(height: 100, child: Placeholder()),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Salva immagine'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();

    expect(nome, 'Il flusso delle entrate.png');
    // Firma dei file PNG.
    expect(ricevuto!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
