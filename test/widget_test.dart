// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/ui/sincronizzazione/schermata_sincronizzazione.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/budget/schermata_budget.dart';
import 'package:duckysaving/ui/guscio.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const desktop = Size(1280, 900);
const telefono = Size(390, 844);

// Con il riquadro di Da assegnare sempre visibile la pagina è più lunga.
const desktopAlto = Size(1280, 1200);

/// Tutto il registro in una schermata: le liste pigre costruiscono solo le righe
/// visibili.
const desktopRegistro = Size(1280, 8000);

void main() {
  late DatabaseDuckySaving db;

  setUp(() {
    db = DatabaseDuckySaving(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<void> avvia(
    WidgetTester tester,
    Size dimensione, {
    bool esempio = true,
  }) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (esempio) await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await _attendi(tester);
  }

  testWidgets('al primo avvio si possono caricare i dati di esempio', (
    tester,
  ) async {
    await avvia(tester, desktop, esempio: false);
    expect(find.text('Benvenuto in DuckySaving'), findsOneWidget);

    await tester.tap(find.text('Prova con i dati di esempio'));
    await _attendi(tester);
    expect(find.text('Novembre 2026'), findsOneWidget);
    expect(find.text('140,00 €'), findsWidgets);
  });

  testWidgets('al primo avvio si può partire da zero', (tester) async {
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text('Inizia da zero'));
    await _attendi(tester);
    expect(find.text('Spesa alimentare'), findsOneWidget);
    expect(find.text('0,00 €'), findsWidgets);
  });

  testWidgets('la sezione Sincronizzazione propone di scegliere la cartella', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Sincronizzazione'));
    await _attendi(tester);
    expect(find.text('Sincronizza "questo budget"'), findsOneWidget);
    expect(find.textContaining('Dropbox/DuckySaving'), findsOneWidget);
  });

  testWidgets('su Android Dropbox collegato: si sincronizza una cartella', (
    tester,
  ) async {
    forzaDropbox = true;
    addTearDown(() => forzaDropbox = null);
    DropboxSalvato.provaImposta(
      ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r',
        invia: (metodo, url, testata, corpo) async {
          if (url.path == '/oauth2/token') {
            return RispostaHttp(
              200,
              utf8.encode('{"access_token":"a","expires_in":14400}'),
            );
          }
          return RispostaHttp(
            409,
            utf8.encode('{"error_summary":"path/not_found/"}'),
          );
        },
      ),
    );
    addTearDown(() => DropboxSalvato.provaImposta(null));
    await avvia(tester, telefono);
    await tester.tap(find.text('Altro'));
    await _attendi(tester);
    await tester.tap(find.text('Sincronizzazione'));
    await _attendi(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'DuckySaving');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.tap(find.textContaining('Sincronizza "'));
    await _attendi(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Dropbox: /DuckySaving'), findsOneWidget);
  });

  testWidgets('la finestra della cartella di Dropbox si chiude senza errori', (
    tester,
  ) async {
    String? scelta;
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => scelta = await showDialog<String>(
              context: context,
              builder: (_) => const DialogoCartellaDropbox(),
            ),
            child: const Text('apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerca'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(scelta, 'DuckySaving');
  });

  testWidgets('budget su desktop come nel mockup', (tester) async {
    await avvia(tester, desktop);
    expect(find.text('DuckySaving'), findsOneWidget);
    expect(find.text('Novembre 2026'), findsOneWidget);
    expect(find.text('Da assegnare'), findsWidgets);
    expect(find.text('140,00 €'), findsWidgets);
    expect(find.textContaining('2.115,00 €', findRichText: true), findsWidgets);
    // Anche la riga TOTALE mostra speso e disponibile del mese.
    expect(find.textContaining('1.446,03 €', findRichText: true), findsWidgets);
    expect(find.textContaining('8.438,97 €', findRichText: true), findsWidgets);
    expect(find.byKey(const ValueKey('riga-totale')), findsOneWidget);
    expect(find.text('−14,50 €'), findsOneWidget);
    expect(
      find.text('1.350 di 2.400 € entro giugno · 150\u00A0€\u00A0al\u00A0mese'),
      findsOneWidget,
    );
    expect(find.text('6.200 di 9.000 €'), findsOneWidget);
    // Barra laterale: conti e totale.
    expect(find.text('−312,40 €'), findsWidgets);
    expect(find.text('8.578,97 €'), findsOneWidget);
    // Totali dei gruppi.
    expect(find.text('8.215,00 €'), findsOneWidget);
  });

  testWidgets('si cambia mese con le frecce', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.bySemanticsLabel('Mese successivo'));
    await _attendi(tester);
    expect(find.text('Dicembre 2026'), findsOneWidget);
    // A dicembre lo sforamento di Trasporti è stato tolto da Da assegnare.
    expect(find.text('125,50 €'), findsWidgets);
  });

  testWidgets('assegnare dal pulsante Assegna', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.widgetWithText(FilledButton, 'Assegna'));
    await _attendi(tester);
    // Proposta: tutto il "Da assegnare" alla prima categoria (Affitto).
    await tester.tap(find.widgetWithText(FilledButton, 'Assegna').last);
    await _attendi(tester);
    expect(find.text('0,00 €'), findsWidgets);
    final b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.daAssegnare, 0);
  });

  testWidgets('Invio nell\'Assegnato: prima calcola, poi salva', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    final campo = find.byKey(const Key('assegnato'));
    await tester.enterText(campo, '100 + 100');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    // Primo Invio: il calcolo, il dialogo resta aperto.
    expect(find.byKey(const Key('assegnato')), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: campo, matching: find.byType(EditableText)),
          )
          .controller
          .text,
      '200,00',
    );
    // Secondo Invio: salva e chiude.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.byKey(const Key('assegnato')), findsNothing);
    final trasporti = (await tester.runAsync(() => db.categorieOrdinate()))!
        .firstWhere((e) => e.$2.nome == 'Trasporti')
        .$2
        .id;
    var b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.voce(trasporti)!.assegnato, 20000);

    // «-50» sottrae: Invio calcola e un secondo Invio salva.
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.enterText(campo, '-250');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    // Un risultato negativo non viene sottratto di nuovo.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.voce(trasporti)!.assegnato, -5000);

    // Riaperta e salvata senza modifiche, la cifra negativa resta.
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.tap(find.text('Salva'));
    await _attendi(tester);
    b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.voce(trasporti)!.assegnato, -5000);

    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.enterText(campo, '+250');
    await tester.tap(find.text('Salva'));
    await _attendi(tester);

    // «+50» parte dall'assegnato; senza calcoli Invio salva subito.
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.enterText(campo, '+50');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: campo, matching: find.byType(EditableText)),
          )
          .controller
          .text,
      '250,00',
    );
    await tester.enterText(campo, '30');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.byKey(const Key('assegnato')), findsNothing);
    b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.voce(trasporti)!.assegnato, 3000);
  });

  testWidgets('impostare lo sforamento di una categoria', (tester) async {
    await avvia(tester, desktop);
    final freccia = find.byKey(const Key('freccia-sforamento-disponibile'));
    final primaDi = freccia.evaluate().length;
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.tap(
      find.text('Sottrai dal disponibile della categoria del mese successivo'),
    );
    await tester.pump();
    await tester.tap(find.text('Salva'));
    await _attendi(tester);

    final dicembre = await tester.runAsync(
      () => db.budgetDelMese(meseEsempio.successivo),
    );
    expect(dicembre!.daAssegnare, 14000);
    // La freccia compare anche accanto al Disponibile.
    expect(freccia.evaluate().length, primaDi + 1);
  });

  testWidgets('registro del conto su desktop, con ricerca', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Conto corrente'));
    await _attendi(tester);

    expect(find.textContaining('2.806,37 €', findRichText: true), findsWidgets);
    expect(find.text('Proprietario'), findsOneWidget);
    expect(find.text('Trasferimento a Contanti'), findsOneWidget);
    expect(find.text('Stipendio'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'super');
    await tester.pump();
    expect(find.text('Supermercato'), findsOneWidget);
    expect(find.text('Proprietario'), findsNothing);

    // Anche per importo: l'affitto di 750,00 €.
    await tester.enterText(find.byType(TextField), '750');
    await tester.pump();
    expect(find.text('Proprietario'), findsOneWidget);
    expect(find.text('Supermercato'), findsNothing);
  });

  testWidgets('nuova uscita dal registro', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    await tester.enterText(find.byKey(const Key('importo')), '5,00');
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Edicola');
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Ristoranti e bar').last);
    await _attendi(tester);
    expect(
      find.textContaining('): 33,00 € · dopo questa spesa 28,00 €'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Salva transazione'));
    await tester.tap(find.text('Salva transazione'));
    await _attendi(tester);
    expect(find.text('Edicola'), findsOneWidget);
    expect(find.text('80,00 €'), findsWidgets);
  });

  testWidgets('Invio nell\'importo di una spesa: prima calcola, poi salva', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    await tester.enterText(find.byKey(const Key('beneficiario')), 'Edicola');
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Ristoranti e bar').last);
    await _attendi(tester);
    // Invio nella nota non salva.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nota (facoltativa)'),
      'giornale',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.text('Salva transazione'), findsOneWidget);

    final campo = find.byKey(const Key('importo'));
    await tester.enterText(campo, '2 + 3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    // Primo Invio: il calcolo, il modulo resta aperto.
    expect(campo, findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: campo, matching: find.byType(EditableText)),
          )
          .controller
          .text,
      '5,00',
    );
    expect(
      find.textContaining('): 33,00 € · dopo questa spesa 28,00 €'),
      findsOneWidget,
    );
    // Secondo Invio: salva e chiude.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.byKey(const Key('importo')), findsNothing);
    expect(find.text('Edicola'), findsOneWidget);
    expect(find.text('80,00 €'), findsWidgets);
  });

  testWidgets('Invio nella nota: il secondo Invio salva la transazione', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    await tester.enterText(find.byKey(const Key('importo')), '4');
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Chiosco');
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Ristoranti e bar').last);
    await _attendi(tester);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nota (facoltativa)'),
      'caffè',
    );
    // Primo Invio: conferma la nota, il modulo resta aperto.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.text('Salva transazione'), findsOneWidget);
    // Secondo Invio, senza modifiche: salva e chiude.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _attendi(tester);
    expect(find.text('Salva transazione'), findsNothing);
    expect(find.text('Chiosco'), findsOneWidget);
  });

  testWidgets('entrata da assegnare il mese prossimo', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    await tester.tap(find.text('Entrata'));
    await _attendi(tester);
    await tester.enterText(find.byKey(const Key('importo')), '100,00');
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Bonus');
    final oggi = Mese.di(DateTime.now());
    expect(find.text('Da assegnare: questo mese'), findsOneWidget);
    expect(find.text('Conta nel Budget di ${oggi.nome}'), findsOneWidget);
    await tester.tap(find.text('Da assegnare: questo mese'));
    await _attendi(tester);
    await tester.tap(find.text('Da assegnare: mese prossimo').last);
    await _attendi(tester);
    expect(
      find.text('Conta nel Budget di ${oggi.successivo.nome}'),
      findsOneWidget,
    );

    await tester.tap(find.text('Salva transazione'));
    await _attendi(tester);
    expect(find.text('Bonus'), findsOneWidget);
    expect(find.text('Da assegnare: mese prossimo'), findsOneWidget);
    final salvata = await tester.runAsync(
      () => (db.select(
        db.transazioni,
      )..where((t) => t.beneficiario.equals('Bonus'))).getSingle(),
    );
    expect(salvata!.meseSuccessivo, isTrue);
    expect(salvata.categoriaId, isNull);

    // Riaperta, la scelta resta.
    await tester.tap(find.text('Bonus'));
    await _attendi(tester);
    expect(
      find.descendant(
        of: find.byType(Form),
        matching: find.text('Da assegnare: mese prossimo'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Annulla'));
    await _attendi(tester);
  });

  testWidgets('promemoria senza importo, poi completato modificandolo', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    // Né importo né categoria: si salva lo stesso, come promemoria.
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Parcheggio');
    await tester.ensureVisible(find.text('Salva transazione'));
    await tester.pump();
    await tester.tap(find.text('Salva transazione'));
    await _attendi(tester);
    expect(find.text('Parcheggio'), findsOneWidget);
    expect(find.text('Senza importo'), findsOneWidget);
    expect(find.textContaining('85,00 €', findRichText: true), findsWidgets);

    // Toccando la riga si apre la modifica.
    await tester.tap(find.text('Parcheggio'));
    await _attendi(tester);
    expect(find.text('Modifica transazione'), findsOneWidget);
    expect(find.text('Ripeti'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('importo')), '3,00');
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Trasporti').last);
    await _attendi(tester);
    await tester.ensureVisible(find.text('Salva modifiche'));
    await tester.tap(find.text('Salva modifiche'));
    await _attendi(tester);
    expect(find.text('Senza importo'), findsNothing);
    expect(find.text('3,00 €'), findsOneWidget);
    expect(find.textContaining('82,00 €', findRichText: true), findsWidgets);
  });

  testWidgets('nuova transazione ricorrente su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Ricorrenti'));
    await _attendi(tester);
    expect(find.text('Transazioni ricorrenti'), findsOneWidget);
    expect(
      find.textContaining('Nessuna transazione ricorrente'),
      findsOneWidget,
    );

    await tester.tap(find.text('Nuova ricorrente'));
    await _attendi(tester);
    await tester.tap(find.text('Uscita'));
    await _attendi(tester);
    await tester.enterText(
      find.byKey(const Key('importo-ricorrenza')),
      '12,99',
    );
    await tester.enterText(
      find.byKey(const Key('beneficiario-ricorrenza')),
      'Streaming',
    );
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Abbonamenti').last);
    await _attendi(tester);
    final modulo = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('Ogni mese'),
      100,
      scrollable: modulo,
    );
    await tester.tap(find.text('Ogni mese'));
    await _attendi(tester);
    await tester.tap(find.text('Ogni anno').last);
    await _attendi(tester);

    await tester.scrollUntilVisible(
      find.text('Salva ricorrente'),
      100,
      scrollable: modulo,
    );
    await tester.tap(find.text('Salva ricorrente'));
    await _attendi(tester);
    expect(find.text('Streaming'), findsOneWidget);
    expect(find.text('−12,99 €'), findsOneWidget);
    expect(
      find.textContaining(
        'Ogni anno · Conto corrente · Abbonamenti · prossima',
      ),
      findsOneWidget,
    );
  });

  testWidgets('categoria con ricorrenti attive: avviso, elenco e pausa', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      final affitto = (await db.categorieOrdinate())
          .firstWhere((e) => e.$2.nome == 'Affitto')
          .$2
          .id;
      for (final (b, importo, f) in [
        ('Assicurazione casa', 12000, Frequenza.annuale),
        ('Condominio', 5000, Frequenza.mensile),
      ]) {
        await db.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: importo,
          contoId: conto,
          beneficiario: b,
          categoriaId: affitto,
          frequenza: f,
          prossima: DateTime(2099, 1, 10),
        );
      }
    });
    await avvia(tester, desktopAlto, esempio: false);
    await tester.tap(find.text('Affitto'));
    await _attendi(tester);
    await tester.ensureVisible(find.byKey(const Key('nascondi-categoria')));
    await tester.tap(find.byKey(const Key('nascondi-categoria')));
    await _attendi(tester);
    expect(find.text('Ci sono 2 ricorrenti attive.'), findsOneWidget);
    await tester.tap(find.text('Vedi ricorrenti'));
    await _attendi(tester);
    expect(find.text('Ricorrenti di Affitto'), findsOneWidget);
    expect(find.text('Assicurazione casa'), findsOneWidget);
    expect(find.text('10,00 € al mese'), findsOneWidget);
    expect(find.text('Al mese 60,00 €'), findsOneWidget);

    // In pausa tutte e due: la categoria si può nascondere.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Azioni').at(i));
      await _attendi(tester);
      await tester.tap(find.text('Metti in pausa').last);
      await _attendi(tester);
    }
    expect(find.text('0 attive'), findsOneWidget);
    expect(find.text('Al mese 0,00 €'), findsOneWidget);
    await tester.tap(find.text('Chiudi').last);
    await _attendi(tester);
    await tester.tap(find.byKey(const Key('nascondi-categoria')));
    await _attendi(tester);
    final nascoste = await tester.runAsync(() => db.categorieNascoste());
    expect(nascoste!.single.$2.nome, 'Affitto');
  });

  testWidgets('ricerca nella schermata Ricorrenti', (tester) async {
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      final categorie = await db.categorieOrdinate();
      for (final (b, nota) in [
        ('Palestra', 'abbonamento'),
        ('Netflix', null),
      ]) {
        await db.salvaRicorrenza(
          tipo: TipoMovimento.uscita,
          importo: 1000,
          contoId: conto,
          beneficiario: b,
          nota: nota,
          categoriaId: categorie.first.$2.id,
          frequenza: Frequenza.mensile,
          prossima: DateTime(2099, 1, 10),
        );
      }
    });
    await avvia(tester, desktopAlto, esempio: false);
    await tester.tap(find.text('Ricorrenti').first);
    await _attendi(tester);
    expect(find.text('Palestra'), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cerca-ricorrenti')), 'abbon');
    await tester.pump();
    expect(find.text('Palestra'), findsOneWidget);
    expect(find.text('Netflix'), findsNothing);
    await tester.enterText(find.byKey(const Key('cerca-ricorrenti')), 'zzz');
    await tester.pump();
    expect(
      find.text('Nessuna ricorrente corrisponde alla ricerca.'),
      findsOneWidget,
    );
  });

  testWidgets('confermare una ricorrente arrivata a scadenza', (tester) async {
    final rid = await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      final rid = await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 2500,
        contoId: conto,
        beneficiario: 'Palestra',
        categoriaId: (await db.categorieOrdinate()).first.$2.id,
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 1),
        fine: DateTime(2026, 11, 1),
        automatica: false,
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 11, 1));
      return rid;
    });
    await avvia(tester, desktop, esempio: false);
    // Il contatore accanto a "Ricorrenti" nella barra laterale.
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );

    await tester.tap(find.text('Ricorrenti'));
    await _attendi(tester);
    expect(find.text('DA CONFERMARE (1)'), findsOneWidget);
    expect(find.text('01/11/2026 · Conto corrente · Affitto'), findsOneWidget);

    await tester.tap(find.byTooltip('Conferma'));
    await _attendi(tester);
    await tester.enterText(find.byKey(const Key('importo-conferma')), '30,00');
    await tester.tap(find.widgetWithText(FilledButton, 'Conferma'));
    await _attendi(tester);
    expect(find.textContaining('DA CONFERMARE'), findsNothing);

    final righe = await tester.runAsync(
      () => (db.select(
        db.transazioni,
      )..where((t) => t.ricorrenzaId.equals(rid!))).get(),
    );
    expect(righe!.single.importo, -3000);
    expect(righe.single.data, DateTime(2026, 11, 1));
  });

  Future<void> dueDaConfermare(WidgetTester tester) async {
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 2500,
        contoId: conto,
        beneficiario: 'Palestra',
        categoriaId: (await db.categorieOrdinate()).first.$2.id,
        frequenza: Frequenza.settimanale,
        prossima: DateTime(2026, 11, 3),
        fine: DateTime(2026, 11, 10),
        automatica: false,
      );
      await db.generaRicorrenti(oggi: DateTime(2026, 11, 12));
    });
  }

  testWidgets('avviso nel Budget delle ricorrenti da confermare', (
    tester,
  ) async {
    await dueDaConfermare(tester);
    await avvia(tester, desktop, esempio: false);
    expect(find.text('2 ricorrenti da confermare'), findsOneWidget);
    expect(
      find.text(
        'In attesa dal 03/11/2026 · non contano nel Budget '
        'finché non le confermi',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Vedi e conferma'));
    await _attendi(tester);
    expect(find.text('DA CONFERMARE (2)'), findsOneWidget);

    // Confermate tutte, l'avviso sparisce dal Budget.
    await tester.tap(find.text('Conferma tutte'));
    await _attendi(tester);
    await tester.tap(find.text('Budget'));
    await _attendi(tester);
    expect(find.byKey(const Key('avviso-ricorrenti')), findsNothing);
  });

  testWidgets('avviso delle ricorrenti nel Budget sul telefono', (
    tester,
  ) async {
    await dueDaConfermare(tester);
    await avvia(tester, telefono, esempio: false);
    expect(find.text('2 ricorrenti da confermare'), findsOneWidget);

    await tester.tap(find.byKey(const Key('avviso-ricorrenti')));
    await _attendi(tester);
    expect(find.text('DA CONFERMARE (2)'), findsOneWidget);
  });

  testWidgets('senza ricorrenti da confermare il Budget non avvisa', (
    tester,
  ) async {
    await avvia(tester, desktop);
    expect(find.byKey(const Key('avviso-ricorrenti')), findsNothing);
  });

  testWidgets('ricorrente con importo variabile', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Ricorrenti'));
    await _attendi(tester);
    await tester.tap(find.text('Nuova ricorrente'));
    await _attendi(tester);
    await tester.tap(find.text('Entrata'));
    await _attendi(tester);
    await tester.tap(find.byKey(const Key('importo-variabile')));
    await _attendi(tester);
    await tester.enterText(
      find.byKey(const Key('beneficiario-ricorrenza')),
      'Stipendio',
    );
    // Con l'importo variabile "Inserisci da sola" si spegne da solo.
    final modulo = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('automatica')),
      100,
      scrollable: modulo,
    );
    expect(
      tester.widget<SwitchListTile>(find.byKey(const Key('automatica'))).value,
      isFalse,
    );
    // «Importo = quello della banca» c'è solo con l'importo variabile.
    await tester.scrollUntilVisible(
      find.byKey(const Key('importo-da-banca')),
      -100,
      scrollable: modulo,
    );
    await tester.tap(find.byKey(const Key('importo-da-banca')));
    await _attendi(tester);
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('importo-da-banca')))
          .value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('importo-da-banca')));
    await _attendi(tester);
    await tester.scrollUntilVisible(
      find.text('Salva ricorrente'),
      100,
      scrollable: modulo,
    );
    await tester.tap(find.text('Salva ricorrente'));
    await _attendi(tester);
    expect(find.text('Variabile'), findsOneWidget);
    final r = await tester.runAsync(() => db.elencoRicorrenze());
    expect(r!.single.ricorrenza.importo, 0);
    expect(r.single.ricorrenza.automatica, isFalse);

    // Alla scadenza il campo dell'importo parte vuoto e va scritto.
    await tester.runAsync(() => db.generaRicorrenti(oggi: r.single.prossima!));
    await _attendi(tester);
    await tester.tap(find.byTooltip('Conferma'));
    await _attendi(tester);
    final campo = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('importo-conferma')),
        matching: find.byType(EditableText),
      ),
    );
    expect(campo.controller.text, isEmpty);
    await tester.enterText(
      find.byKey(const Key('importo-conferma')),
      '2.317,42',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Conferma'));
    await _attendi(tester);
    final righe = await tester.runAsync(
      () => (db.select(
        db.transazioni,
      )..where((t) => t.ricorrenzaId.equals(r.single.ricorrenza.id))).get(),
    );
    expect(righe!.single.importo, 231742);
  });

  testWidgets('Ripeti nel modulo Nuova transazione', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Aggiungi transazione'));
    await _attendi(tester);

    await tester.enterText(find.byKey(const Key('importo')), '40,00');
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Lezioni');
    await tester.tap(find.text('Categoria'));
    await _attendi(tester);
    await tester.tap(find.textContaining('Casa e igiene').last);
    await _attendi(tester);
    final modulo = find
        .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('Non si ripete'),
      100,
      scrollable: modulo,
    );
    await tester.tap(find.text('Non si ripete'));
    await _attendi(tester);
    await tester.tap(find.text('Ogni settimana').last);
    await _attendi(tester);
    // "Inserisci da sola" è acceso di norma; qui la si vuole confermare.
    await tester.scrollUntilVisible(
      find.byKey(const Key('automatica')),
      100,
      scrollable: modulo,
    );
    expect(
      tester.widget<SwitchListTile>(find.byKey(const Key('automatica'))).value,
      isTrue,
    );
    await tester.tap(find.byKey(const Key('automatica')));
    await _attendi(tester);
    expect(find.textContaining('da confermare.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Salva transazione'),
      100,
      scrollable: modulo,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva transazione'));
    await _attendi(tester);
    // La transazione è nel registro, con il simbolo della ripetizione.
    expect(find.text('Lezioni'), findsOneWidget);
    expect(find.byIcon(Icons.repeat), findsOneWidget);

    await tester.tap(find.text('Ricorrenti'));
    await _attendi(tester);
    expect(find.text('Lezioni'), findsOneWidget);
    expect(
      find.textContaining('Ogni settimana · Contanti · Casa e igiene'),
      findsOneWidget,
    );
    expect(find.textContaining('· da confermare'), findsOneWidget);
  });

  testWidgets('su desktop le ricorrenti del conto lasciano visibile il menu', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Transazioni ricorrenti'));
    await _attendi(tester);
    expect(find.text('Ricorrenti · Contanti'), findsOneWidget);
    expect(find.byType(BarraLaterale), findsOneWidget);
    expect(find.text('CONTI'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await _attendi(tester);
    expect(find.text('Ricorrenti · Contanti'), findsNothing);
    expect(find.text('Transazioni ricorrenti'), findsOneWidget);
  });

  testWidgets('ricorrenti dal menu Altro su telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.text('Altro'));
    await _attendi(tester);
    await tester.tap(find.text('Transazioni ricorrenti'));
    await _attendi(tester);
    expect(find.text('Ricorrenti'), findsOneWidget);
    expect(find.byTooltip('Nuova ricorrente'), findsOneWidget);
  });

  testWidgets('budget su telefono', (tester) async {
    await avvia(tester, telefono);
    expect(find.text('Novembre 2026'), findsOneWidget);
    expect(find.text('Speso 96,40 di 140,00 €'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Speso 104,50 di 90,00 €'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Speso 104,50 di 90,00 €'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byTooltip('Aggiungi transazione'), findsOneWidget);
  });

  testWidgets('conti e registro su telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.text('Conti'));
    await _attendi(tester);
    await tester.tap(find.text('Carta di credito'));
    await _attendi(tester);
    expect(find.text('Libreria'), findsOneWidget);
    expect(find.text('Riconcilia'), findsOneWidget);
  });

  Future<void> controllaTotalissimo(WidgetTester tester, Size dim) async {
    final tutti = (await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final id = await db.creaConto(
        'Investimenti',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      await db.aggiungiTransazione(
        contoId: id,
        data: DateTime(2026, 11, 1),
        importo: 123456,
      );
      return db.saldiConti();
    }))!;
    final totalissimo = tutti.fold(0, (t, s) => t + s.saldo);
    await avvia(tester, dim, esempio: false);
    if (dim == telefono) {
      await tester.tap(find.text('Conti'));
      await _attendi(tester);
    }
    await tester.ensureVisible(find.text('Totalissimo'));
    expect(find.text('Totalissimo'), findsOneWidget);
    expect(
      find.text(formattaImporto(totalissimo, conValuta: true)),
      findsWidgets,
    );
  }

  testWidgets(
    'Totalissimo somma conti in budget e fuori budget (desktop)',
    (tester) => controllaTotalissimo(tester, desktop),
  );

  testWidgets(
    'Totalissimo somma conti in budget e fuori budget (telefono)',
    (tester) => controllaTotalissimo(tester, telefono),
  );

  testWidgets('Totale apre le transazioni di tutti i conti', (tester) async {
    await avvia(tester, desktopRegistro);
    await tester.ensureVisible(find.text('Totale'));
    await tester.pump();
    await tester.tap(find.text('Totale'));
    await _attendi(tester);
    expect(find.text('Tutti i conti'), findsOneWidget);
    expect(find.text('CONTO'), findsOneWidget);
    expect(find.text('Libreria'), findsOneWidget); // carta di credito
    expect(find.text('Proprietario'), findsOneWidget); // conto corrente
    expect(find.text('Riconcilia'), findsNothing);
  });

  testWidgets('trascinare una categoria la sposta', (tester) async {
    await avvia(tester, desktop);
    final maniglie = find.byIcon(Icons.drag_indicator);
    // Affitto (la prima maniglia è quella del gruppo) sotto Bollette.
    final gesto = await tester.startGesture(tester.getCenter(maniglie.at(1)));
    await tester.pump(const Duration(milliseconds: 100));
    final altezza = tester
        .getSize(
          find
              .ancestor(
                of: find.text('Bollette'),
                matching: find.byType(InkWell),
              )
              .first,
        )
        .height;
    for (var i = 0; i < 10; i++) {
      await gesto.moveBy(Offset(0, altezza * 1.2 / 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesto.up();
    await _attendi(tester);

    final nomi = [
      for (final (_, c) in (await tester.runAsync(
        () => db.categorieOrdinate(),
      ))!)
        c.nome,
    ];
    expect(nomi.take(2), ['Bollette', 'Affitto']);
  });

  testWidgets('assegnare a un gruppo come il mese scorso', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.bySemanticsLabel('Mese successivo'));
    await _attendi(tester);
    await tester.tap(
      find.byTooltip('Assegna come in passato a il gruppo Spese fisse'),
    );
    await _attendi(tester);
    await tester.tap(find.text('Come il mese scorso'));
    await _attendi(tester);
    expect(find.textContaining('965,00 €'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Assegna').last);
    await _attendi(tester);

    final b = await tester.runAsync(
      () => db.budgetDelMese(meseEsempio.successivo),
    );
    expect(b!.totaleAssegnato, 96500);
  });

  testWidgets('nella categoria si propone la media', (tester) async {
    await avvia(tester, desktop);
    // Il riquadro di Da assegnare allunga la pagina: porto la categoria in vista.
    await tester.ensureVisible(find.text('Fondo emergenze'));
    await tester.pump();
    await tester.tap(find.text('Fondo emergenze'));
    await _attendi(tester);
    // Media di agosto, settembre e ottobre: 6.000 / 3.
    await tester.tap(find.text('Media degli ultimi 3 mesi: 2.000,00 €'));
    await tester.pump();
    expect(find.widgetWithText(TextFormField, '2.000,00'), findsOneWidget);
  });

  testWidgets('ordinare il registro toccando le intestazioni', (tester) async {
    await avvia(tester, desktopRegistro);
    await tester.ensureVisible(find.text('Totale'));
    await tester.pump();
    await tester.tap(find.text('Totale'));
    await _attendi(tester);

    double y(String testo) => tester.getTopLeft(find.text(testo)).dy;

    // Di norma dalla più recente.
    expect(y('Libreria'), lessThan(y('Proprietario')));

    await tester.tap(find.text('USCITA'));
    await tester.pump();
    expect(y('Proprietario'), lessThan(y('Libreria'))); // 750,00 in cima
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);

    await tester.tap(find.text('USCITA'));
    await tester.pump();
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(y('Servizi in streaming'), lessThan(y('Proprietario'))); // 27,98
    // Le entrate, senza uscita, restano in fondo.
    expect(y('Proprietario'), lessThan(y('Stipendio')));

    await tester.tap(find.text('CONTO'));
    await tester.pump();
    expect(y('Libreria'), lessThan(y('Taxi'))); // Carta prima di Contanti
  });

  testWidgets('ordinare dal menu sul telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.text('Conti'));
    await _attendi(tester);
    await tester.tap(find.text('Conto corrente'));
    await _attendi(tester);

    double y(String testo) => tester.getTopLeft(find.text(testo)).dy;
    // Per data, dalla più recente: Supermercato (8/11) prima di Proprietario.
    expect(y('Supermercato'), lessThan(y('Proprietario')));
    await tester.tap(find.byTooltip('Ordina'));
    await _attendi(tester);
    expect(
      find.text('Conto'),
      findsNothing,
    ); // un solo conto: niente colonna Conto
    // Si tocca la voce del menu, non il suo testo, che non riceve il tocco.
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<OrdinePer>, 'Beneficiario'),
    );
    await _attendi(tester);
    expect(y('Abbonamento bus'), lessThan(y('Proprietario')));
    expect(y('Proprietario'), lessThan(y('Supermercato')));
  });

  testWidgets('report su desktop: dove vanno le entrate', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    expect(find.text('Novembre 2026'), findsOneWidget);
    // Il titolo e la scheda.
    expect(find.text('Dove vanno i soldi'), findsNWidgets(2));
    // Assegnato: entrate 2.255,00 (anche in fondo alla scala della barra),
    // assegnato 2.115,00, restano 140,00.
    expect(find.text('2.255,00 €'), findsNWidgets(2));
    expect(find.text('2.115,00 €'), findsOneWidget);
    expect(find.text('entrate non assegnate'), findsOneWidget);
    expect(find.text('Le entrate divise per gruppi'), findsOneWidget);
    expect(find.text('Il flusso delle entrate'), findsOneWidget);
    // Percentuali sul totale: nella legenda della barra e nel flusso, per
    // gruppi e categorie (non per le entrate né per il resto).
    expect(find.text('45,6%'), findsWidgets);
    final flusso = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .map((s) => s.properties.label ?? '')
        .firstWhere((l) => l.startsWith('Diagramma a flusso: '));
    expect(flusso, contains('Spese fisse 965,00 € · 45,6%'));
    expect(flusso, contains('Affitto 750,00 € · 35,5%'));
    expect(flusso, endsWith('Entrate 2.255,00 €'));
    expect(flusso, isNot(contains('non assegnate 140,00 € ·')));
    await tester.scrollUntilVisible(
      find.text('Il flusso delle uscite'),
      300,
      scrollable: _scorrimentoReport,
    );
    expect(find.text('Il flusso delle uscite'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Il calendario dei giorni si carica a parte e allunga la pagina:
    // si aspetta prima di cercare le schede.
    await tester.scrollUntilVisible(
      find.text('Voce per voce'),
      300,
      scrollable: _scorrimentoReport,
    );
    await _attendi(tester);
    await tester.scrollUntilVisible(
      find.text('45,6%').last,
      300,
      scrollable: _scorrimentoReport,
    );
    await _attendi(tester);
    // Schede: Spese fisse è il 45,6% dell'assegnato (965,00 su 2.115,00) e
    // ogni categoria ha la sua quota dello stesso totale.
    expect(find.text('45,6%'), findsWidgets);
    expect(find.text('35,5%'), findsOneWidget); // Affitto, 750,00
    expect(tester.takeException(), isNull);

    // Speso: 1.446,03 e un risparmio di 808,97.
    await tester.drag(_scorrimentoReport, const Offset(0, 5000));
    await _attendi(tester);
    await tester.tap(find.text('Speso'));
    await _attendi(tester);
    expect(find.text('1.446,03 €'), findsOneWidget);
    expect(find.text('+808,97 €'), findsOneWidget);
    expect(find.text('risparmiato'), findsOneWidget);

    // Tre mesi: settembre – novembre, senza i saldi iniziali di ottobre.
    await tester.tap(find.text('Mese singolo'));
    await _attendi(tester);
    await tester.tap(find.text('Tre mesi').last);
    await _attendi(tester);
    expect(find.text('Settembre – Novembre 2026'), findsOneWidget);
    expect(find.text('entrate di settembre – novembre 2026'), findsOneWidget);
    expect(find.text('2.255,00 €'), findsWidgets);

    // Le frecce spostano il periodo di un mese.
    await tester.drag(_scorrimentoReport, const Offset(0, 2000));
    await _attendi(tester);
    await tester.tap(find.bySemanticsLabel('Mese successivo'));
    await _attendi(tester);
    expect(find.text('Ottobre – Dicembre 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('report sul telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    expect(find.text('2.115,00 €'), findsOneWidget);
    expect(find.text('Le entrate divise per gruppi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('Mese successivo'));
    await _attendi(tester);
    expect(find.text('Dicembre 2026'), findsOneWidget);
    expect(find.text('Nessun importo nel periodo.'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Mese precedente'));
    await _attendi(tester);
    await tester.scrollUntilVisible(
      find.text('Affitto'),
      300,
      scrollable: _scorrimentoReport,
    );
    await _attendi(tester);
    expect(find.text('Affitto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('report: beneficiari, andamento, entrate e uscite, patrimonio', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);

    // Beneficiari di novembre: il primo è il proprietario di casa.
    await tester.tap(find.text('Beneficiari'));
    await _attendi(tester);
    expect(find.text('A chi vanno i soldi'), findsOneWidget);
    expect(find.text('1.446,03 €'), findsOneWidget);
    expect(find.text('Proprietario'), findsOneWidget);
    expect(find.text('Stipendio'), findsNothing);
    // Assegnato/Speso vale solo per "Dove vanno i soldi".
    expect(find.text('Assegnato'), findsNothing);
    await tester.tap(find.text('Supermercato'));
    await _attendi(tester);
    expect(find.text('2 transazioni in novembre 2026'), findsOneWidget);
    expect(find.text('Speso 248,35 €'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await _attendi(tester);

    // Andamento: il periodo è di dodici mesi, ma parte da ottobre, il mese
    // della prima transazione.
    await tester.tap(find.text('Andamento'));
    await _attendi(tester);
    expect(find.text('Dicembre 2025 – Novembre 2026'), findsOneWidget);
    expect(find.text('Come cambia la spesa'), findsOneWidget);
    expect(find.text('723,02 €'), findsOneWidget); // media di due mesi
    expect(find.text('spesa di ottobre – novembre 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Entrate e uscite: tabella con netto; un gruppo si apre.
    await tester.tap(find.text('Entrate e uscite'));
    await _attendi(tester);
    expect(find.text('Totale entrate'), findsOneWidget);
    expect(find.text('+808,97 €'), findsWidgets);
    expect(find.text('Affitto'), findsNothing);
    await tester.tap(find.text('Spese fisse'));
    await _attendi(tester);
    expect(find.text('Affitto'), findsOneWidget);
    // Etichette e importi sulla stessa riga, anche in fondo alla tabella.
    double centro(Finder f) => tester.getCenter(f).dy;
    expect(
      centro(find.text('Totale uscite')),
      closeTo(centro(find.text('1.446,03').first), 0.5),
    );
    expect(
      centro(find.text('Netto')),
      closeTo(centro(find.text('+808,97 €').last), 0.5),
    );
    expect(find.byType(Scrollbar), findsWidgets);
    expect(tester.takeException(), isNull);

    // Patrimonio: conti in attivo meno la carta di credito.
    await tester.tap(find.text('Patrimonio'));
    await _attendi(tester);
    expect(find.text('Quanto hai'), findsOneWidget);
    expect(find.text('8.578,97 €'), findsWidgets);
    expect(find.text('−312,40 €'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Anche le schede mese per mese hanno "Mese singolo".
    await tester.tap(find.text('Dodici mesi'));
    await _attendi(tester);
    await tester.tap(find.text('Mese singolo').last);
    await _attendi(tester);
    expect(find.text('Novembre 2026'), findsWidgets);
    expect(tester.takeException(), isNull);
    for (final scheda in ['Andamento', 'Entrate e uscite', 'Patrimonio']) {
      await tester.tap(find.text(scheda).first);
      await _attendi(tester);
      expect(find.text('Mese singolo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Mese singolo'));
    await _attendi(tester);
    await tester.tap(find.text('Tre mesi').last);
    await _attendi(tester);
    expect(find.text('Settembre – Novembre 2026'), findsOneWidget);
    await tester.tap(find.text('Dove vanno i soldi').first);
    await _attendi(tester);
    expect(find.text('Mese singolo'), findsOneWidget);
    expect(find.text('Assegnato'), findsOneWidget);
  });

  testWidgets('entrate e uscite: totali e mesi accanto ai nomi', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    await tester.tap(find.text('Entrate e uscite'));
    await _attendi(tester);

    // Sopra le medie ci sono i totali del periodo.
    expect(find.text('entrate nel periodo'), findsOneWidget);
    expect(find.text('uscite nel periodo'), findsOneWidget);
    expect(find.text('netto nel periodo'), findsOneWidget);
    expect(find.text('entrate medie al mese'), findsOneWidget);

    // La prima colonna dei mesi sta subito dopo i nomi delle righe, anche
    // passando da un periodo lungo a uno più corto (prima restava uno
    // spazio vuoto in mezzo).
    void mesiAccantoAiNomi(String periodo) {
      final mesi = find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^[a-z]{3} \d{4}$').hasMatch(w.data ?? ''),
      );
      expect(mesi, findsWidgets, reason: periodo);
      final primo = mesi
          .evaluate()
          .map((e) => tester.getTopLeft(find.byWidget(e.widget)).dx)
          .reduce((a, b) => a < b ? a : b);
      final nomi = tester.getTopLeft(find.text('Totale entrate')).dx;
      // 220 di colonna dei nomi più al massimo una colonna di mese da 104.
      expect(primo - nomi, lessThan(220 + 104), reason: periodo);
    }

    mesiAccantoAiNomi('Dodici mesi');
    await tester.tap(find.text('Dodici mesi'));
    await _attendi(tester);
    await tester.tap(find.text('Tre mesi').last);
    await _attendi(tester);
    expect(find.text('Settembre – Novembre 2026'), findsOneWidget);
    mesiAccantoAiNomi('Tre mesi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('report mese per mese sul telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    for (final scheda in [
      'Beneficiari',
      'Andamento',
      'Entrate e uscite',
      'Patrimonio',
    ]) {
      await tester.tap(find.text(scheda));
      await _attendi(tester);
      expect(tester.takeException(), isNull, reason: scheda);
    }
    expect(find.text('Quanto hai'), findsOneWidget);
  });

  testWidgets('budget con due mesi affiancati', (tester) async {
    await avvia(tester, desktop);
    // Nella finestra da 1280 pixel entrano due mesi, non tre.
    final tre = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(tre.segments.map((s) => s.enabled), [true, true, false]);

    await tester.tap(find.text('2'));
    await _attendi(tester);
    expect(find.text('Novembre – Dicembre 2026'), findsOneWidget);
    // Il nome del mese compare nella riga dei totali e sopra la colonna.
    expect(find.text('Dicembre 2026'), findsNWidgets(2));
    expect(find.text('Da assegnare 140,00 €'), findsOneWidget);
    expect(find.text('ASSEGNATO'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    // Toccando la colonna di dicembre si assegna a dicembre.
    // Al centro c'è lo speso, che mostra le spese: si tocca l'assegnato.
    await tester.tapAt(
      tester.getTopLeft(find.byTooltip('Affitto, dicembre 2026')) +
          const Offset(40, 20),
    );
    await _attendi(tester);
    expect(find.text('Assegnato a dicembre 2026'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('assegnato')), '750');
    await tester.tap(find.text('Salva'));
    await _attendi(tester);
    final dicembre = await tester.runAsync(
      () => db.budgetDelMese(meseEsempio.successivo),
    );
    final affitto = (await tester.runAsync(() => db.categorieOrdinate()))!
        .firstWhere((e) => e.$2.nome == 'Affitto')
        .$2;
    expect(dicembre!.voce(affitto.id)!.assegnato, 75000);

    // Con le frecce si scorre di un mese.
    await tester.tap(find.bySemanticsLabel('Mese successivo'));
    await _attendi(tester);
    expect(find.text('Dicembre 2026 – Gennaio 2027'), findsOneWidget);
  });

  testWidgets('tre mesi in una finestra larga', (tester) async {
    await avvia(tester, const Size(1920, 1080));
    await tester.tap(find.text('3'));
    await _attendi(tester);
    expect(find.text('Novembre 2026 – Gennaio 2027'), findsOneWidget);
    expect(find.text('DISPONIBILE'), findsNWidgets(3));
    expect(tester.takeException(), isNull);

    // Restringendo la finestra i mesi si riducono a quelli che entrano.
    tester.view.physicalSize = desktop;
    await _attendi(tester);
    expect(find.text('Novembre – Dicembre 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trascinare un gruppo lo sposta con le sue categorie', (
    tester,
  ) async {
    await avvia(tester, desktopAlto);
    // Maniglie: Spese fisse, 4 categorie, Vita quotidiana, 4 categorie,
    // Obiettivi. Obiettivi va in cima.
    final maniglia = find.byIcon(Icons.drag_indicator).at(10);
    final daSpostare =
        tester.getCenter(maniglia).dy -
        tester.getCenter(find.text('Spese fisse')).dy;
    final gesto = await tester.startGesture(tester.getCenter(maniglia));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 20; i++) {
      await gesto.moveBy(Offset(0, -(daSpostare + 20) / 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesto.up();
    await _attendi(tester);

    final dopo = (await tester.runAsync(() => db.categorieOrdinate()))!;
    expect({for (final (g, _) in dopo) g.nome}.toList(), [
      'Obiettivi',
      'Spese fisse',
      'Vita quotidiana',
    ]);
    expect(dopo.first.$2.nome, 'Fondo emergenze');
    double y(String testo) => tester.getTopLeft(find.text(testo)).dy;
    expect(y('Regali di Natale'), lessThan(y('Spese fisse')));
  });

  testWidgets('sul telefono un gruppo si sposta con la pressione lunga', (
    tester,
  ) async {
    await avvia(tester, const Size(390, 1400));
    final gruppo = find.text('Vita quotidiana');
    final distanza =
        tester.getCenter(gruppo).dy -
        tester.getCenter(find.text('Spese fisse')).dy;
    final gesto = await tester.startGesture(tester.getCenter(gruppo));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 20; i++) {
      await gesto.moveBy(Offset(0, -(distanza + 20) / 20));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await gesto.up();
    await _attendi(tester);

    final dopo = (await tester.runAsync(() => db.categorieOrdinate()))!;
    expect(dopo.first.$1.nome, 'Vita quotidiana');
  });

  testWidgets('impostare, modificare e togliere un obiettivo', (tester) async {
    await avvia(tester, desktop);
    await tester.ensureVisible(find.text('Ristoranti e bar'));
    await tester.pump();
    await tester.tap(find.text('Ristoranti e bar'));
    await _attendi(tester);

    await tester.ensureVisible(find.text('Obiettivo di risparmio'));
    await tester.pump();
    await tester.tap(find.text('Obiettivo di risparmio'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('obiettivo')), '300');
    await tester.pump();
    expect(find.text('Mancano 267,00 €.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('scadenza')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scadenza')));
    await _attendi(tester);
    await tester.tap(find.text('gennaio 2027').last);
    await _attendi(tester);
    // (300 − 0 riportato) / 3 mesi, da novembre a gennaio.
    expect(
      find.text('Servono 100,00 € al mese da novembre 2026 a gennaio 2027.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Salva'));
    await _attendi(tester);
    expect(
      find.text('33 di 300 € entro gennaio · 100\u00A0€\u00A0al\u00A0mese'),
      findsOneWidget,
    );

    // Si toglie.
    await tester.tap(find.text('Ristoranti e bar'));
    await _attendi(tester);
    await tester.ensureVisible(find.text('Obiettivo di risparmio'));
    await tester.pump();
    await tester.tap(find.text('Obiettivo di risparmio'));
    await tester.pump();
    await tester.tap(find.text('Salva'));
    await _attendi(tester);
    expect(find.textContaining('di 300 €'), findsNothing);
  });

  testWidgets('correggere il saldo iniziale di un conto', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Contanti'));
    await _attendi(tester);
    await tester.tap(find.text('Modifica conto'));
    await _attendi(tester);

    expect(find.widgetWithText(TextFormField, '80,00'), findsOneWidget);
    expect(find.text('01/10/2026'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('saldo-iniziale')), '100');
    await tester.tap(find.text('Salva'));
    await _attendi(tester);

    expect(find.textContaining('105,00 €', findRichText: true), findsWidgets);
    final b = await tester.runAsync(() => db.budgetDelMese(meseEsempio));
    expect(b!.daAssegnare, 16000);
  });

  testWidgets('nuovo conto con saldo iniziale', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.byTooltip('Nuovo conto'));
    await _attendi(tester);
    await tester.enterText(find.byKey(const Key('nome-conto')), 'Libretto');
    await tester.enterText(find.byKey(const Key('saldo-iniziale')), '250,00');
    await tester.tap(find.text('Crea'));
    await _attendi(tester);

    expect(find.text('Libretto'), findsOneWidget);
    // La data proposta è oggi: si controlla il saldo, non il mese.
    final saldi = await tester.runAsync(() => db.saldiConti());
    expect(saldi!.firstWhere((s) => s.conto.nome == 'Libretto').saldo, 25000);
  });

  testWidgets('il calendario sceglie mese e anno nel Budget e nel Report', (
    tester,
  ) async {
    await avvia(tester, desktop);
    await tester.tap(find.byTooltip('Scegli il mese'));
    await _attendi(tester);
    expect(find.text('2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Anno precedente'));
    await _attendi(tester);
    expect(find.text('2025'), findsOneWidget);
    await tester.tap(find.text('mar'));
    await _attendi(tester);
    expect(find.text('Marzo 2025'), findsOneWidget);

    // Il mese è lo stesso nel Report; anche il titolo apre il calendario.
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    expect(find.text('Marzo 2025'), findsOneWidget);
    await tester.tap(find.text('Marzo 2025'));
    await _attendi(tester);
    await tester.tap(find.byTooltip('Anno successivo'));
    await _attendi(tester);
    await tester.tap(find.text('nov'));
    await _attendi(tester);
    expect(find.text('Novembre 2026'), findsOneWidget);
    expect(find.text('2.255,00 €'), findsWidgets);
  });

  testWidgets('il calendario c\'è anche sul telefono', (tester) async {
    await avvia(tester, telefono);
    await tester.tap(find.byTooltip('Scegli il mese'));
    await _attendi(tester);
    await tester.tap(find.text('dic'));
    await _attendi(tester);
    expect(find.text('Dicembre 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('voce per voce dalla spesa più grande', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    await tester.tap(find.text('Speso'));
    await _attendi(tester);
    await tester.scrollUntilVisible(
      find.text('Casa e igiene'),
      300,
      scrollable: _scorrimentoReport,
    );
    await _attendi(tester);
    double y(String testo) => tester.getTopLeft(find.text(testo).last).dy;
    // Vita quotidiana: Spesa alimentare 268,35, Trasporti 104,50,
    // Ristoranti e bar 87,00, Casa e igiene 21,90.
    expect(y('Spesa alimentare'), lessThan(y('Trasporti')));
    expect(y('Trasporti'), lessThan(y('Ristoranti e bar')));
    expect(y('Ristoranti e bar'), lessThan(y('Casa e igiene')));
  });

  testWidgets('nel calendario dei mesi c\'è il semaforo', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.byTooltip('Scegli il mese'));
    await _attendi(tester);
    // Novembre: speso 1.446,03 di 2.115,00 assegnati, il 68%.
    expect(find.text('68%'), findsOneWidget);
    expect(find.text('Mese corrente'), findsOneWidget);
  });

  testWidgets('nel Report si toccano i giorni del mese', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    await tester.scrollUntilVisible(
      find.text('Novembre 2026 giorno per giorno'),
      300,
      scrollable: _scorrimentoReport,
    );
    await tester.scrollUntilVisible(
      find.byTooltip('12/11/2026, spesa variabile 151,90 €'),
      200,
      scrollable: _scorrimentoReport,
    );
    await _attendi(tester);
    await tester.tap(find.byTooltip('12/11/2026, spesa variabile 151,90 €'));
    await _attendi(tester);
    expect(find.text('Transazioni del 12/11/2026'), findsOneWidget);
    expect(find.text('Drogheria'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('una categoria si segna come spesa fissa', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Trasporti'));
    await _attendi(tester);
    await tester.tap(find.byKey(const Key('spesa-fissa')));
    await tester.tap(find.text('Salva'));
    await _attendi(tester);
    final categorie = (await tester.runAsync(() => db.categorieOrdinate()))!;
    expect(
      categorie.firstWhere((e) => e.$2.nome == 'Trasporti').$2.spesaFissa,
      isTrue,
    );
  });

  testWidgets('toccando lo speso si vedono le spese della categoria', (
    tester,
  ) async {
    await avvia(tester, desktopAlto);
    await tester.tap(find.text('268,35 €'));
    await _attendi(tester);
    expect(find.text('Spesa alimentare · Novembre 2026'), findsOneWidget);
    expect(find.text('Mercato rionale'), findsOneWidget);
    expect(find.text('Supermercato'), findsNWidgets(2));
    expect(find.text('Speso 268,35 €'), findsOneWidget);
    // Il tocco sullo speso non apre la finestra dell'assegnato.
    expect(find.byKey(const Key('assegnato')), findsNothing);

    // Toccando una spesa si apre il suo dettaglio, modificabile, e
    // l'elenco si aggiorna.
    await tester.tap(find.text('Mercato rionale'));
    await _attendi(tester);
    expect(find.text('Modifica transazione'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Bottega');
    await tester.ensureVisible(find.text('Salva modifiche'));
    await tester.pump();
    await tester.tap(find.text('Salva modifiche'));
    await _attendi(tester);
    expect(find.text('Modifica transazione'), findsNothing);
    expect(find.text('Bottega'), findsOneWidget);
    expect(find.text('Mercato rionale'), findsNothing);
    await tester.tap(find.text('Chiudi'));
    await _attendi(tester);

    // Con più mesi affiancati la cifra toccata indica anche il mese.
    StatoApp.leggi(tester.element(find.byType(SchermataBudget)))
            .mesiAffiancati =
        3;
    await _attendi(tester);
    final cifre = find.byTooltip('Vedi le spese');
    final novembre = [
      for (var k = 0; k < cifre.evaluate().length; k++)
        if (find
            .descendant(of: cifre.at(k), matching: find.text('268,35 €'))
            .evaluate()
            .isNotEmpty)
          k,
    ].single;
    // La cifra accanto, nella stessa riga, è quella di dicembre.
    await tester.tap(cifre.at(novembre + 1));
    await _attendi(tester);
    expect(find.text('Spesa alimentare · Dicembre 2026'), findsOneWidget);
    expect(find.textContaining('Nessuna spesa'), findsOneWidget);
  });

  testWidgets('Esporta in Excel dalla barra laterale', (tester) async {
    await avvia(tester, desktopAlto);
    await tester.tap(find.text('Esporta in Excel'));
    await _attendi(tester);
    expect(find.text('Anonimizza beneficiari e note'), findsOneWidget);
    await tester.tap(find.text('Da una data a un\'altra'));
    await tester.pump();
    expect(find.text('Dal'), findsOneWidget);
    await tester.tap(find.text('Annulla'));
    await _attendi(tester);
    expect(find.text('Anonimizza beneficiari e note'), findsNothing);
  });

  testWidgets('la barra laterale si allarga trascinandone il bordo', (
    tester,
  ) async {
    await avvia(tester, desktop);
    double larghezza() => tester.getSize(find.byType(BarraLaterale)).width;
    expect(larghezza(), 264);
    await tester.drag(
      find.byKey(const Key('bordo-barra')),
      const Offset(80, 0),
    );
    await tester.pump();
    expect(larghezza(), 344);
    // Non oltre il 40% della finestra (1280 → 480 è anche il massimo).
    await tester.drag(
      find.byKey(const Key('bordo-barra')),
      const Offset(600, 0),
    );
    await tester.pump();
    expect(larghezza(), 480);
    await tester.drag(
      find.byKey(const Key('bordo-barra')),
      const Offset(-900, 0),
    );
    await tester.pump();
    expect(larghezza(), 220);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('i filtri del Report valgono per conto', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report'));
    await _attendi(tester);
    await tester.tap(find.text('Speso'));
    await _attendi(tester);
    expect(find.text('1.446,03 €'), findsOneWidget);

    await tester.tap(find.text('Conti: tutti'));
    await _attendi(tester);
    await tester.tap(find.text('Nessuno'));
    await tester.pump();
    await tester.tap(find.text('Carta di credito').last);
    await tester.pump();
    expect(find.text('1 di 4'), findsOneWidget);
    await tester.tap(find.text('Applica'));
    await _attendi(tester);
    expect(find.text('Conti: 1'), findsOneWidget);
    expect(find.text('312,40 €'), findsWidgets);
    expect(find.textContaining('Contano solo le transazioni'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Con il filtro sulle categorie si vedono solo le uscite.
    await tester.tap(find.text('Categorie: tutte'));
    await _attendi(tester);
    // La ricerca filtra l'elenco mentre si scrive, anche per gruppo.
    await tester.enterText(find.byKey(const Key('cerca-filtro')), 'tras');
    await tester.pump();
    expect(find.widgetWithText(CheckboxListTile, 'Trasporti'), findsOneWidget);
    expect(find.widgetWithText(CheckboxListTile, 'Affitto'), findsNothing);
    await tester.enterText(find.byKey(const Key('cerca-filtro')), 'obiettivi');
    await tester.pump();
    expect(
      find.widgetWithText(CheckboxListTile, 'Fondo emergenze'),
      findsOneWidget,
    );
    expect(find.widgetWithText(CheckboxListTile, 'Trasporti'), findsNothing);
    await tester.enterText(find.byKey(const Key('cerca-filtro')), '');
    await tester.pump();
    await tester.tap(find.text('Spese fisse').last);
    await tester.pump();
    await tester.tap(find.text('Applica'));
    await _attendi(tester);
    expect(find.text('Categorie: 8'), findsOneWidget);
    expect(find.text('Le categorie scelte divise per gruppi'), findsOneWidget);
    expect(find.text('Il flusso delle entrate'), findsNothing);
    expect(find.textContaining('entrate di'), findsNothing);

    // Il filtro resta passando a un'altra scheda, finché non si azzera.
    await tester.tap(find.text('Beneficiari').first);
    await _attendi(tester);
    expect(find.text('Conti: 1'), findsOneWidget);
    await tester.tap(find.text('Azzera filtri'));
    await _attendi(tester);
    expect(find.text('Conti: tutti'), findsOneWidget);
  });
}

/// La lista verticale della schermata Report.
final _scorrimentoReport = find
    .descendant(
      of: find.byKey(const Key('lista-report')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Lascia lavorare il database (che usa I/O reale) e poi ridisegna.
Future<void> _attendi(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}
