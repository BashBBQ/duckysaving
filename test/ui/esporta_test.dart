// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:drift/native.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/importa/foglio.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/esporta/esporta.dart';
import 'package:duckysaving/ui/esporta/esporta_tutto.dart';
import 'package:duckysaving/ui/formati.dart';
import 'package:duckysaving/ui/report/schermata_report.dart';
import 'package:duckysaving/ui/stato_app.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _it = lookupAppLocalizations(const Locale('it'));
final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  group('esporta tutto il budget', () {
    test('in inglese: fogli, intestazioni e valori tradotti', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final fogli = leggiXlsx(
        await esportaTuttoInExcel(
          db,
          _en,
          nomeBudget: 'Home',
          adesso: DateTime(2026, 11, 30, 9, 5),
        ),
      );
      expect(fogli.map((f) => f.nome), [
        'Transactions',
        'Budget by month',
        'Accounts',
        'Categories',
        'Recurring',
        'Info',
      ]);
      expect(fogli[0].righe.first.map((c) => c.testo), [
        'Date',
        'Account',
        'Payee',
        'Category',
        'Group',
        'Note',
        'Income',
        'Expense',
        'Status',
      ]);
      expect(fogli[2].righe.first.map((c) => c.testo), [
        'Account',
        'Type',
        'Budget',
        'Status',
        'Balance',
      ]);
      expect(
        nomeFileTutto(_en, 'Home', DateTime(2026, 11, 30)),
        'DuckySaving - Home - all - 2026-11-30.xlsx',
      );
    });

    test('sei fogli, importi in euro, date aaaa-mm-gg', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final byte = await esportaTuttoInExcel(
        db,
        _it,
        nomeBudget: 'Casa',
        adesso: DateTime(2026, 11, 30, 9, 5),
      );
      final fogli = leggiXlsx(byte);
      expect(fogli.map((f) => f.nome), [
        'Transazioni',
        'Budget per mese',
        'Conti',
        'Categorie',
        'Ricorrenti',
        'Info',
      ]);
      final t = fogli[0];
      expect(t.righe.first.map((c) => c.testo), [
        'Data',
        'Conto',
        'Beneficiario',
        'Categoria',
        'Gruppo',
        'Nota',
        'Entrata',
        'Uscita',
        'Stato',
      ]);
      final registro = await db.registroConto(null);
      expect(t.righe.length, registro.length + 1);
      final taxi = t.righe.indexWhere(
        (r) => r.length > 2 && r[2].testo == 'Taxi',
      );
      expect(t.cella(taxi, 3).testo, 'Trasporti');
      expect(t.cella(taxi, 4).testo, 'Vita quotidiana');
      expect(centesimiDaNumero(t.cella(taxi, 7).testo), 4000);
      expect(t.cella(taxi, 6).isEmpty, isTrue);
      expect(
        dataCella(t.cella(taxi, 0), OrdineData.giornoMese),
        DateTime(2026, 11, 9),
      );
      // Il formato aaaa-mm-gg è nel file.
      final stili = String.fromCharCodes(
        ZipDecoder().decodeBytes(byte).findFile('xl/styles.xml')!.content,
      );
      expect(stili, contains('formatCode="yyyy-mm-dd"'));

      final budget = fogli[1];
      final riepilogo = await db.budgetDelMese(meseEsempio);
      final daAssegnare = budget.righe.indexWhere(
        (r) =>
            r.length > 2 &&
            r[0].testo == '2026-11' &&
            r[2].testo == 'Da assegnare',
      );
      expect(
        centesimiDaNumero(budget.cella(daAssegnare, 5).testo),
        riepilogo.daAssegnare,
      );

      final conti = fogli[2];
      final contanti = conti.righe.indexWhere(
        (r) => r.isNotEmpty && r[0].testo == 'Contanti',
      );
      expect(centesimiDaNumero(conti.cella(contanti, 4).testo), 8500);
      expect(conti.cella(contanti, 2).testo, 'Nel budget');

      final info = fogli[5];
      expect(info.cella(1, 1).testo, 'Casa');
      expect(info.cella(2, 1).testo, '2026-11-30 09:05');
      expect(info.cella(3, 1).testo, 'Tutto');
    });

    test('periodo da data a data e anonimizzazione', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final byte = await esportaTuttoInExcel(
        db,
        _it,
        nomeBudget: 'Casa',
        da: DateTime(2026, 11, 9),
        a: DateTime(2026, 11, 9),
        anonimo: true,
      );
      final fogli = leggiXlsx(byte);
      final t = fogli[0];
      final registro = await db.registroConto(null);
      final delNove = registro
          .where(
            (r) =>
                r.transazione.data.year == 2026 &&
                r.transazione.data.month == 11 &&
                r.transazione.data.day == 9,
          )
          .toList();
      expect(t.righe.length, delNove.length + 1);
      final beneficiari = {
        for (final r in t.righe.skip(1))
          if (r.length > 2) r[2].testo,
      };
      expect(beneficiari, isNot(contains('Taxi')));
      expect(beneficiari.any((b) => b.startsWith('Beneficiario ')), isTrue);
      for (final r in t.righe.skip(1)) {
        if (r.length > 5) expect(r[5].isEmpty, isTrue);
      }
      // Il Budget per mese copre solo novembre.
      expect(fogli[1].righe.skip(1).map((r) => r[0].testo).toSet(), {
        '2026-11',
      });
      expect(fogli[5].cella(3, 1).testo, '2026-11-09 – 2026-11-09');
    });
  });
  test('importi e date diventano numeri e date di Excel', () {
    final byte = scriviXlsx([
      (
        nome: 'Prova',
        righe: [
          ['Data', 'Importo'],
          [DataCella(DateTime(2026, 11, 3)), const ImportoCella(-1250)],
          [DataCella(DateTime(1900, 3, 1)), const ImportoCella(5)],
        ],
        larghezze: const [],
      ),
    ]);
    final foglio = leggiXlsx(byte).single;
    expect(foglio.cella(1, 0).numero, isTrue);
    expect(
      dataCella(foglio.cella(1, 0), OrdineData.giornoMese),
      DateTime(2026, 11, 3),
    );
    expect(centesimiDaNumero(foglio.cella(1, 1).testo), -1250);
    expect(centesimiDaNumero(foglio.cella(2, 1).testo), 5);
    expect(
      dataCella(foglio.cella(2, 0), OrdineData.giornoMese),
      DateTime(1900, 3, 1),
    );
  });

  test(
    'esportazione: transazioni, budget del mese, entrate e uscite',
    () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await caricaDatiEsempio(db);
      final byte = await esportaInExcel(
        db,
        _it,
        mese: meseEsempio,
        inizio: meseEsempio.precedente,
      );
      final fogli = leggiXlsx(byte);
      expect(fogli.map((f) => f.nome), [
        'Transazioni',
        'Budget ott 2026 - nov 2026',
        'Entrate e uscite',
      ]);

      final transazioni = fogli[0];
      final registro = await db.registroConto(null);
      expect(transazioni.righe.length, registro.length + 1);
      // Il Taxi: uscita di 40,00 € dai contanti il 9 novembre.
      final taxi = transazioni.righe.indexWhere(
        (r) => r.length > 2 && r[2].testo == 'Taxi',
      );
      expect(transazioni.cella(taxi, 1).testo, 'Contanti');
      expect(transazioni.cella(taxi, 3).testo, 'Trasporti');
      expect(centesimiDaNumero(transazioni.cella(taxi, 5).testo), 4000);
      expect(transazioni.cella(taxi, 6).isEmpty, isTrue);
      expect(
        dataCella(transazioni.cella(taxi, 0), OrdineData.giornoMese),
        DateTime(2026, 11, 9),
      );

      final budget = fogli[1];
      final riepilogo = await db.budgetDelMese(meseEsempio);
      final daAssegnare = budget.righe.indexWhere(
        (r) =>
            r.length > 2 &&
            r[0].testo == 'nov 2026' &&
            r[2].testo == 'Da assegnare',
      );
      expect(
        centesimiDaNumero(budget.cella(daAssegnare, 3).testo),
        riepilogo.daAssegnare,
      );

      final tabella = fogli[2];
      expect(tabella.cella(0, 1).testo, 'ott 2026');
      final netto = tabella.righe.indexWhere(
        (r) => r.isNotEmpty && r[0].testo == 'Netto',
      );
      expect(netto, greaterThan(0));
    },
  );

  group('esportazione da inizio anno', () {
    // Saldo iniziale il 31 dicembre 2025, poi 10 € assegnati e spesi in
    // ogni mese da gennaio a novembre 2026.
    Future<DatabaseDuckySaving> budgetDellAnno() async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      final conto = await db.creaConto('Banca', TipoConto.corrente);
      final gruppo = await db.creaGruppo('Casa');
      final spesa = await db.creaCategoria(gruppo, 'Spesa');
      await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2025, 12, 31),
        importo: 100000,
        saldoIniziale: true,
      );
      for (var m = Mese(2026, 1); m <= Mese(2026, 11); m = m.successivo) {
        await db.assegna(spesa, m, 1000);
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(m.anno, m.numero, 10),
          importo: -1000,
          categoriaId: spesa,
          beneficiario: 'Mercato',
        );
      }
      return db;
    }

    test('mesi da gennaio e medie su 11', () async {
      // Come in Report con "Da inizio anno" a novembre.
      final db = await budgetDellAnno();
      addTearDown(db.close);
      const novembre = Mese(2026, 11);
      final fogli = leggiXlsx(
        await esportaInExcel(
          db,
          _it,
          mese: novembre,
          inizio: PeriodoReport.anno.inizio(novembre),
        ),
      );

      // Budget: tutti i mesi da gennaio a novembre, non solo novembre.
      final budget = fogli[1];
      expect(budget.nome, 'Budget gen 2026 - nov 2026');
      final righeSpesa = [
        for (final r in budget.righe)
          if (r.length > 2 && r[2].testo == 'Spesa') r,
      ];
      expect(righeSpesa.map((r) => r[0].testo), [
        for (var m = Mese(2026, 1); m <= novembre; m = m.successivo)
          meseBreve(m),
      ]);
      expect(
        righeSpesa.every((r) => centesimiDaNumero(r[4].testo) == 1000),
        isTrue,
      );

      // Entrate e uscite: niente colonna di dicembre 2025, media su 11.
      final tabella = fogli[2];
      final intestazione = [for (final c in tabella.righe[0]) c.testo];
      expect(intestazione.contains('dic 2025'), isFalse);
      expect(intestazione[1], 'gen 2026');
      expect(intestazione.length, 1 + 11 + 2);
      final uscite = tabella.righe.indexWhere(
        (r) => r.isNotEmpty && r[0].testo == 'Totale uscite',
      );
      expect(centesimiDaNumero(tabella.cella(uscite, 12).testo), 1000);
      expect(centesimiDaNumero(tabella.cella(uscite, 13).testo), 11000);
    });
  });

  testWidgets('il Report esporta in Excel', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await _attendi(tester);
    await tester.tap(find.text('Report'));
    await _attendi(tester);

    // Al posto della schermata vera, una che salva in memoria.
    Uint8List? salvato;
    String? nome;
    final stato = StatoApp.leggi(tester.element(find.byType(SchermataReport)));
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale('it'),
        localizationsDelegates: delegatiLocalizzazione,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AmbitoStato(
          stato: stato,
          child: Scaffold(
            body: SchermataReport(
              salva: (b, n) async {
                salvato = b;
                nome = n;
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await _attendi(tester);
    await tester.tap(find.byTooltip('Esporta in Excel'));
    await _attendi(tester);
    expect(salvato, isNotNull);
    expect(nome, 'DuckySaving - 2026-11.xlsx');
    expect(leggiXlsx(salvato!), hasLength(3));
    expect(find.text('Esportazione in Excel salvata.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
}

Future<void> _attendi(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}
