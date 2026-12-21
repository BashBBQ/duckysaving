// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('chiusura');
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  /// File e database lavorano fuori dal tempo finto dei test: ogni loro
  /// passo ha bisogno di un giro.
  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Apre l'app con il budget sincronizzato in [cartella].
  Future<void> apri(WidgetTester tester, String cartella) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      await RegistroSinc(db).attiva(cartella);
    });
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await attendi(tester);
  }

  /// Smonta l'app, così i giri automatici si fermano.
  Future<void> smonta(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await attendi(tester);
  }

  /// La richiesta di chiusura della finestra, come la manda il sistema.
  Future<AppExitResponse? Function()> chiedi(WidgetTester tester) async {
    AppExitResponse? risposta;
    tester.binding.handleRequestAppExit().then((r) => risposta = r);
    await attendi(tester);
    return () => risposta;
  }

  /// Un percorso dentro un file: lì non si può scrivere.
  Future<String> impossibile(WidgetTester tester) async {
    final file = File('${tmp.path}/file');
    await tester.runAsync(() => file.writeAsString('x'));
    return '${file.path}/sinc';
  }

  const avviso = 'Modifiche non sincronizzate';

  testWidgets('se tutto va bene chiude senza avvisi', (tester) async {
    await apri(tester, tmp.path);
    final risposta = await chiedi(tester);
    expect(find.text(avviso), findsNothing);
    expect(risposta(), AppExitResponse.exit);
    await smonta(tester);
  });

  testWidgets('se la scrittura fallisce, «Annulla» lascia aperta l\'app', (
    tester,
  ) async {
    await apri(tester, await impossibile(tester));
    final risposta = await chiedi(tester);
    expect(find.text(avviso), findsOneWidget);
    expect(risposta(), isNull);
    await tester.tap(find.text('Annulla'));
    await attendi(tester);
    expect(risposta(), AppExitResponse.cancel);
    await smonta(tester);
  });

  testWidgets('se la scrittura fallisce si può chiudere comunque', (
    tester,
  ) async {
    await apri(tester, await impossibile(tester));
    final risposta = await chiedi(tester);
    await tester.tap(find.text('Chiudi comunque'));
    await attendi(tester);
    expect(risposta(), AppExitResponse.exit);
    await smonta(tester);
  });
}
