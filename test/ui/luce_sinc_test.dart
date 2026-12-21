// SPDX-License-Identifier: GPL-3.0-or-later
// La luce di sincronizzazione accanto al nome del budget.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/ui/sincronizzazione/luce_sinc.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;
  late StatoApp stato;
  late Directory cartella;

  setUp(() {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    stato = StatoApp(db);
    cartella = Directory.systemTemp.createTempSync('luce');
  });
  tearDown(() async {
    stato.dispose();
    await db.close();
    cartella.deleteSync(recursive: true);
  });

  Future<void> mostra(WidgetTester tester, String? percorso) async {
    await tester.runAsync(() async {
      if (percorso != null) await RegistroSinc(db).attiva(percorso);
      await stato.avviaSinc();
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: temaDuckySaving(),
          home: const Scaffold(body: LuceSincronizzazione()),
        ),
      ),
    );
    // I timer dei giri automatici non devono restare accesi.
    addTearDown(() => tester.runAsync(stato.fermaSinc));
  }

  testWidgets('budget non condiviso: nessuna luce', (tester) async {
    await mostra(tester, null);
    expect(find.byType(Tooltip), findsNothing);
  });

  testWidgets('aggiornato: verde', (tester) async {
    await mostra(tester, cartella.path);
    expect(find.byTooltip('Sincronizzazione: aggiornato'), findsOneWidget);
  });

  testWidgets('errore: rossa, e il tocco apre Sincronizzazione', (
    tester,
  ) async {
    // Una cartella «dentro» un file non si può creare, nemmeno da root o su
    // Windows (a differenza di un percorso come «/non/usata»).
    final file = File('${cartella.path}${Platform.pathSeparator}file')
      ..writeAsStringSync('x');
    await mostra(tester, '${file.path}${Platform.pathSeparator}sotto');
    final luce = find.byTooltip('Sincronizzazione: errore');
    expect(luce, findsOneWidget);
    await tester.tap(luce);
    expect(stato.sezione, Sezione.sincronizzazione);
  });

  test('una modifica non ancora scritta resta in attesa', () async {
    await RegistroSinc(db).attiva(cartella.path);
    final sinc = Sincronizzatore(
      db,
      cartella: CartellaLocale(cartella.path),
      attesaDopoModifica: const Duration(hours: 1),
    );
    expect(luceDi(sinc.stato), LuceSinc.inAttesa); // nessun giro ancora
    await sinc.avvia();
    expect(luceDi(sinc.stato), LuceSinc.aggiornato);
    await db.creaGruppo('Casa');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(luceDi(sinc.stato), LuceSinc.inAttesa);
    await sinc.sincronizza();
    expect(luceDi(sinc.stato), LuceSinc.aggiornato);
    await sinc.chiudi();
  });
}
