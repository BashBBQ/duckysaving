// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/tema.dart' show PastigliaImporto;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DatabaseDuckySaving db;

  setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> avvia(WidgetTester tester, Size dimensione) async {
    tester.view.physicalSize = dimensione;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> attendi(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('telefono: l\'etichetta del primo campo non è tagliata', (
    tester,
  ) async {
    await avvia(tester, const Size(400, 800));
    final categoria = (await tester.runAsync(() => db.categorieOrdinate()))!
        .first
        .$2;
    // Sul telefono il nome mostra le spese; la modifica si apre dal disponibile.
    final riga = find.ancestor(
      of: find.text(categoria.nome).first,
      matching: find.byType(Row),
    );
    await tester.tap(
      find
          .descendant(of: riga.first, matching: find.byType(PastigliaImporto))
          .first,
    );
    await attendi(tester);

    final campo = find.byKey(const Key('nome-categoria'));
    final etichetta = find.descendant(of: campo, matching: find.text('Nome'));
    final scorrimento = find.ancestor(
      of: campo,
      matching: find.byType(SingleChildScrollView),
    );
    expect(
      tester.getRect(etichetta).top,
      greaterThanOrEqualTo(tester.getRect(scorrimento.first).top),
    );
  });
}
