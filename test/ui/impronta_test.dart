// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/impronta.dart';
import 'package:duckysaving/ui/password.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/archivio_budget_test.dart' show archivioIn;

/// Un telefono con l'impronta, in memoria. [esito] decide cosa succede alla
/// prossima richiesta.
class _ImprontaFinta implements SbloccoImpronta {
  final chiavi = <String, Uint8List>{};
  int richieste = 0;

  /// `null` = impronta giusta; falso = annullata; altrimenti l'errore.
  Object? esito;

  @override
  Future<bool> disponibile() async => true;

  @override
  Future<bool> attiva(String id) async => chiavi.containsKey(id);

  @override
  Future<bool> salva(String id, Uint8List chiave, TestiImpronta testi) async {
    chiavi[id] = chiave;
    return true;
  }

  @override
  Future<Uint8List?> leggi(String id, TestiImpronta testi) async {
    richieste++;
    final e = esito;
    if (e == false) return null;
    if (e != null) throw e;
    return chiavi[id];
  }

  @override
  Future<void> togli(String id) async => chiavi.remove(id);
}

void main() {
  late Directory cartella;
  late ArchivioBudget archivio;
  late _ImprontaFinta impronta;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('duckysaving');
    archivio = archivioIn(cartella);
    sbloccoImpronta = impronta = _ImprontaFinta();
  });
  tearDown(() {
    sbloccoImpronta = const SbloccoImprontaNullo();
    try {
      cartella.deleteSync(recursive: true);
    } on FileSystemException {
      // ignorato
    }
  });

  /// Lascia finire il lavoro vero (Argon2id in un altro isolate).
  Future<void> attendi(WidgetTester tester, bool Function() finito) async {
    for (var i = 0; i < 1200 && !finito(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<(VoceBudget, DatabaseDuckySaving, Uint8List)> protetto(
    WidgetTester tester,
  ) async => (await tester.runAsync(() async {
    final casa = await archivio.crea('Casa');
    final db = archivio.apri(casa);
    await db.creaConto('Cassa', TipoConto.contanti);
    return (casa, db, await archivio.proteggi(casa, db, 'password-giusta'));
  }))!;

  testWidgets('all\'avvio l\'impronta apre il budget senza password', (
    tester,
  ) async {
    final (casa, prima, chiave) = await protetto(tester);
    await tester.runAsync(prima.close);
    impronta.chiavi[casa.id] = chiave;
    DatabaseDuckySaving? db;
    await tester.pumpWidget(
      SbloccoAvvio(archivio: archivio, budget: casa, apri: (_, d, _) => db = d),
    );
    await attendi(tester, () => db != null);
    expect(impronta.richieste, 1);
    await tester.runAsync(() async {
      expect(await db!.select(db!.conti).get(), hasLength(1));
      await db!.close();
    });
  });

  testWidgets('annullata resta la password, e si può riprovare', (
    tester,
  ) async {
    final (casa, prima, chiave) = await protetto(tester);
    await tester.runAsync(prima.close);
    impronta
      ..chiavi[casa.id] = chiave
      ..esito = false;
    DatabaseDuckySaving? db;
    await tester.pumpWidget(
      SbloccoAvvio(archivio: archivio, budget: casa, apri: (_, d, _) => db = d),
    );
    await tester.pump();
    await tester.pump();
    expect(db, isNull);
    expect(find.byType(CampoPassword), findsOneWidget);

    impronta.esito = const ErroreImpronta('Troppi tentativi');
    await tester.tap(find.text('Usa l\'impronta'));
    await tester.pump();
    await tester.pump();
    expect(
      find.text('L\'impronta non ha funzionato: Troppi tentativi'),
      findsOneWidget,
    );

    impronta.esito = null;
    await tester.tap(find.text('Usa l\'impronta'));
    await attendi(tester, () => db != null);
    expect(db, isNotNull);
    await tester.runAsync(db!.close);
  });

  testWidgets('una chiave che non è più quella del budget si butta', (
    tester,
  ) async {
    final (casa, prima, _) = await protetto(tester);
    await tester.runAsync(prima.close);
    impronta.chiavi[casa.id] = Uint8List(32);
    var aperto = false;
    await tester.pumpWidget(
      SbloccoAvvio(
        archivio: archivio,
        budget: casa,
        apri: (_, _, _) => aperto = true,
      ),
    );
    await attendi(tester, () => impronta.chiavi.isEmpty);
    await tester.pump();
    await tester.pump();
    expect(aperto, isFalse);
    expect(impronta.chiavi, isEmpty);
    expect(find.textContaining('non vale più'), findsOneWidget);
    expect(find.text('Usa l\'impronta'), findsNothing);
  });

  testWidgets('si attiva con la password, sblocca il blocco automatico e si '
      'toglie', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var ora = DateTime(2026, 12, 24, 10);
    final (casa, db, chiave) = await protetto(tester);
    await tester.pumpWidget(
      DuckySavingApp(
        db: db,
        archivio: archivio,
        budget: casa,
        chiave: chiave,
        bloccoAutomatico: true,
        adesso: () => ora,
      ),
    );
    await attendi(tester, () => find.text('Casa').evaluate().isNotEmpty);

    Future<void> menu() async {
      await tester.tap(find.text('Casa').first);
      await attendi(
        tester,
        () => find.byTooltip('Altre azioni').evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 400));
      final riga = find.ancestor(
        of: find.textContaining('Aperto ora'),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(of: riga, matching: find.byTooltip('Altre azioni')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await menu();
    await tester.tap(find.byWidgetPredicate((w) => w is CheckedPopupMenuItem));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Serve la password, anche a budget aperto.
    expect(find.text('Password di "Casa"'), findsOneWidget);
    expect(impronta.chiavi, isEmpty);
    await tester.enterText(
      find.descendant(
        of: find.byType(CampoPassword),
        matching: find.byType(EditableText),
      ),
      'password-giusta',
    );
    await tester.tap(find.text('Apri'));
    await attendi(tester, () => impronta.chiavi.isNotEmpty);
    expect(impronta.chiavi[casa.id], chiave);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Chiudi'));
    await tester.pump(const Duration(milliseconds: 400));

    // Blocco automatico: l'impronta basta.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    ora = ora.add(const Duration(minutes: 6));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await attendi(
      tester,
      () =>
          impronta.richieste > 0 &&
          find.text('Password di "Casa"').evaluate().isEmpty,
    );
    // Anche la finestra della password se ne va, animazione compresa.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(impronta.richieste, 1);
    expect(find.text('Password di "Casa"'), findsNothing);

    await menu();
    await tester.tap(find.byWidgetPredicate((w) => w is CheckedPopupMenuItem));
    await attendi(tester, () => impronta.chiavi.isEmpty);
    expect(impronta.chiavi, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 6));
  });

  group('canale Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const canale = MethodChannel('io.github.bashbbq.duckysaving/impronta');
    const android = SbloccoImprontaAndroid();
    const testi = (titolo: 'T', budget: 'B', annulla: 'A');
    void rispondi(Future<Object?>? Function(MethodCall) risposta) {
      final messaggero =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messaggero.setMockMethodCallHandler(canale, risposta);
      addTearDown(() => messaggero.setMockMethodCallHandler(canale, null));
    }

    test('codici di errore', () async {
      var codice = 'annullata';
      rispondi((_) => throw PlatformException(code: codice, message: 'm'));
      expect(await android.leggi('x', testi), isNull);
      expect(await android.salva('x', Uint8List(32), testi), isFalse);
      expect(await android.attiva('x'), isFalse);
      codice = 'nonValida';
      await expectLater(
        android.leggi('x', testi),
        throwsA(isA<ImprontaNonPiuValida>()),
      );
      codice = 'errore';
      await expectLater(
        android.leggi('x', testi),
        throwsA(isA<ErroreImpronta>().having((e) => '$e', 'testo', 'm')),
      );
    });

    test('senza il canale non è disponibile', () async {
      expect(await android.disponibile(), isFalse);
      expect(await android.leggi('x', testi), isNull);
    });

    test('salva passa id, testi e chiave', () async {
      MethodCall? chiamata;
      rispondi((c) async {
        chiamata = c;
        return Uint8List(0);
      });
      expect(await android.salva('x', Uint8List(32), testi), isTrue);
      expect(chiamata!.method, 'salva');
      expect(chiamata!.arguments, {
        'id': 'x',
        'titolo': 'T',
        'budget': 'B',
        'annulla': 'A',
        'chiave': Uint8List(32),
      });
    });
  });
}
