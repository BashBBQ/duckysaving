// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart'
    show DatabaseDuckySaving, TipoConto;
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/importa/schermata_importa.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget_test.dart' show archivioIn;
import '../importa/ynab4_test.dart' show budgetFinto, registroFinto;

void main() {
  late Directory cartella;
  late ArchivioBudget archivio;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('duckysaving');
    archivio = archivioIn(cartella);
  });
  tearDown(() {
    // Su Windows l'app lascia il file del database aperto fino alla chiusura
    // del processo (errno 32): la cartella temporanea resta al sistema.
    try {
      cartella.deleteSync(recursive: true);
    } on FileSystemException {
      // ignorato
    }
  });

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Avvia l'app sul primo budget, con i dati di esempio, e ne restituisce
  /// il database.
  Future<DatabaseDuckySaving> avvia(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final primo = (await tester.runAsync(archivio.daAprire))!;
    final db = archivio.apri(primo);
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(
      DuckySavingApp(
        db: db,
        archivio: archivio,
        budget: primo,
        mese: meseEsempio,
      ),
    );
    await attendi(tester);
    return db;
  }

  Future<bool> aperto(WidgetTester tester, DatabaseDuckySaving db) async =>
      (await tester.runAsync(() async {
        try {
          await db.customSelect('SELECT 1').get();
          return true;
        } on Object {
          return false;
        }
      }))!;

  /// Chiude l'app e lascia finire la chiusura dei database.
  Future<void> chiudi(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('nuovo anno: crea il budget e lo apre', (tester) async {
    final db = await avvia(tester);
    final conti = (await tester.runAsync(db.saldiConti))!.length;

    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni'));
    await attendi(tester);
    await tester.tap(find.text('Nuovo anno da questo budget'));
    await attendi(tester);
    expect(find.textContaining('Le banche collegate non si copiano'), findsOne);
    expect(find.text('Nessun mese (solo riporto)'), findsOne);

    await tester.tap(find.text('Crea e apri'));
    await attendi(tester);

    final voci = (await tester.runAsync(archivio.elenco))!;
    final nome = '$nomePrimoBudget ${DateTime.now().year + 1}';
    expect(voci.map((v) => v.nome), contains(nome));
    expect(find.text(nome), findsWidgets);
    await chiudi(tester);

    final nuovo = archivio.apri(voci.firstWhere((v) => v.nome == nome));
    expect((await tester.runAsync(nuovo.saldiConti))!, hasLength(conti));
    await tester.runAsync(nuovo.close);
  });

  testWidgets('si crea un nuovo budget e si torna al primo', (tester) async {
    await avvia(tester);
    expect(find.text(nomePrimoBudget), findsOneWidget);
    expect(find.text('Conto corrente'), findsWidgets);

    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    expect(find.text('I miei budget'), findsOneWidget);
    await tester.tap(find.text('Nuovo budget'));
    await attendi(tester);
    await tester.enterText(find.byType(TextField), 'Casa al mare');
    await tester.tap(find.text('Crea e apri'));
    await attendi(tester);

    // Il nuovo budget è vuoto: si parte dal benvenuto.
    expect(find.text('Benvenuto in DuckySaving'), findsOneWidget);
    expect(find.text('Budget "Casa al mare"'), findsOneWidget);
    await tester.tap(find.text('Inizia da zero'));
    await attendi(tester);
    expect(find.text('Casa al mare'), findsOneWidget);
    expect(find.text('Conto corrente'), findsNothing);

    await tester.tap(find.text('Casa al mare'));
    await attendi(tester);
    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    expect(find.text('Conto corrente'), findsWidgets);
    expect((await tester.runAsync(archivio.daAprire))!.nome, nomePrimoBudget);
    await chiudi(tester);
  });

  testWidgets('YNAB si importa in un nuovo budget senza toccare il primo', (
    tester,
  ) async {
    await avvia(tester);
    // Si apre la schermata con i file già scelti.
    final navigatore = tester.state<NavigatorState>(find.byType(Navigator));
    navigatore.push(
      MaterialPageRoute<void>(
        builder: (_) => SchermataImporta(
          scegliFile: () async => [
            (nome: 'Budget.csv', testo: budgetFinto),
            (nome: 'Register.csv', testo: registroFinto),
          ],
        ),
      ),
    );
    await attendi(tester);
    await tester.tap(find.text('Scegli i file…'));
    await attendi(tester);
    await tester.tap(find.text('Importa questi dati'));
    await attendi(tester);
    expect(find.text('Questo budget ha già dei dati'), findsOneWidget);
    await tester.tap(find.text('Importa in un nuovo budget'));
    await attendi(tester);
    await tester.tap(find.text('Crea e importa'));
    await attendi(tester);

    expect(find.text('Da YNAB 4'), findsOneWidget);
    expect(find.text('Risparmio'), findsWidgets);

    final voci = (await tester.runAsync(archivio.elenco))!;
    expect(voci.map((v) => v.nome), ['Da YNAB 4', nomePrimoBudget]);
    await chiudi(tester);
    // Il primo budget ha ancora i dati di esempio.
    final db = archivio.apri(voci.last);
    final conti = (await tester.runAsync(() => db.select(db.conti).get()))!;
    await tester.runAsync(db.close);
    expect(conti.map((c) => c.nome), contains('Conto corrente'));
    expect(conti.map((c) => c.nome), isNot(contains('Risparmio')));
  });

  testWidgets('un backup si apre come budget nuovo', (tester) async {
    await avvia(tester);
    // All'avvio l'app ha fatto il backup del giorno.
    final primo = (await tester.runAsync(archivio.daAprire))!;
    final giorni = (await tester.runAsync(
      () => archivio.backupDisponibili(primo),
    ))!;
    expect(giorni, hasLength(1));

    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni'));
    await attendi(tester);
    await tester.tap(find.text('Apri un backup'));
    await attendi(tester);
    final data = find.textContaining('/${giorni.single.year}');
    expect(data, findsOneWidget);
    await tester.tap(data);
    await attendi(tester);
    expect(find.textContaining('(backup del'), findsOneWidget);
    expect(find.text('Conto corrente'), findsWidgets);
    await chiudi(tester);
  });

  testWidgets('dal menu del budget aperto si salva una copia', (tester) async {
    await avvia(tester);
    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni'));
    await attendi(tester);
    await tester.tap(find.text('Copie del budget (salva o ripristina)'));
    await attendi(tester);
    expect(find.text('Non ci sono ancora copie.'), findsOneWidget);
    await tester.tap(find.text('Salva una copia ora'));
    await attendi(tester);
    expect(find.textContaining('Copia salvata:'), findsOneWidget);
    expect(find.text('Ripristina'), findsOneWidget);
    await chiudi(tester);
  });

  testWidgets('cambiando budget due volte di seguito il vecchio database si '
      'chiude solo a finestre chiuse', (tester) async {
    await tester.runAsync(() => archivio.crea('Secondo'));
    final primo = await avvia(tester);

    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await tester.tap(find.text('Secondo'));
    // Si attende l'apertura del nuovo budget senza far avanzare l'animazione
    // di uscita di "I miei budget": il vecchio database deve restare aperto.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(Duration.zero);
      if (find.text('Budget "Secondo"').evaluate().isNotEmpty) break;
    }
    expect(find.text('Budget "Secondo"'), findsOneWidget);
    expect(find.text('Nuovo budget'), findsOneWidget);
    // Il tempo passa ma l'animazione è ferma (nessun fotogramma): un'attesa
    // fissa chiuderebbe il database sotto la finestra ancora visibile.
    await tester.binding.delayed(const Duration(seconds: 3));
    expect(await aperto(tester, primo), isTrue);

    await attendi(tester);
    expect(find.text('Nuovo budget'), findsNothing);
    expect(await aperto(tester, primo), isFalse);

    // Subito dopo, di nuovo al primo budget.
    await tester.tap(find.text('Inizia da zero'));
    await attendi(tester);
    await tester.tap(find.text('Secondo'));
    await attendi(tester);
    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    expect(find.text('Conto corrente'), findsWidgets);
    expect(tester.takeException(), isNull);
    await chiudi(tester);
  });

  testWidgets('se il backup del giorno fallisce, un avviso non bloccante', (
    tester,
  ) async {
    // Un file al posto della cartella dei backup: crearla non è possibile.
    File('${cartella.path}/backup').writeAsStringSync('non è una cartella');
    await avvia(tester);
    expect(find.textContaining('Il backup di oggi non è riuscito'), findsOne);
    // L'app resta usabile.
    expect(find.text('Conto corrente'), findsWidgets);
    expect(tester.takeException(), isNull);
    await chiudi(tester);
  });

  testWidgets('password attuale sbagliata: la sincronizzazione riparte', (
    tester,
  ) async {
    final db = await avvia(tester);
    final radice = Directory('${cartella.path}/condivisa')..createSync();
    final stato = StatoApp.leggi(tester.element(find.byType(Navigator).first));
    await tester.runAsync(() async {
      await RegistroSinc(db).attiva(radice.path);
      await stato.avviaSinc();
    });

    Future<void> scegli(String voce) async {
      await tester.tap(find.byTooltip('Altre azioni'));
      await attendi(tester);
      await tester.tap(find.textContaining(voce));
      await attendi(tester);
    }

    // La chiave si deriva in un altro isolato: tempo vero, non fotogrammi.
    Future<void> attendiFinche(bool Function() fatto) async {
      for (var i = 0; i < 100 && !fatto(); i++) {
        await attendi(tester);
      }
      await attendi(tester);
    }

    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await scegli('Proteggi');
    await tester.enterText(find.byType(TextField).at(0), 'password-giusta');
    await tester.enterText(find.byType(TextField).at(1), 'password-giusta');
    await tester.tap(find.widgetWithText(FilledButton, 'Proteggi'));
    await attendiFinche(() => find.byType(TextField).evaluate().isEmpty);
    final protetto = StatoApp.leggi(
      tester.element(find.byType(Navigator).first),
    );
    expect(protetto.sinc, isNotNull);

    await scegli('Togli la password');
    await tester.enterText(find.byType(TextField), 'sbagliata');
    await tester.tap(find.widgetWithText(FilledButton, 'Togli la password'));
    await attendiFinche(
      () => find.text('Password errata.').evaluate().isNotEmpty,
    );
    expect(find.text('Password errata.'), findsOneWidget);
    expect(protetto.sinc, isNotNull);
    await tester.runAsync(protetto.fermaSinc);
    await chiudi(tester);
  });

  /// Un secondo budget condiviso in una cartella del disco.
  Future<({VoceBudget voce, Directory radice, String id})> condiviso(
    WidgetTester tester,
  ) async {
    final radice = Directory('${cartella.path}/condivisa')..createSync();
    final r = (await tester.runAsync(() async {
      final voce = await archivio.crea('Secondo');
      final db = archivio.apri(voce);
      await db.creaConto('Cassa', TipoConto.contanti);
      final registro = RegistroSinc(db);
      final info = await registro.attiva(radice.path);
      await registro.invia(CartellaLocale(radice.path), nomeBudget: voce.nome);
      await db.close();
      return (voce: voce, id: info.budgetId!);
    }))!;
    return (voce: r.voce, radice: radice, id: r.id);
  }

  Future<void> chiediElimina(WidgetTester tester) async {
    await tester.tap(find.text(nomePrimoBudget));
    await attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni').last);
    await attendi(tester);
    await tester.tap(find.text('Elimina'));
    await attendi(tester);
  }

  Future<void> conferma(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
    await attendi(tester);
  }

  const spunta = 'Elimina anche dalla cartella condivisa';

  testWidgets('eliminando, la cartella condivisa resta se non si sceglie', (
    tester,
  ) async {
    await avvia(tester);
    final c = await condiviso(tester);
    final sotto = Directory('${c.radice.path}/${c.id}_secondo');
    final file = sotto.existsSync()
        ? sotto
        : Directory('${c.radice.path}/${c.id}');
    final prima = file.listSync().length;
    await chiediElimina(tester);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    await conferma(tester);
    expect(find.text('Secondo'), findsNothing);
    expect(file.listSync(), hasLength(prima));
    await chiudi(tester);
  });

  testWidgets('con la spunta il budget va via anche dalla cartella', (
    tester,
  ) async {
    await avvia(tester);
    final c = await condiviso(tester);
    await chiediElimina(tester);
    await tester.tap(find.text(spunta));
    await tester.pump();
    await conferma(tester);
    // Ogni operazione sui file della cartella chiede un giro di attesa.
    for (var i = 0; i < 6; i++) {
      await attendi(tester);
    }
    expect(find.text('Secondo'), findsNothing);
    final rimasti = c.radice
        .listSync(recursive: true)
        .whereType<File>()
        .toList();
    expect(rimasti.single.path, endsWith('budget.json'));
    expect(rimasti.single.readAsStringSync(), contains('"eliminato":true'));
    expect(rimasti.single.readAsStringSync(), isNot(contains('Secondo')));
    await chiudi(tester);
  });

  testWidgets('se la cartella non si raggiunge il budget resta', (
    tester,
  ) async {
    await avvia(tester);
    final c = await condiviso(tester);
    c.radice.deleteSync(recursive: true);
    await chiediElimina(tester);
    await tester.tap(find.text(spunta));
    await tester.pump();
    await conferma(tester);
    expect(
      find.textContaining('Non sono riuscito a eliminare'),
      findsOneWidget,
    );
    expect(find.text('Secondo'), findsOneWidget);
    expect(File('${cartella.path}/${c.voce.file}.sqlite').existsSync(), isTrue);
    await chiudi(tester);
  });

  testWidgets('con un altro budget sulla stessa cartella niente spunta', (
    tester,
  ) async {
    await avvia(tester);
    final c = await condiviso(tester);
    await tester.runAsync(() async {
      final doppio = await archivio.crea('Doppio');
      final db = archivio.apri(doppio);
      await RegistroSinc(db).attiva(c.radice.path, budgetId: c.id);
      await db.close();
    });
    await chiediElimina(tester);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.textContaining('usa anche "Doppio"'), findsOneWidget);
    await chiudi(tester);
  });

  testWidgets('senza condivisione la spunta non c\'è', (tester) async {
    await avvia(tester);
    await tester.runAsync(() => archivio.crea('Secondo'));
    await chiediElimina(tester);
    expect(find.text('Eliminare "Secondo"?'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
    await conferma(tester);
    expect(find.text('Secondo'), findsNothing);
    await chiudi(tester);
  });

  /// Avvia l'app su [voce], condiviso e poi eliminato dalla cartella da un
  /// altro dispositivo.
  Future<void> avviaEliminato(
    WidgetTester tester,
    VoceBudget voce,
    Directory radice,
    String id,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => RegistroSinc.eliminaCondiviso(CartellaLocale(radice.path), id),
    );
    await tester.pumpWidget(
      DuckySavingApp(db: archivio.apri(voce), archivio: archivio, budget: voce),
    );
    for (var i = 0; i < 4; i++) {
      await attendi(tester);
    }
  }

  const togli = 'Elimina da questo dispositivo';

  Future<void> toccaTogli(WidgetTester tester) async {
    await tester.tap(find.text(togli));
    await attendi(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
    for (var i = 0; i < 4; i++) {
      await attendi(tester);
    }
  }

  testWidgets('un budget eliminato altrove si toglie dall\'avviso', (
    tester,
  ) async {
    final primo = (await tester.runAsync(archivio.daAprire))!;
    final c = await condiviso(tester);
    await avviaEliminato(tester, c.voce, c.radice, c.id);
    expect(find.textContaining('è stato eliminato'), findsOneWidget);
    await toccaTogli(tester);
    expect(find.text(togli), findsNothing);
    expect(
      File('${cartella.path}/${c.voce.file}.sqlite').existsSync(),
      isFalse,
    );
    final voci = (await tester.runAsync(archivio.elenco))!;
    expect(voci.single.id, primo.id);
    await chiudi(tester);
  });

  testWidgets('un budget eliminato altrove si può condividere di nuovo', (
    tester,
  ) async {
    final c = await condiviso(tester);
    await avviaEliminato(tester, c.voce, c.radice, c.id);
    await tester.tap(find.text('Condividi di nuovo'));
    await attendi(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Condividi'));
    for (var i = 0; i < 6; i++) {
      await attendi(tester);
    }
    expect(find.textContaining('è stato eliminato'), findsNothing);
    final trovati = (await tester.runAsync(
      () => RegistroSinc.budgetCondivisi(CartellaLocale(c.radice.path)),
    ))!;
    expect(trovati.single.nome, 'Secondo');
    expect(trovati.single.id, isNot(c.id));
    await chiudi(tester);
  });

  testWidgets('se era l\'unico budget, ne resta uno nuovo e vuoto', (
    tester,
  ) async {
    final primo = (await tester.runAsync(archivio.daAprire))!;
    final c = await condiviso(tester);
    await tester.runAsync(() => archivio.elimina(primo));
    await avviaEliminato(tester, c.voce, c.radice, c.id);
    await toccaTogli(tester);
    final voci = (await tester.runAsync(archivio.elenco))!;
    expect(voci.single.id, isNot(c.voce.id));
    expect(voci.single.nome, nomePrimoBudget);
    expect(
      File('${cartella.path}/${c.voce.file}.sqlite').existsSync(),
      isFalse,
    );
    await chiudi(tester);
  });
}
