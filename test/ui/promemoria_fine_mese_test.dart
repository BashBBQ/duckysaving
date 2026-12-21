// SPDX-License-Identifier: GPL-3.0-or-later
// Il promemoria degli ultimi giorni del mese nel Budget.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/budget/promemoria_fine_mese.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const novembre = Mese(2026, 11);
final l = lookupAppLocalizations(const Locale('it'));

void main() {
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('gli ultimi 5 giorni, solo del mese di oggi', () {
    expect(ultimiGiorniDelMese(novembre, DateTime(2026, 11, 25)), isFalse);
    expect(ultimiGiorniDelMese(novembre, DateTime(2026, 11, 26)), isTrue);
    expect(ultimiGiorniDelMese(novembre, DateTime(2026, 11, 30)), isTrue);
    expect(ultimiGiorniDelMese(novembre, DateTime(2026, 12, 30)), isFalse);
    expect(
      ultimiGiorniDelMese(const Mese(2027, 2), DateTime(2027, 2, 24)),
      isTrue,
    );
  });

  test('il testo, secondo cosa c\'è da sistemare', () {
    expect(testoPromemoria(l, daAssegnare: 0, inNegativo: 0), isNull);
    expect(testoPromemoria(l, daAssegnare: -500, inNegativo: 0), isNull);
    expect(
      testoPromemoria(l, daAssegnare: 1250, inNegativo: 0),
      'Fine mese: ti restano 12,50 € da assegnare',
    );
    expect(
      testoPromemoria(l, daAssegnare: 0, inNegativo: 1),
      'Fine mese: 1 categoria in negativo',
    );
    expect(
      testoPromemoria(l, daAssegnare: 100, inNegativo: 3),
      'Fine mese: ti restano 1,00 € da assegnare e 3 categorie in negativo',
    );
  });

  test('la chiusura si ricorda per budget e per mese', () async {
    final cartella = await Directory.systemTemp.createTemp('promemoria');
    addTearDown(() => cartella.delete(recursive: true));
    ArchivioBudget archivio() => ArchivioBudget(
      cartella,
      apriDatabase: (_, _) => DatabaseDuckySaving(NativeDatabase.memory()),
    );
    final voce = await archivio().daAprire();
    expect(archivio().promemoriaChiuso(voce), isNull);
    archivio().chiudiPromemoria(voce, novembre.chiave);
    expect(archivio().promemoriaChiuso(voce), novembre.chiave);
  });

  testWidgets('compare e si chiude', (tester) async {
    final stato = StatoApp(db, mese: novembre);
    addTearDown(stato.dispose);
    final riepilogo = RiepilogoBudget(
      mese: novembre,
      voci: const [],
      daAssegnare: 1250,
    );
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: temaDuckySaving(),
          home: Scaffold(
            body: PromemoriaFineMese(
              riepilogo: riepilogo,
              oggi: DateTime(2026, 11, 28),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('da assegnare'), findsOneWidget);
    await tester.tap(find.byTooltip('Chiudi per questo mese'));
    await tester.pump();
    expect(find.textContaining('da assegnare'), findsNothing);
  });
}
