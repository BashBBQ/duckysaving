// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/importa/schermata_importa.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/tema.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'foglio_test.dart' show pianoFinto, xlsxFinto;
import 'ynab4_test.dart' show budgetCompletoFinto, budgetFinto, registroFinto;

void main() {
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  void finestra(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('al primo avvio si apre l\'importazione da YNAB 4', (
    tester,
  ) async {
    finestra(tester);
    await tester.pumpWidget(DuckySavingApp(db: db));
    await attendi(tester);
    await tester.tap(find.text('Importa da YNAB 4'));
    await attendi(tester);
    expect(find.text('Da YNAB 4 (YNAB classic)'), findsOneWidget);
  });

  testWidgets('la schermata e il riepilogo parlano inglese', (tester) async {
    finestra(tester);
    await tester.runAsync(() => caricaDatiEsempio(db));
    final stato = StatoApp(db);
    addTearDown(stato.dispose);
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: temaDuckySaving(),
          home: SchermataImporta(
            scegliFile: () async => [
              (nome: 'Budget.csv', testo: budgetFinto),
              (nome: 'Register.csv', testo: registroFinto),
            ],
          ),
        ),
      ),
    );
    expect(find.text('From a spreadsheet'), findsOneWidget);
    await tester.tap(find.text('Choose the files…'));
    await attendi(tester);
    expect(find.text('What will be imported'), findsOneWidget);
    expect(
      find.text('• 2 accounts in the budget and 1 off budget (Risparmio)'),
      findsOneWidget,
    );
    expect(find.text('• 1 empty account, imported as closed'), findsOneWidget);
    expect(find.text('Import this data'), findsOneWidget);
  });

  testWidgets('si scelgono i file, si vede il riepilogo e si importa', (
    tester,
  ) async {
    finestra(tester);
    await tester.runAsync(() => caricaDatiEsempio(db));
    final stato = StatoApp(db);
    addTearDown(stato.dispose);
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: temaDuckySaving(),
          home: SchermataImporta(
            scegliFile: () async => [
              (nome: 'Budget.csv', testo: budgetFinto),
              (nome: 'Register.csv', testo: registroFinto),
              (nome: 'Budget.yfull', testo: budgetCompletoFinto),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Scegli i file…'));
    await attendi(tester);
    expect(find.text('Register.csv'), findsOneWidget);
    expect(find.text('Budget.csv'), findsOneWidget);
    expect(
      find.text('• 2 conti nel budget e 1 fuori budget (Risparmio)'),
      findsOneWidget,
    );
    expect(find.text('• 1 conto vuoto, importato come chiuso'), findsOneWidget);
    expect(find.text('• 5 assegnazioni in 3 mesi'), findsOneWidget);
    expect(find.text('Budget.yfull'), findsOneWidget);
    expect(
      find.textContaining(
        '• 6 ricorrenti dalle transazioni programmate, di '
        'cui 1 con importo variabile',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Importa questi dati'));
    await tester.pump();
    await tester.tap(find.text('Importa questi dati'));
    await attendi(tester);
    expect(find.text('Sostituire i dati attuali?'), findsOneWidget);
    await tester.tap(find.text('Sostituisci e importa'));
    await attendi(tester);

    final conti = await tester.runAsync(() => db.select(db.conti).get());
    expect(conti!.map((c) => c.nome), contains('Risparmio'));
    final ricorrenti = await tester.runAsync(() => db.elencoRicorrenze());
    expect(ricorrenti, hasLength(6));
    expect(stato.sezione, Sezione.budget);
  });

  group('«Sostituisci e importa» salva prima una copia', () {
    late Directory cartella;
    late ArchivioBudget archivio;
    late VoceBudget voce;

    Future<void> sostituisci(
      WidgetTester tester, {
      bool bloccaCopie = false,
    }) async {
      finestra(tester);
      await tester.runAsync(() async {
        cartella = await Directory.systemTemp.createTemp('importa');
        archivio = ArchivioBudget(cartella, apriDatabase: (file, chiave) => db);
        voce = await archivio.daAprire();
        await caricaDatiEsempio(db);
        // Un file al posto della cartella delle copie: salvarle è impossibile.
        if (bloccaCopie) {
          File('${cartella.path}/backup/${voce.file}/copie')
              .createSync(recursive: true);
        }
      });
      addTearDown(() => cartella.delete(recursive: true));
      final stato = StatoApp(db, archivio: archivio, budget: voce);
      addTearDown(stato.dispose);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: temaDuckySaving(),
            home: SchermataImporta(
              scegliFile: () async => [
                (nome: 'Budget.csv', testo: budgetFinto),
                (nome: 'Register.csv', testo: registroFinto),
                (nome: 'Budget.yfull', testo: budgetCompletoFinto),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('Scegli i file…'));
      await attendi(tester);
      await tester.ensureVisible(find.text('Importa questi dati'));
      await tester.pump();
      await tester.tap(find.text('Importa questi dati'));
      await attendi(tester);
      await tester.tap(find.text('Sostituisci e importa'));
      await attendi(tester);
    }

    testWidgets('la copia c\'è', (tester) async {
      await sostituisci(tester);
      expect(await tester.runAsync(() => archivio.copie(voce)), hasLength(1));
    });

    testWidgets('se la copia fallisce non si sostituisce', (tester) async {
      await sostituisci(tester, bloccaCopie: true);
      final conti = await tester.runAsync(() => db.select(db.conti).get());
      expect(conti!.map((c) => c.nome), isNot(contains('Risparmio')));
      expect(find.textContaining('Importazione non riuscita'), findsOneWidget);
    });
  });

  testWidgets('un file sbagliato viene segnalato', (tester) async {
    finestra(tester);
    final stato = StatoApp(db);
    addTearDown(stato.dispose);
    await tester.pumpWidget(
      AmbitoStato(
        stato: stato,
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SchermataImporta(
            scegliFile: () async => [(nome: 'spese.csv', testo: 'a,b\n1,2\n')],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Scegli i file…'));
    await attendi(tester);
    expect(find.textContaining('non sembra un file esportato'), findsOneWidget);
    expect(find.text('Importa questi dati'), findsNothing);
  });

  group('da foglio di calcolo', () {
    Future<void> tocca(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
    }

    Future<StatoApp> apri(
      WidgetTester tester, {
      Future<FileFoglio?> Function()? scegliFoglio,
      Future<Uint8List> Function(String)? scaricaGoogle,
      Future<bool> Function(Uint8List)? salvaModello,
    }) async {
      finestra(tester);
      await tester.runAsync(() => caricaDatiEsempio(db));
      final stato = StatoApp(db);
      addTearDown(stato.dispose);
      await tester.pumpWidget(
        AmbitoStato(
          stato: stato,
          child: MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: delegatiLocalizzazione,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: temaDuckySaving(),
            home: SchermataImporta(
              scegliFoglio: scegliFoglio ?? () async => null,
              scaricaGoogle:
                  scaricaGoogle ??
                  (_) async => throw FoglioNonValido((_) => 'no'),
              salvaModello: salvaModello ?? (_) async => true,
            ),
          ),
        ),
      );
      await attendi(tester);
      return stato;
    }

    Future<void> scegliVoce(
      WidgetTester tester,
      String chiave,
      String voce,
    ) async {
      await tocca(tester, find.byKey(ValueKey(chiave)));
      await attendi(tester);
      await tester.tap(find.text(voce).last);
      await attendi(tester);
    }

    testWidgets('il piano del budget con i gruppi dalla colonna C', (
      tester,
    ) async {
      final stato = await apri(
        tester,
        scegliFoglio: () async => (
          nome: 'Budget esempio.xlsx',
          byte: xlsxFinto({'Foglio1': pianoFinto}),
        ),
      );
      await tocca(tester, find.text('Scegli un file…').last);
      await attendi(tester);
      expect(find.text('Budget esempio.xlsx'), findsOneWidget);
      expect(find.text('Piano del budget'), findsOneWidget);
      expect(
        find.text('• 7 categorie, 1 già presenti e 6 nuove'),
        findsOneWidget,
      );
      expect(find.text('Gruppi nuovi: Importate'), findsNothing);
      await scegliVoce(tester, 'colonna-0-budget-gruppo', 'C · Monthly');
      expect(
        find.text(
          '• Gruppi nuovi: MONTHLY 60%, FUN STUFF 20%, SAVING GOAL 10%',
        ),
        findsOneWidget,
      );
      final mese = Mese.di(DateTime.now());
      expect(
        find.text('• Totale assegnato in ${mese.nome}: 717,66 €'),
        findsOneWidget,
      );
      await tocca(tester, find.text('Importa il piano (7 categorie)'));
      await attendi(tester);
      expect(stato.sezione, Sezione.budget);
      final gruppi = await tester.runAsync(
        () => db.select(db.gruppiCategorie).get(),
      );
      expect(
        gruppi!.map((g) => g.nome),
        containsAll(['MONTHLY 60%', 'FUN STUFF 20%', 'SAVING GOAL 10%']),
      );
      final assegnazioni = await tester.runAsync(
        () => (db.select(
          db.assegnazioni,
        )..where((a) => a.mese.equals(mese.chiave))).get(),
      );
      expect(
        assegnazioni!.fold(0, (s, a) => s + a.importo),
        greaterThanOrEqualTo(71766),
      );
    });

    testWidgets('le transazioni già presenti non sono scelte', (tester) async {
      final stato = await apri(
        tester,
        scegliFoglio: () async => (
          nome: 'movimenti.csv',
          byte: Uint8List.fromList(
            utf8.encode(
              'Data;Descrizione;Importo\n'
              '01/12/2026;Libreria;-15,00\n'
              '01/12/2026;Libreria;-15,00\n',
            ),
          ),
        ),
      );
      await tocca(tester, find.text('Scegli un file…').last);
      await attendi(tester);
      expect(find.text('Importa 2 transazioni'), findsOneWidget);
      await tocca(tester, find.text('Importa 2 transazioni'));
      await attendi(tester);
      expect(stato.sezione, Sezione.transazioni);
      final conto = stato.contoId!;
      final righe = await tester.runAsync(() => db.registroConto(conto));
      expect(
        righe!.where((r) => r.transazione.beneficiario == 'Libreria'),
        hasLength(2),
      );
    });

    testWidgets('un foglio Google non condiviso viene segnalato', (
      tester,
    ) async {
      String? chiesto;
      await apri(
        tester,
        scaricaGoogle: (link) async {
          chiesto = link;
          throw FoglioNonValido((l) => l.impErrGoogleNonDato);
        },
      );
      await tester.enterText(
        find.byType(TextField),
        'https://docs.google.com/spreadsheets/d/abc/edit',
      );
      await tocca(tester, find.text('Apri'));
      await attendi(tester);
      expect(chiesto, 'https://docs.google.com/spreadsheets/d/abc/edit');
      expect(
        find.textContaining('Google non ha dato il foglio'),
        findsOneWidget,
      );
    });

    testWidgets('si scarica il modello da compilare', (tester) async {
      Uint8List? salvato;
      await apri(
        tester,
        salvaModello: (byte) async {
          salvato = byte;
          return true;
        },
      );
      await tocca(tester, find.text('Scarica il modello da compilare'));
      await attendi(tester);
      expect(leggiXlsx(salvato!).first.nome, 'Budget');
      expect(find.text('Modello salvato.'), findsOneWidget);
    });
  });
}
