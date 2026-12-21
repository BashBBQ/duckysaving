// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseDuckySaving db;
  late String conto;
  late String categoria;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    final g = await db.creaGruppo('Casa');
    categoria = await db.creaCategoria(g, 'Spesa');
    conto = await db.creaConto('Cassa', TipoConto.contanti);
    await db.annulla.dimentica();
  });
  tearDown(() => db.close());

  Future<int> quante() async => (await db.select(db.transazioni).get()).length;

  test('annulla un inserimento e un\'eliminazione', () async {
    final id = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 1),
      importo: -500,
      categoriaId: categoria,
    );
    expect(await quante(), 1);
    expect(await db.annulla.annulla(), isTrue);
    expect(await quante(), 0);

    final id2 = await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 1),
      importo: -700,
      categoriaId: categoria,
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await db.eliminaTransazione(id2);
    expect(await quante(), 0);
    expect(await db.annulla.annulla(), isTrue);
    final righe = await db.select(db.transazioni).get();
    expect(righe.single.importo, -700);
    expect(righe.single.id, id2);
    expect(id, isNotNull);
  });

  test('annulla una modifica e un\'assegnazione', () async {
    await db.assegna(categoria, const Mese(2026, 11), 1000);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await db.assegna(categoria, const Mese(2026, 11), 2500);
    expect(await db.annulla.annulla(), isTrue);
    final a = await db.select(db.assegnazioni).get();
    expect(a.single.importo, 1000);
    expect(await db.annulla.annulla(), isTrue);
    expect(await db.select(db.assegnazioni).get(), isEmpty);
    expect(await db.annulla.annulla(), isFalse);
  });

  test('senzaRegistrare non lascia traccia', () async {
    await db.annulla.senzaRegistrare(
      () => db.assegna(categoria, const Mese(2026, 11), 300),
    );
    expect(await db.annulla.puoAnnullare(), isFalse);
  });
}
