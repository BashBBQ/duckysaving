// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';

import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/ui/sincronizzazione/sfoglia_dropbox.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _budget = '0f8fad5b-d9cb-469f-a165-70867728950e_casa';

void main() {
  String? scelta;
  var chiusa = false;
  var rete = true;

  setUp(() {
    scelta = null;
    chiusa = false;
    rete = true;
    const albero = {
      '': ['Foto', 'DuckySaving'],
      '/Foto': <String>[],
      '/DuckySaving': [_budget],
    };
    DropboxSalvato.provaImposta(
      ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r',
        invia: (metodo, url, testata, corpo) async {
          if (!rete) {
            throw ErroreDropbox(
              'Dropbox non è raggiungibile: controlla la rete.',
            );
          }
          if (url.path == '/oauth2/token') {
            return RispostaHttp(
              200,
              utf8.encode('{"access_token":"a","expires_in":14400}'),
            );
          }
          final percorso = (jsonDecode(utf8.decode(corpo)) as Map)['path'];
          return RispostaHttp(
            200,
            utf8.encode(
              jsonEncode({
                'entries': [
                  for (final n in albero[percorso]!)
                    {'.tag': 'folder', 'name': n},
                  {'.tag': 'file', 'name': 'appunti.txt'},
                ],
                'has_more': false,
              }),
            ),
          );
        },
      ),
    );
  });

  tearDown(() => DropboxSalvato.provaImposta(null));

  Future<void> apri(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              scelta = await sfogliaDropbox(context);
              chiusa = true;
            },
            child: const Text('apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
  }

  FilledButton scegli(WidgetTester tester) => tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, 'Scegli questa cartella'),
  );

  testWidgets('si sfoglia, si evidenziano i budget e si sceglie', (
    tester,
  ) async {
    await apri(tester);
    expect(find.text('appunti.txt'), findsNothing);
    expect(find.text('Contiene budget condivisi'), findsOneWidget);
    expect(find.byIcon(Icons.folder_special), findsOneWidget);
    // L'inizio di Dropbox non si può scegliere.
    expect(scegli(tester).onPressed, isNull);

    await tester.tap(find.text('DuckySaving'));
    await tester.pumpAndSettle();
    expect(find.text('Dropbox/DuckySaving'), findsOneWidget);
    expect(find.text('Contiene 1 budget condiviso'), findsOneWidget);
    expect(find.text(_budget), findsNothing);
    await tester.tap(find.text('Scegli questa cartella'));
    await tester.pumpAndSettle();
    expect(scelta, '/DuckySaving');
  });

  testWidgets('indietro risale di una cartella, poi chiude', (tester) async {
    await apri(tester);
    await tester.tap(find.text('Foto'));
    await tester.pumpAndSettle();
    expect(find.text('Nessuna sottocartella.'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('DuckySaving'), findsOneWidget);
    expect(chiusa, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(chiusa, isTrue);
    expect(scelta, isNull);
  });

  testWidgets('senza rete: messaggio e Riprova', (tester) async {
    rete = false;
    await apri(tester);
    expect(
      find.text('Dropbox non è raggiungibile: controlla la rete.'),
      findsOneWidget,
    );
    expect(scegli(tester).onPressed, isNull);

    rete = true;
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(find.text('DuckySaving'), findsOneWidget);
  });

  testWidgets('senza collegamento a Dropbox lo dice', (tester) async {
    DropboxSalvato.provaImposta(null);
    await apri(tester);
    expect(find.textContaining('Dropbox non è collegato'), findsOneWidget);
  });
}
