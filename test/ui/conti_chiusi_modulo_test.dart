// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/modulo_transazione.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> attendi(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<DatabaseDuckySaving> apri(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    return db;
  }

  Future<void> mostra(
    WidgetTester tester,
    DatabaseDuckySaving db,
    Widget modulo,
  ) async {
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: modulo,
        ),
      ),
    );
    await attendi(tester);
  }

  testWidgets(
    'modifica: il menu dei conti non mostra i conti chiusi estranei',
    (tester) async {
      final db = await apri(tester);
      final t = (await tester.runAsync(() async {
        await db.creaConto('Aperto', TipoConto.corrente);
        final usato = await db.creaConto(
          'Chiuso usato',
          TipoConto.corrente,
          chiuso: true,
        );
        await db.creaConto('Chiuso altro', TipoConto.corrente, chiuso: true);
        final id = await db.aggiungiTransazione(
          contoId: usato,
          data: DateTime(2026, 11, 10),
          importo: -1000,
        );
        return (db.select(
          db.transazioni,
        )..where((t) => t.id.equals(id))).getSingle();
      }))!;
      await mostra(tester, db, ModuloTransazione(esistente: t));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Chiuso usato'), findsWidgets);
      expect(find.text('Aperto'), findsWidgets);
      expect(find.text('Chiuso altro'), findsNothing);
    },
  );
}
