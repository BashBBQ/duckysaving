import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/aggiorna_banche.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter/foundation.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  test('testo dell\'aggiornamento', () {
    final alle940 = DateTime(2026, 12, 2, 9, 40);
    expect(
      testoAggiornato(l, alle940, 3),
      'Aggiornato alle 9:40, 3 nuovi movimenti',
    );
    expect(
      testoAggiornato(l, alle940, 1),
      'Aggiornato alle 9:40, 1 nuovo movimento',
    );
    expect(
      testoAggiornato(l, DateTime(2026, 12, 2, 18, 5), 0),
      'Aggiornato alle 18:05, nessun nuovo movimento',
    );
  });

  testWidgets(
    'il tasto c\'è solo sul desktop e con banche collegate',
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.windows,
      TargetPlatform.android,
    }),
    (tester) async {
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
            home: Scaffold(body: PulsanteAggiornaBanche()),
          ),
        ),
      );
      await attendi();
      expect(find.byKey(const Key('aggiorna-banche')), findsNothing);

      await tester.runAsync(
        () => db.salvaCollegamentoBanca(
          uid: 'h1',
          contoId: conto,
          banca: 'ING',
          descrizione: 'Conto Corrente Arancio',
          scadenzaConsenso: DateTime.now().add(const Duration(days: 30)),
        ),
      );
      await attendi();
      expect(
        find.byKey(const Key('aggiorna-banche')),
        defaultTargetPlatform == TargetPlatform.android
            ? findsNothing
            : findsOneWidget,
      );
    },
  );

  for (final largo in [true, false]) {
    testWidgets(
      largo
          ? 'apriBanche su finestra larga: sezione della barra laterale'
          : 'apriBanche su finestra stretta: schermata con freccia indietro',
      (tester) async {
        segretiBanca = SegretiBanca(PortachiaviMemoria());
        final db = DatabaseDuckySaving(NativeDatabase.memory());
        addTearDown(() => tester.runAsync(db.close));
        final stato = StatoApp(db);
        addTearDown(stato.dispose);
        tester.view.physicalSize = largo
            ? const Size(1200, 800)
            : const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          AmbitoStato(
            stato: stato,
            child: MaterialApp(
              locale: Locale('it'),
              localizationsDelegates: delegatiLocalizzazione,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => apriBanche(context),
                  child: const Text('apri'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('apri'));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        if (largo) {
          expect(stato.sezione, Sezione.banche);
          expect(find.byType(SchermataBanche), findsNothing);
        } else {
          expect(find.byType(SchermataBanche), findsOneWidget);
          expect(find.byType(BackButton), findsOneWidget);
        }
      },
    );
  }
}
