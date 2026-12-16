import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart';
import 'package:duckysaving/ui/budget/schermata_budget.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter/foundation.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const avviso = Key('avviso-consensi');

  for (final (nome, misura) in [
    ('finestra larga', const Size(1400, 900)),
    ('finestra stretta', const Size(400, 860)),
  ]) {
    testWidgets(
      'avviso dei consensi nel Budget, $nome',
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.android,
      }),
      (tester) async {
        tester.view.physicalSize = misura;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        segretiBanca = SegretiBanca(PortachiaviMemoria());
        final db = DatabaseDuckySaving(NativeDatabase.memory());
        addTearDown(() => tester.runAsync(db.close));
        late String conto;
        await tester.runAsync(() async {
          conto = await db.creaConto('Arancio', TipoConto.corrente);
        });
        final stato = StatoApp(db);
        addTearDown(stato.dispose);
        Future<void> attendi() async {
          for (var i = 0; i < 5; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        await tester.pumpWidget(
          AmbitoStato(
            stato: stato,
            child: const MaterialApp(
              locale: Locale('it'),
              localizationsDelegates: delegatiLocalizzazione,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: SchermataBudget()),
            ),
          ),
        );
        await attendi();
        expect(find.byKey(avviso), findsNothing);

        await tester.runAsync(
          () => db.salvaCollegamentoBanca(
            uid: 'h1',
            contoId: conto,
            banca: 'ING',
            descrizione: 'Conto Corrente Arancio',
            scadenzaConsenso: DateTime.now().subtract(const Duration(days: 1)),
          ),
        );
        await attendi();
        if (defaultTargetPlatform == TargetPlatform.android) {
          expect(find.byKey(avviso), findsNothing);
          return;
        }
        expect(find.text('Consenso scaduto: ING'), findsOneWidget);

        await tester.tap(find.text('Consenso scaduto: ING'));
        await attendi();
        if (misura.width > 1000) {
          expect(stato.sezione, Sezione.banche);
        } else {
          expect(find.byType(SchermataBanche), findsOneWidget);
          await tester.tap(find.byTooltip('Indietro'));
          await attendi();
        }

        await tester.tap(find.byTooltip('Nascondi fino al prossimo avvio'));
        await attendi();
        expect(find.byKey(avviso), findsNothing);
      },
    );
  }
}
