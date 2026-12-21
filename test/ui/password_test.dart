// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:typed_data';

import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/password.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget_test.dart' show archivioIn;

void main() {
  late Directory cartella;
  late ArchivioBudget archivio;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('duckysaving');
    archivio = archivioIn(cartella);
  });
  tearDown(() {
    try {
      cartella.deleteSync(recursive: true);
    } on FileSystemException {
      // ignorato
    }
  });

  /// Lascia finire il lavoro vero (Argon2id in un altro isolate).
  Future<void> attendi(WidgetTester tester, bool Function() finito) async {
    // Fino a 60 secondi: Argon2id (64 MiB) su una macchina lenta o carica.
    for (var i = 0; i < 1200 && !finito(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('all\'avvio un budget protetto chiede la password', (
    tester,
  ) async {
    final casa = (await tester.runAsync(() async {
      final casa = await archivio.crea('Casa');
      final db = archivio.apri(casa);
      await db.creaConto('Cassa', TipoConto.contanti);
      await archivio.proteggi(casa, db, 'password-giusta');
      await db.close();
      return casa;
    }))!;
    VoceBudget? aperto;
    Uint8List? chiave;
    DatabaseDuckySaving? db;
    await tester.pumpWidget(
      SbloccoAvvio(
        archivio: archivio,
        budget: casa,
        apri: (v, d, k) {
          aperto = v;
          db = d;
          chiave = k;
        },
      ),
    );
    await tester.pump();
    expect(find.text('Casa'), findsOneWidget);
    expect(find.text('Questo budget è protetto da password.'), findsOneWidget);
    // Si può aprire un altro budget senza password.
    expect(find.text('Il mio budget'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sbagliata');
    await tester.tap(find.text('Apri'));
    await attendi(
      tester,
      () => find.text('Password errata.').evaluate().isNotEmpty,
    );
    expect(find.text('Password errata.'), findsOneWidget);
    expect(aperto, isNull);

    await tester.tap(find.text('Password dimenticata?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('non si può recuperare'), findsOneWidget);
    await tester.tap(find.text('Ho capito'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'password-giusta');
    await tester.tap(find.text('Apri'));
    await attendi(tester, () => aperto != null);
    expect(aperto, casa);
    expect(chiave, hasLength(32));
    final conti = await tester.runAsync(
      () => db!.customSelect('SELECT nome FROM conti').get(),
    );
    expect(conti!.single.read<String>('nome'), 'Cassa');
    await tester.runAsync(() => db!.close());
  });

  testWidgets('la password nuova va ripetuta uguale', (tester) async {
    String? usata;
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => chiediPasswordNuova<bool>(
              context,
              titolo: 'Proteggi',
              spiegazione: 'Spiegazione',
              azione: 'Proteggi',
              conVecchia: false,
              esegui: (_, nuova) async {
                usata = nuova;
                return true;
              },
            ),
            child: const Text('via'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('via'));
    await tester.pumpAndSettle();
    final campi = find.byType(TextField);
    await tester.enterText(campi.at(0), 'corta');
    await tester.enterText(campi.at(1), 'corta');
    await tester.tap(find.widgetWithText(FilledButton, 'Proteggi'));
    await tester.pump();
    expect(find.text('Almeno 8 caratteri.'), findsOneWidget);
    await tester.enterText(campi.at(0), 'abbastanza-lunga');
    await tester.enterText(campi.at(1), 'abbastanza-lungA');
    await tester.tap(find.widgetWithText(FilledButton, 'Proteggi'));
    await tester.pump();
    expect(find.text('Le due password non coincidono.'), findsOneWidget);
    await tester.enterText(campi.at(1), 'abbastanza-lunga');
    await tester.tap(find.widgetWithText(FilledButton, 'Proteggi'));
    await tester.pumpAndSettle();
    expect(usata, 'abbastanza-lunga');
    expect(find.text('Spiegazione'), findsNothing);
  });
}
