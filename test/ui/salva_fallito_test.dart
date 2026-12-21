// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/ui/ricorrenti/modulo_ricorrenza.dart';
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

  /// Salva dopo che la riga è sparita: messaggio e pulsante di nuovo attivo.
  Future<void> salvaFallito(WidgetTester tester, String testo) async {
    final tasto = find.widgetWithText(FilledButton, testo);
    await tester.ensureVisible(tasto);
    await tester.tap(tasto);
    await attendi(tester);
    expect(find.textContaining('Operazione non riuscita'), findsOneWidget);
    expect(tester.widget<FilledButton>(tasto).onPressed, isNotNull);
  }

  testWidgets('transazione cancellata mentre il modulo è aperto', (
    tester,
  ) async {
    final db = await apri(tester);
    final t = (await tester.runAsync(() async {
      final conto = await db.creaConto('Banca', TipoConto.corrente);
      final spesa = await db.creaCategoria(
        await db.creaGruppo('Casa'),
        'Spesa',
      );
      final id = await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 10),
        importo: -1000,
        categoriaId: spesa,
      );
      return (db.select(
        db.transazioni,
      )..where((t) => t.id.equals(id))).getSingle();
    }))!;
    await mostra(tester, db, ModuloTransazione(esistente: t));
    await tester.runAsync(() => db.eliminaTransazione(t.id));
    await attendi(tester);
    await salvaFallito(tester, 'Salva modifiche');
  });

  testWidgets('ricorrente cancellata mentre il modulo è aperto', (
    tester,
  ) async {
    final db = await apri(tester);
    final r = (await tester.runAsync(() async {
      final conto = await db.creaConto('Banca', TipoConto.corrente);
      final spesa = await db.creaCategoria(
        await db.creaGruppo('Casa'),
        'Spesa',
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 1000,
        categoriaId: spesa,
        contoId: conto,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2099),
      );
      return (await db.elencoRicorrenze()).single;
    }))!;
    await mostra(tester, db, ModuloRicorrenza(esistente: r));
    await tester.runAsync(() => db.eliminaRicorrenza(r.ricorrenza.id));
    await attendi(tester);
    await salvaFallito(tester, 'Salva ricorrente');
  });
}
