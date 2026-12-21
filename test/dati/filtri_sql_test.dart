// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/core/andamento.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:flutter_test/flutter_test.dart';

/// I filtri passati a SQL (mese, categoria, beneficiari) devono dare gli
/// stessi risultati della vecchia lettura di tutto il registro filtrata in
/// Dart, su dati casuali con date ai bordi dei mesi.
void main() {
  late DatabaseDuckySaving db;
  late List<String> categorieId;
  late Random caso;

  const beneficiari = [
    'Coop',
    'coop',
    ' Coop ',
    'COOP',
    'Bar Sport',
    'bar sport',
    'Èni',
    'èni',
    '',
    '   ',
  ];

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    caso = Random(42);
    final conti = [
      await db.creaConto('A', TipoConto.corrente),
      await db.creaConto('B', TipoConto.corrente),
      await db.creaConto('Fuori', TipoConto.corrente, fuoriBudget: true),
    ];
    final gruppo = await db.creaGruppo('G');
    categorieId = [
      for (var i = 0; i < 6; i++) await db.creaCategoria(gruppo, 'C$i'),
    ];
    DateTime dataCasuale() {
      final anno = 2024 + caso.nextInt(3);
      final mese = 1 + caso.nextInt(12);
      final ultimo = DateTime(anno, mese + 1, 0).day;
      return switch (caso.nextInt(5)) {
        0 => DateTime(anno, mese, 1),
        1 => DateTime(anno, mese, ultimo, 23, 59, 59, 999),
        2 => DateTime(anno, mese, ultimo),
        _ => DateTime(
          anno,
          mese,
          1 + caso.nextInt(ultimo),
          caso.nextInt(24),
          caso.nextInt(60),
        ),
      };
    }

    for (var i = 0; i < 600; i++) {
      final tipo = caso.nextInt(10);
      final data = dataCasuale();
      if (tipo == 0) {
        // Trasferimento tra due conti: due metà con lo stesso id.
        final da = caso.nextInt(3);
        final verso = (da + 1 + caso.nextInt(2)) % 3;
        final importo = 100 + caso.nextInt(5000);
        for (final (conto, segno) in [(da, -1), (verso, 1)]) {
          await db
              .into(db.transazioni)
              .insert(
                TransazioniCompanion.insert(
                  id: 'tr$i-$segno',
                  contoId: conti[conto],
                  data: data,
                  importo: segno * importo,
                  trasferimentoId: Value('x$i'),
                ),
              );
        }
        continue;
      }
      await db
          .into(db.transazioni)
          .insert(
            TransazioniCompanion.insert(
              id: 't$i',
              contoId: conti[caso.nextInt(3)],
              data: data,
              importo: caso.nextBool()
                  ? -(1 + caso.nextInt(9000))
                  : 1 + caso.nextInt(9000),
              categoriaId: Value(
                caso.nextInt(4) == 0 ? null : categorieId[caso.nextInt(6)],
              ),
              beneficiario: Value(
                caso.nextInt(6) == 0
                    ? null
                    : beneficiari[caso.nextInt(beneficiari.length)],
              ),
              saldoIniziale: Value(tipo == 1),
            ),
          );
    }
  });

  tearDown(() => db.close());

  List<String> ids(List<RigaRegistro> righe) => [
    for (final r in righe) r.transazione.id,
  ];

  test('registro per mese e categoria = vecchio filtro in Dart', () async {
    for (final perInserimento in [false, true]) {
      final tutte = await db.registroConto(
        null,
        perInserimento: perInserimento,
      );
      for (var anno = 2023; anno <= 2027; anno++) {
        for (var m = 1; m <= 12; m++) {
          final mese = Mese(anno, m);
          final attese = [
            for (final r in tutte)
              if (mese.contiene(r.transazione.data)) r,
          ];
          expect(
            ids(
              await db.registroConto(
                null,
                perInserimento: perInserimento,
                mese: mese,
              ),
            ),
            ids(attese),
            reason: 'mese $mese',
          );
          for (final c in [...categorieId, 'inesistente']) {
            expect(
              ids(
                await db.registroConto(
                  null,
                  perInserimento: perInserimento,
                  mese: mese,
                  categoriaId: c,
                ),
              ),
              ids([
                for (final r in attese)
                  if (r.transazione.categoriaId == c) r,
              ]),
              reason: 'mese $mese categoria $c',
            );
          }
        }
      }
    }
  });

  test('beneficiari noti e conteggi = vecchia lettura di tutto', () async {
    // La vecchia implementazione, copiata com'era.
    final righe = await (db.select(
      db.transazioni,
    )..where((t) => t.trasferimentoId.isNull() & t.saldoIniziale.not())).get();
    final conteggi = <String, Map<String, int>>{};
    for (final t in righe) {
      final nome = (t.beneficiario ?? '').trim();
      final nomi = conteggi.putIfAbsent(chiaveBeneficiario(nome), () => {});
      nomi[nome] = (nomi[nome] ?? 0) + 1;
    }
    final attesi = [
      for (final MapEntry(key: chiave, value: nomi) in conteggi.entries)
        (
          chiave: chiave,
          nome: () {
            final piuUsato = nomi.entries
                .reduce((a, b) => b.value > a.value ? b : a)
                .key;
            return piuUsato.isEmpty ? senzaBeneficiario : piuUsato;
          }(),
        ),
    ]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));

    final nuovi = await db.beneficiariNoti();
    expect(
      nuovi.map((e) => e.chiave).toSet(),
      attesi.map((e) => e.chiave).toSet(),
    );
    for (final a in attesi) {
      final n = nuovi.firstWhere((e) => e.chiave == a.chiave);
      // A parità di conteggio il nome scelto può dipendere dall'ordine di
      // lettura: deve almeno avere la stessa chiave.
      expect(chiaveBeneficiario(n.nome), chiaveBeneficiario(a.nome));
    }

    for (final nome in [...beneficiari, 'sconosciuto']) {
      final chiave = chiaveBeneficiario(nome);
      final attesi = [
        for (final t in righe)
          if (t.beneficiario != null &&
              t.beneficiario!.trim().isNotEmpty &&
              chiaveBeneficiario(t.beneficiario!) == chiave)
            t,
      ];
      expect(
        await db.contaBeneficiario(nome),
        attesi.length,
        reason: 'beneficiario "$nome"',
      );
    }
  });

  test('le ricerche per mese, conto e categoria usano gli indici', () async {
    Future<String> piano(String sql) async => [
      for (final r in await db.customSelect('EXPLAIN QUERY PLAN $sql').get())
        r.read<String>('detail'),
    ].join(' | ');

    expect(
      await piano(
        "SELECT * FROM transazioni WHERE data >= '2026-11-01T00:00:00.000' "
        "AND data < '2026-12-01T00:00:00.000'",
      ),
      contains('USING INDEX idx_transazioni_data'),
    );
    expect(
      await piano(
        "SELECT * FROM transazioni WHERE conto_id = 'x' ORDER BY data",
      ),
      contains('USING INDEX idx_transazioni_conto_data'),
    );
    expect(
      await piano(
        "SELECT * FROM transazioni WHERE categoria_id = 'x' AND data >= 'a'",
      ),
      contains('USING INDEX idx_transazioni_categoria_data'),
    );
  });
}
