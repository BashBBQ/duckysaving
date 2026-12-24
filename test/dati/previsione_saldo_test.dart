// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/previsione.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final oggi = DateTime(2026, 12, 24);
  late DatabaseDuckySaving db;
  late String conto;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    conto = await db.creaConto('Conto', TipoConto.corrente);
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 12, 1),
      importo: 100000,
    );
  });
  tearDown(() => db.close());

  Future<PrevisioneSaldo> prevedi([int mesi = 3]) =>
      db.previsioneSaldo(quantiMesi: mesi, oggi: oggi);

  Future<String> ricorrente(
    String nome,
    int importo, {
    TipoMovimento tipo = TipoMovimento.uscita,
    DateTime? prossima,
    DateTime? fine,
    String? verso,
    bool automatica = true,
  }) => db.salvaRicorrenza(
    tipo: tipo,
    importo: importo,
    contoId: conto,
    versoContoId: verso,
    beneficiario: nome,
    frequenza: Frequenza.mensile,
    prossima: prossima ?? DateTime(2027, 1, 5),
    fine: fine,
    automatica: automatica,
  );

  List<int> saldi(PrevisioneSaldo p) => [for (final m in p.mesi) m.saldo];

  test('ricorrenti con data di fine e in pausa', () async {
    await ricorrente('Affitto', 60000);
    await ricorrente('Stipendio', 50000, tipo: TipoMovimento.entrata);
    await ricorrente('Rata', 1000, fine: DateTime(2027, 1, 31));
    final pausa = await ricorrente('Palestra', 9000);
    await db.impostaPausa(pausa, true, oggi: oggi);
    expect(saldi(await prevedi()), [100000, 89000, 79000]);
  });

  test('generare le ricorrenti di oggi non cambia la previsione', () async {
    await ricorrente('Affitto', 60000, prossima: oggi);
    await ricorrente('Luce', 5000, prossima: oggi, automatica: false);
    final prima = await prevedi();
    expect(saldi(prima), [35000, -30000, -95000]);
    await db.generaRicorrenti(oggi: oggi);
    expect(await db.quanteDaConfermare(), 1);
    final dopo = await prevedi();
    expect(saldi(dopo), saldi(prima));
    expect(dopo.sottoZero.single.sottoZeroDal, DateTime(2027, 1, 24));
  });

  test('una transazione con data futura conta dal suo giorno', () async {
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2027, 1, 15),
      importo: -30000,
    );
    final p = await prevedi();
    expect(p.saldoOggi, 100000);
    expect(saldi(p), [100000, 70000, 70000]);
    expect(p.mesi[1].uscite, -30000);
  });

  test('trasferimenti: interni, verso fuori budget e conti esclusi', () async {
    final deposito = await db.creaConto('Deposito', TipoConto.deposito);
    final fondo = await db.creaConto(
      'Fondo',
      TipoConto.deposito,
      fuoriBudget: true,
    );
    await ricorrente(
      '',
      10000,
      tipo: TipoMovimento.trasferimento,
      verso: deposito,
    );
    await ricorrente('', 5000, tipo: TipoMovimento.trasferimento, verso: fondo);
    await db.aggiungiTrasferimento(
      daContoId: conto,
      aContoId: deposito,
      data: DateTime(2027, 1, 2),
      importo: 2000,
    );
    final p = await prevedi(2);
    expect([for (final c in p.conti) c.conto.nome], ['Conto', 'Deposito']);
    expect(p.conti.first.fineMese, [100000, 83000]);
    expect(p.conti.last.fineMese, [0, 12000]);
    expect(p.mesi[1].entrate, 0);
    expect(p.mesi[1].uscite, -5000);
  });

  test('importo variabile: media delle ultime tre volte', () async {
    final id = await ricorrente('Stipendio', 0, tipo: TipoMovimento.entrata);
    await ricorrente('Gas', 0);
    for (final (mese, importo) in [(8, 1), (9, 200000), (10, 210000)]) {
      final t = await db.aggiungiTransazione(
        contoId: conto,
        data: DateTime(2026, mese, 5),
        importo: importo,
        ricorrenzaId: id,
      );
      expect(t, isNotEmpty);
    }
    await db.aggiungiTransazione(
      contoId: conto,
      data: DateTime(2026, 11, 5),
      importo: 220000,
      ricorrenzaId: id,
    );
    final p = await prevedi(2);
    expect(p.stimate, ['Stipendio']);
    expect(p.senzaImporto, ['Gas']);
    expect(p.mesi[1].entrate, 210000);
    expect(p.mesi[1].uscite, 0);
  });

  test('la carta di credito sotto zero non fa scattare l\'avviso', () async {
    final carta = await db.creaConto('Carta', TipoConto.cartaDiCredito);
    await db.aggiungiTransazione(
      contoId: carta,
      data: DateTime(2026, 12, 3),
      importo: -7000,
    );
    final p = await prevedi();
    expect(p.saldoOggi, 93000);
    expect(p.sottoZero, isEmpty);
  });
}
