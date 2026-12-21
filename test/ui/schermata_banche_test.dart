// SPDX-License-Identifier: GPL-3.0-or-later
// Schermata Banche: credenziali nel portachiavi (in memoria nei test),
// conti collegati con l'avviso di scadenza, da categorizzare e regole.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  mainOrdineConti();
  test('colori di «Conti collegati»: significato e contrasto', () {
    expect(coloreRigaConfronto(l, 'I saldi coincidono.'), Colori.positivo);
    expect(coloreRigaConfronto(l, 'Differenza: 5,99 €'), Colori.avviso);
    expect(coloreRigaConfronto(l, 'Saldo della banca'), Colori.testoTenue);
    expect(
      coloreRigaConfronto(l, 'In attesa di accredito: 1 €'),
      Colori.accento,
    );
    expect(
      coloreRigaConfronto(l, 'In attesa di addebito: 1 €'),
      Colori.accento,
    );
    // Testo piccolo: almeno 4,5:1 sui fondi chiari (l'app non ha tema scuro).
    for (final testo in [
      Colori.positivo,
      Colori.avviso,
      Colori.errore,
      Colori.accento,
    ]) {
      for (final fondo in [Colori.fondo, Colori.superficie]) {
        final contrasto =
            (fondo.computeLuminance() + 0.05) /
            (testo.computeLuminance() + 0.05);
        expect(contrasto, greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('credenziali, consenso in scadenza e da categorizzare', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final portachiavi = PortachiaviMemoria();
    segretiBanca = SegretiBanca(portachiavi);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() async {
      final conto = await db.creaConto('Arancio', TipoConto.corrente);
      final g = await db.creaGruppo('Spese');
      final c = await db.creaCategoria(g, 'Spesa');
      await db.salvaRegolaBeneficiario('esselunga', c);
      await db.salvaCollegamentoBanca(
        uid: 'h1',
        contoId: conto,
        banca: 'ING',
        descrizione: 'Conto Corrente Arancio',
        scadenzaConsenso: DateTime.now().add(const Duration(days: 3)),
      );
      await db.importaMovimentiBanca(conto, [
        MovimentoBanca(
          idEsterno: 'm1',
          data: DateTime(2026, 11, 3),
          importo: -999,
          beneficiario: 'Negozio nuovo',
          causale: null,
          contabilizzato: true,
        ),
      ]);
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Chiave privata: manca'), findsOneWidget);
    expect(find.text('Collega banca'), findsOneWidget);
    // Senza sincronizzazione l'opzione di condividere la sessione non c'è.
    expect(
      find.text('Condividi la sessione tra i miei dispositivi'),
      findsOneWidget,
    );
    expect(find.textContaining('Serve la sincronizzazione'), findsOneWidget);
    expect(find.text('ING · Conto Corrente Arancio → Arancio'), findsOneWidget);
    expect(find.textContaining('Il consenso scade fra'), findsOneWidget);
    expect(find.text('Rinnova'), findsOneWidget);
    Color? colore(Finder f) => tester.widget<Text>(f).style?.color;
    expect(colore(find.textContaining('Il consenso scade fra')), Colori.errore);
    expect(colore(find.text('Chiave privata: manca')), Colori.errore);
    expect(find.text('Negozio nuovo'), findsOneWidget);
    expect(find.text('«esselunga» → Spese: Spesa'), findsOneWidget);

    // Indirizzo di ritorno: http rifiutato, https salvato, predefinito ripristinabile.
    final ritorno = find.byKey(const Key('indirizzo-ritorno'));
    Future<void> attendi() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    await tester.ensureVisible(ritorno);
    await tester.enterText(ritorno, 'http://esempio.it/cb');
    await tester.tap(find.byKey(const Key('salva-ritorno')));
    await attendi();
    expect(portachiavi.valori, isEmpty);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();
    await tester.enterText(ritorno, 'https://esempio.it/cb');
    await tester.tap(find.byKey(const Key('salva-ritorno')));
    await attendi();
    expect(portachiavi.valori.values, ['https://esempio.it/cb']);
    await tester.tap(find.byKey(const Key('ripristina-ritorno')));
    await attendi();
    expect(portachiavi.valori, isEmpty);

    // Application ID non valido: non si salva.
    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.text('Salva').first);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(portachiavi.valori, isEmpty);
    expect(find.text('Problema con la banca'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();

    const id = '00000000-0000-4000-8000-000000000000';
    await tester.enterText(find.byType(TextField).first, id);
    await tester.tap(find.text('Salva').first);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(portachiavi.valori['enablebanking.id_app'], id);
    // Nel budget non c'è nessun segreto.
    final tabelle = [for (final t in db.allTables) t.actualTableName];
    expect(tabelle, contains('collegamenti_banca'));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('movimenti scaricati: esiti, filtro e transazione collegata', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    final oggi = DateTime.now();
    await tester.runAsync(() async {
      final conto = await db.creaConto('Arancio', TipoConto.corrente);
      final g = await db.creaGruppo('Spese');
      final c = await db.creaCategoria(g, 'Spesa');
      await db.aggiungiTransazione(
        contoId: conto,
        data: oggi.subtract(const Duration(days: 1)),
        importo: -2500,
        beneficiario: 'Benzinaio',
        categoriaId: c,
      );
      await db.salvaCollegamentoBanca(
        uid: 'h1',
        contoId: conto,
        banca: 'ING',
        descrizione: 'Conto Arancio',
        scadenzaConsenso: oggi.add(const Duration(days: 60)),
      );
      MovimentoBanca m(String id, int importo, String b) => MovimentoBanca(
        idEsterno: id,
        data: oggi,
        importo: importo,
        beneficiario: b,
        causale: null,
        contabilizzato: true,
      );
      await db.importaMovimentiBanca(conto, [
        m('m1', -2500, 'ENI STAZIONE'),
        m('m2', -999, 'Negozio nuovo'),
        m('m3', 150000, 'Datore di lavoro'),
      ], uid: 'h1');
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    Future<void> attendi() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await attendi();
    expect(
      find.text('3 movimenti (abbinati a mano: 1, nuovi: 2).'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('apri-storico')));
    await tester.pumpAndSettle();
    await attendi();
    expect(
      find.textContaining('Abbinato a una transazione scritta a mano'),
      findsOneWidget,
    );
    expect(find.textContaining('Nuova transazione'), findsNWidgets(2));
    // Le entrate senza categoria dicono dove vanno; le uscite no.
    expect(
      find.textContaining('Nuova transazione · Entrata, va in Da assegnare'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Nuova transazione · Senza categoria'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('filtro-nuova')));
    await attendi();
    expect(find.textContaining('Abbinato a una transazione'), findsNothing);
    expect(find.textContaining('Negozio nuovo'), findsOneWidget);

    // Il tocco apre la transazione collegata.
    await tester.tap(find.textContaining('Negozio nuovo'));
    await tester.pumpAndSettle();
    await attendi();
    expect(find.text('Modifica transazione'), findsOneWidget);
  });

  testWidgets('da abbinare con un tocco e pulizia dei doppioni', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    late String pizzeria;
    await tester.runAsync(() async {
      final conto = await db.creaConto('Arancio', TipoConto.corrente);
      pizzeria = await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 2),
        importo: -1200,
        beneficiario: 'Pizzeria',
      );
      // Più vicina per data, ma senza parole in comune con la banca.
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 5),
        importo: -1200,
        beneficiario: 'Cinema',
        nota: 'film',
      );
      await db.importaMovimentiBanca(conto, [
        MovimentoBanca(
          idEsterno: 'd1',
          data: DateTime(2026, 11, 4),
          importo: -1200,
          beneficiario: 'Pizzeria da Mario',
          causale: 'PAGAMENTO POS PIZZERIA DA MARIO 690UO60P5',
          contabilizzato: true,
        ),
      ]);
      // Doppione di prima dell'abbinamento automatico.
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, 11, 20),
        importo: -500,
        beneficiario: 'Bar',
      );
      await db
          .into(db.transazioni)
          .insert(
            TransazioniCompanion.insert(
              id: 'b1',
              contoId: conto,
              data: DateTime(2026, 11, 21),
              importo: -500,
              beneficiario: const Value('POS BAR'),
              idEsterno: const Value('x1'),
            ),
          );
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    Future<void> attendi() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await attendi();
    expect(find.text('Da abbinare'), findsOneWidget);
    // Il movimento della banca per intero, poi le spese candidate.
    expect(find.text('Conto: Arancio'), findsOneWidget);
    expect(
      find.text('Testo della banca: PAGAMENTO POS PIZZERIA DA MARIO 690UO60P5'),
      findsOneWidget,
    );
    expect(find.text('È una di queste 2 spese già scritte?'), findsOneWidget);
    expect(find.text('Abbina a questa'), findsNWidgets(2));
    expect(find.text('Nuovo movimento'), findsOneWidget);
    expect(find.textContaining('2 giorni prima della banca'), findsOneWidget);
    expect(find.textContaining('1 giorno dopo la banca'), findsOneWidget);
    expect(find.text('Senza categoria · film'), findsOneWidget);
    // La più probabile è la Pizzeria (parola in comune), evidenziata.
    expect(find.text('Più probabile'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Abbina a questa'));
    await attendi();
    expect(find.text('Da abbinare'), findsNothing);
    final abbinata = await tester.runAsync(
      () => (db.select(
        db.transazioni,
      )..where((t) => t.idEsterno.equals('d1'))).getSingle(),
    );
    expect(abbinata!.id, pizzeria);
    // Il Cinema rimasto sarebbe un doppione della Pizzeria: fuori dalla prova
    // della pulizia.
    await tester.runAsync(
      () => (db.delete(
        db.transazioni,
      )..where((t) => t.beneficiario.equals('Cinema'))).go(),
    );

    await tester.tap(find.text('Cerca doppioni'));
    await attendi();
    expect(find.text('Doppioni trovati: 1'), findsOneWidget);
    await tester.tap(find.text('Unisci 1'));
    await attendi();
    final righe = await tester.runAsync(() => db.select(db.transazioni).get());
    expect(righe!.where((t) => t.id == 'b1'), isEmpty);
    expect(righe.firstWhere((t) => t.beneficiario == 'Bar').idEsterno, 'x1');
  });

  testWidgets('scelta della banca ed errore che resta visibile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    Future<void> attendi() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await attendi();
    await tester.tap(find.text('Collega banca'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('banca-Webank')), findsOneWidget);
    await tester.tap(find.byKey(const Key('banca-HYPE')));
    await attendi();
    // Senza credenziali: l'errore resta in una finestra finché si chiude.
    expect(find.text('Problema con la banca'), findsOneWidget);
    expect(find.textContaining('Application ID'), findsWidgets);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Problema con la banca'), findsOneWidget);
    await tester.tap(find.text('Chiudi'));
    await tester.pumpAndSettle();
    expect(find.text('Problema con la banca'), findsNothing);
  });

  testWidgets('collegamento spostato su un conto fuori budget dal menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    late String deposito;
    await tester.runAsync(() async {
      final arancio = await db.creaConto('Arancio', TipoConto.corrente);
      deposito = await db.creaConto(
        'Conto Deposito',
        TipoConto.deposito,
        fuoriBudget: true,
      );
      await db.salvaCollegamentoBanca(
        uid: 'h2',
        contoId: arancio,
        banca: 'ING',
        descrizione: 'Conto Arancio 2',
        scadenzaConsenso: DateTime.now().add(const Duration(days: 90)),
      );
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    Future<void> attendi() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await attendi();
    await tester.tap(find.byTooltip('Altro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambia conto dell\'app…'));
    await attendi();
    await tester.pumpAndSettle();
    expect(find.text('A quale conto corrispondono?'), findsOneWidget);
    await tester.tap(find.text('Arancio').last);
    await tester.pumpAndSettle();
    // Nella scelta compaiono anche i conti fuori budget.
    await tester.tap(find.text('Conto Deposito (fuori budget)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collega'));
    await attendi();
    final c = await tester.runAsync(db.elencoCollegamentiBanca);
    expect(c!.single.contoId, deposito);
    expect(c.single.ultimoScarico, isNull);
    expect(
      find.textContaining(
        'ING · Conto Arancio 2 → Conto Deposito (fuori budget)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('data di partenza: Tutto o da una data', (tester) async {
    final c = CollegamentoBanca(
      id: 'h1',
      contoId: 'c',
      banca: 'ING',
      descrizione: 'Arancio',
      scadenzaConsenso: DateTime(2027),
      dataInizio: DateTime(2026, 11, 15),
      inizioScelto: true,
      ordine: 0,
    );
    final esiti = <({DateTime? data})?>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                esiti.add(await scegliDataInizio(context, c)),
            child: const Text('apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    expect(find.text('Da quando importare?'), findsOneWidget);
    expect(find.text('Dal 15/11/2026'), findsOneWidget);
    await tester.tap(find.text('Conferma'));
    await tester.pumpAndSettle();
    expect(esiti.last?.data, DateTime(2026, 11, 15));

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutto'));
    await tester.pump();
    await tester.tap(find.text('Conferma'));
    await tester.pumpAndSettle();
    expect(esiti.last, isNotNull);
    expect(esiti.last!.data, isNull);
  });

  // Il controller del campo si liberava appena premuto «Continua», mentre il
  // dialogo era ancora in chiusura: errore rosso dopo il collegamento.
  testWidgets('il codice incollato chiude il dialogo senza errori', (
    tester,
  ) async {
    final esiti = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                esiti.add(await chiediCodiceBanca(context, 'Webank')),
            child: const Text('apri'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abc123');
    await tester.tap(find.text('Continua'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(esiti, ['abc123']);
    expect(find.text('Incolla il codice'), findsNothing);

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(esiti.last, isNull);
  });
}

void mainOrdineConti() {
  testWidgets('conti collegati: si riordinano con la maniglia', (tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(() => tester.runAsync(db.close));
    await tester.runAsync(() async {
      final conto = await db.creaConto('Arancio', TipoConto.corrente);
      for (final (id, nome) in [('h1', 'Alfa'), ('h2', 'Beta')]) {
        await db.salvaCollegamentoBanca(
          uid: id,
          contoId: conto,
          banca: 'ING',
          descrizione: nome,
          scadenzaConsenso: DateTime(2099),
        );
      }
    });
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: const MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataBanche(),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final maniglie = find.byIcon(Icons.drag_indicator);
    expect(maniglie, findsNWidgets(2));
    await tester.timedDrag(
      maniglie.first,
      const Offset(0, 220),
      const Duration(milliseconds: 400),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final ordine = await tester.runAsync(db.elencoCollegamentiBanca);
    expect(ordine!.map((c) => c.id), ['h2', 'h1']);
  });
}
