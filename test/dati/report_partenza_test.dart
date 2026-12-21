// SPDX-License-Identifier: GPL-3.0-or-later
// Report di un budget che parte con soldi già presenti ("Nuovo anno"): i
// saldi iniziali non sono guadagni del periodo né assegnato in eccesso.
import 'package:drift/native.dart';
import 'package:duckysaving/core/filtro_report.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/report.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

const gennaio = Mese(2027, 1);
const febbraio = Mese(2027, 2);
const marzo = Mese(2027, 3);

void main() {
  late DatabaseDuckySaving db;
  late String conto;
  late String spesa;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('Banca', TipoConto.corrente);
    final fuori = await db.creaConto(
      'Deposito',
      TipoConto.deposito,
      fuoriBudget: true,
    );
    spesa = await db.creaCategoria(await db.creaGruppo('Casa'), 'Spesa');
    await db.impostaSaldoIniziale(conto, 386511, DateTime(2027, 1, 1));
    await db.impostaSaldoIniziale(fuori, 400000, DateTime(2027, 1, 1));
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 10),
      importo: 220000,
    );
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 12),
      importo: -5000,
      categoriaId: spesa,
    );
    await db.assegna(spesa, gennaio, 598010);
  });
  tearDown(() => db.close());

  test('patrimonio: i saldi iniziali sono la partenza', () async {
    final p = (await db.andamentoMesi(gennaio, gennaio)).patrimonio.single;
    expect(p.netto, 1001511);
    expect(p.variazione, 215000);
    expect(p.netto - p.variazione, 786511);
  });

  test('patrimonio: un conto aggiunto dopo non è un guadagno', () async {
    final nuovo = await db.creaConto('Cassa', TipoConto.contanti);
    await db.impostaSaldoIniziale(nuovo, 10000, DateTime(2027, 2, 5));
    final p = (await db.andamentoMesi(gennaio, febbraio)).patrimonio;
    expect(p[1].variazione, 0);
    expect(p[1].saldiIniziali, 10000);
    expect(p[1].netto, 1011511);
  });

  test('assegnato: il resto è il Da assegnare del Budget', () async {
    final dati = await db.reportPeriodo(gennaio, gennaio);
    final d = dati.distribuzione(MisuraReport.assegnato);
    expect(d.entrate, 220000);
    expect(d.giaDisponibili, 386511);
    expect(d.resto, 8501);
    expect(d.resto, (await db.budgetDelMese(gennaio)).daAssegnare);
  });

  test('assegnato: conta l\'avanzo dei mesi prima del periodo', () async {
    await db.assegna(spesa, febbraio, 8000);
    final dati = await db.reportPeriodo(febbraio, febbraio);
    final d = dati.distribuzione(MisuraReport.assegnato);
    expect(d.entrate, 0);
    expect(d.giaDisponibili, 8501);
    expect(d.resto, 501);
    final fine = await db.reportPeriodo(gennaio, marzo);
    expect(fine.distribuzione(MisuraReport.assegnato).resto, 501);
  });

  test('speso e report filtrati restano sulle sole entrate', () async {
    final speso = (await db.reportPeriodo(
      gennaio,
      gennaio,
    )).distribuzione(MisuraReport.speso);
    expect(speso.giaDisponibili, 0);
    expect(speso.resto, 215000);
    final filtrato = (await db.reportPeriodo(
      gennaio,
      gennaio,
      filtro: FiltroReport(conti: {conto}),
    )).distribuzione(MisuraReport.assegnato);
    expect(filtrato.giaDisponibili, 0);
  });
}
