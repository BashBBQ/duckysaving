// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/filtro_report.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/banche/movimenti_scaricati.dart';
import 'package:duckysaving/ui/budget/spese_categoria.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/ui/transazioni/avviso_divisioni.dart';
import 'package:duckysaving/ui/transazioni/modulo_transazione.dart';
import 'package:duckysaving/ui/transazioni/schermata_transazioni.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final giorno = DateTime(2026, 11, 10);
final novembre = Mese(2026, 11);

typedef Dati = ({String conto, String spesa, String regali});

Future<Dati> prepara(DatabaseDuckySaving db) async {
  final conto = await db.creaConto('Banca', TipoConto.corrente);
  final gruppo = await db.creaGruppo('Casa');
  return (
    conto: conto,
    spesa: await db.creaCategoria(gruppo, 'Spesa'),
    regali: await db.creaCategoria(gruppo, 'Regali'),
  );
}

Future<String> divisa(DatabaseDuckySaving db, Dati d) => db.aggiungiTransazione(
  contoId: d.conto,
  data: giorno,
  importo: -10000,
  beneficiario: 'Coop',
  parti: [
    NuovaParte(categoriaId: d.spesa, importo: -8000),
    NuovaParte(categoriaId: d.regali, importo: -2000, nota: 'compleanno'),
  ],
);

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
    Widget w,
  ) async {
    await tester.pumpWidget(
      AmbitoStato(
        stato: StatoApp(db),
        child: MaterialApp(
          locale: Locale('it'),
          localizationsDelegates: delegatiLocalizzazione,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: w),
        ),
      ),
    );
    await attendi(tester);
  }

  Future<Transazione> leggi(
    WidgetTester tester,
    DatabaseDuckySaving db,
  ) async => (await tester.runAsync(
    () => (db.select(
      db.transazioni,
    )..where((t) => t.beneficiario.equals('Coop'))).getSingle(),
  ))!;

  Future<void> salva(WidgetTester tester, String testo) async {
    final tasto = find.widgetWithText(FilledButton, testo);
    await tester.ensureVisible(tasto);
    await tester.tap(tasto);
    await attendi(tester);
  }

  testWidgets('modulo: nuova divisa, resto e somma controllata', (
    tester,
  ) async {
    final db = await apri(tester);
    final d = (await tester.runAsync(() => prepara(db)))!;
    await mostra(tester, db, const ModuloTransazione());

    await tester.enterText(find.byKey(const Key('importo')), '100');
    await tester.enterText(find.byKey(const Key('beneficiario')), 'Coop');
    await tester.tap(find.byKey(const Key('dividi')));
    await tester.pump();
    expect(find.text('Resto da assegnare: 100,00 €'), findsOneWidget);
    expect(find.byKey(const Key('ripeti')), findsNothing);

    Future<void> scegli(int i, String nome) async {
      await tester.tap(find.byKey(Key('parte-categoria-$i')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(nome).last);
      await tester.pumpAndSettle();
    }

    await scegli(0, 'Spesa');
    await scegli(1, 'Regali');
    await tester.enterText(find.byKey(const Key('parte-importo-0')), '50+30');
    await tester.enterText(find.byKey(const Key('parte-importo-1')), '10');
    await tester.pump();
    await salva(tester, 'Salva transazione');
    // La somma non torna: non si salva.
    expect(
      find.text('La somma delle parti deve essere uguale al totale'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('parte-importo-1')), '');
    await tester.pump();
    await tester.tap(find.byKey(const Key('parte-resto-1')));
    await tester.pump();
    expect(
      find.text('La somma delle parti è uguale al totale'),
      findsOneWidget,
    );
    await salva(tester, 'Salva transazione');

    final t = await leggi(tester, db);
    expect((t.importo, t.categoriaId), (-10000, null));
    final parti = (await tester.runAsync(() => db.partiDi(t.id)))!;
    expect(
      [for (final p in parti) (p.categoriaId, p.importo)],
      [(d.spesa, -8000), (d.regali, -2000)],
    );
  });

  testWidgets('modulo: cambiare il totale richiede le parti; annulla insieme', (
    tester,
  ) async {
    final db = await apri(tester);
    final d = (await tester.runAsync(() async {
      final d = await prepara(db);
      await divisa(db, d);
      return d;
    }))!;
    final t = await leggi(tester, db);
    await mostra(tester, db, ModuloTransazione(esistente: t));

    expect(find.byKey(const Key('parte-importo-1')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('importo')), '120');
    await tester.pump();
    await salva(tester, 'Salva modifiche');
    expect(
      find.text('La somma delle parti deve essere uguale al totale'),
      findsOneWidget,
    );

    // Registro dell'annulla ripulito: la prossima operazione è la modifica.
    await tester.runAsync(db.annulla.dimentica);
    await tester.enterText(find.byKey(const Key('parte-importo-0')), '100');
    await tester.pump();
    await salva(tester, 'Salva modifiche');
    var parti = (await tester.runAsync(() => db.partiDi(t.id)))!;
    expect([for (final p in parti) p.importo], [-10000, -2000]);
    expect(parti.last.nota, 'compleanno');

    await tester.runAsync(db.annulla.annulla);
    final dopo = await leggi(tester, db);
    parti = (await tester.runAsync(() => db.partiDi(t.id)))!;
    expect(dopo.importo, -10000);
    expect([for (final p in parti) p.importo], [-8000, -2000]);
    expect(parti.first.categoriaId, d.spesa);
  });

  testWidgets('modulo: togliendo una parte resta una categoria sola', (
    tester,
  ) async {
    final db = await apri(tester);
    final d = (await tester.runAsync(() async {
      final d = await prepara(db);
      await divisa(db, d);
      return d;
    }))!;
    final t = await leggi(tester, db);
    await mostra(tester, db, ModuloTransazione(esistente: t));
    await tester.tap(find.byKey(const Key('togli-parte-0')));
    await tester.pump();
    expect(find.byKey(const Key('dividi')), findsOneWidget);
    await salva(tester, 'Salva modifiche');
    final dopo = await leggi(tester, db);
    expect(dopo.categoriaId, d.regali);
    expect(await tester.runAsync(() => db.partiDi(t.id)), isEmpty);
  });

  test(
    'annulla di eliminazione e di nuova divisa porta le parti con sé',
    () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      final d = await prepara(db);
      await db.annulla.dimentica();
      final id = await divisa(db, d);
      await db.annulla.annulla();
      expect(await db.select(db.transazioni).get(), isEmpty);
      expect(await db.select(db.partiTransazione).get(), isEmpty);

      final id2 = await divisa(db, d);
      expect(id2, isNot(id));
      await db.annulla.dimentica();
      await db.eliminaTransazione(id2);
      await db.annulla.annulla();
      expect(await db.partiDi(id2), hasLength(2));
    },
  );

  testWidgets('modulo sul telefono: l\'editor delle parti ci sta', (
    tester,
  ) async {
    final db = await apri(tester);
    tester.view.physicalSize = const Size(360, 800);
    await tester.runAsync(() async => divisa(db, await prepara(db)));
    final t = await leggi(tester, db);
    await mostra(tester, db, ModuloTransazione(esistente: t));
    expect(find.byKey(const Key('parte-importo-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('non-dividere')));
    await tester.pump();
    expect(find.byKey(const Key('dividi')), findsOneWidget);
  });

  for (final larghezza in [1280.0, 400.0]) {
    testWidgets('registro: riga «Divisa» con le parti ($larghezza)', (
      tester,
    ) async {
      final db = await apri(tester);
      tester.view.physicalSize = Size(larghezza, 900);
      await tester.runAsync(() async => divisa(db, await prepara(db)));
      await mostra(tester, db, const SchermataTransazioni());
      expect(find.textContaining('Divisa'), findsWidgets);
      expect(find.text('Spesa · 80,00 €'), findsOneWidget);
      expect(find.text('Regali · 20,00 €'), findsOneWidget);
    });
  }

  testWidgets('spese della categoria: la parte, con il totale indicato', (
    tester,
  ) async {
    final db = await apri(tester);
    final r = (await tester.runAsync(() async {
      final d = await prepara(db);
      await divisa(db, d);
      return (await db.movimentiCategoria(d.regali, novembre)).single;
    }))!;
    await mostra(tester, db, RigaSpesa(riga: r));
    expect(find.text('−20,00 €'), findsOneWidget);
    expect(find.textContaining('parte di −100,00 €'), findsOneWidget);
  });

  test('beneficiari: dopo una modifica la quota segue il filtro', () async {
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final d = await prepara(db);
    await divisa(db, d);
    final riga = (await db.registroConto(null)).single;
    final filtro = FiltroReport(categorie: {d.regali});
    final nuova = db.rigaDelBeneficiario(
      (await rigaAggiornata(db, riga))!,
      filtro,
    )!;
    expect(nuova.importo, -2000);
    expect(nuova.nomiParti[d.regali], 'Regali');
  });

  testWidgets('divisioni che non tornano: avviso, poi sparisce', (
    tester,
  ) async {
    final db = await apri(tester);
    final (d, id) = (await tester.runAsync(() async {
      final d = await prepara(db);
      final id = await divisa(db, d);
      expect(await db.divisioniDaControllare(), isEmpty);
      // Parti doppie, come dopo due divisioni su due dispositivi.
      await db
          .into(db.partiTransazione)
          .insert(
            PartiTransazioneCompanion.insert(
              id: 'altro',
              transazioneId: id,
              categoriaId: Value(d.spesa),
              importo: -8000,
            ),
          );
      return (d, id);
    }))!;
    await mostra(tester, db, const AvvisoDivisioni());
    expect(find.text('1 transazione divisa da controllare'), findsOneWidget);
    await tester.runAsync(
      () => db.impostaParti(id, [
        NuovaParte(categoriaId: d.spesa, importo: -8000),
        NuovaParte(categoriaId: d.regali, importo: -2000),
      ]),
    );
    await attendi(tester);
    expect(find.byKey(const Key('avviso-divisioni')), findsNothing);
  });

  testWidgets('movimenti scaricati: si divide, il movimento resta uno', (
    tester,
  ) async {
    final db = await apri(tester);
    final oggi = DateTime.now();
    final movimento = MovimentoBanca(
      idEsterno: 'x1',
      data: DateTime(oggi.year, oggi.month, oggi.day),
      importo: -10000,
      beneficiario: 'Coop',
      causale: null,
      contabilizzato: true,
    );
    final d = (await tester.runAsync(() async {
      final d = await prepara(db);
      await db.importaMovimentiBanca(d.conto, [movimento]);
      return d;
    }))!;
    await mostra(tester, db, const SchermataMovimentiScaricati());
    await tester.tap(find.byTooltip('Dividi tra più categorie'));
    await attendi(tester);
    for (final (i, nome) in ['Spesa', 'Regali'].indexed) {
      await tester.tap(find.byKey(Key('parte-categoria-$i')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(nome).last);
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byKey(const Key('parte-importo-0')), '70');
    await tester.enterText(find.byKey(const Key('parte-importo-1')), '30');
    await tester.pump();
    await salva(tester, 'Salva modifiche');
    expect(find.textContaining('Divisa: Spesa, Regali'), findsOneWidget);

    final t = await leggi(tester, db);
    expect(t.idEsterno, 'x1');
    expect(await tester.runAsync(() => db.partiDi(t.id)), hasLength(2));
    final esito = (await tester.runAsync(
      () => db.importaMovimentiBanca(d.conto, [movimento]),
    ))!;
    expect((esito.nuove, esito.saltate), (0, 1));
    expect(await tester.runAsync(db.storicoMovimentiBanca), hasLength(1));
    expect(
      await tester.runAsync(() => db.select(db.transazioni).get()),
      hasLength(1),
    );
  });
}
