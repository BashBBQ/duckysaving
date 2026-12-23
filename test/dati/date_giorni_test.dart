// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/drift.dart' show Value, Variable;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/nuovo_anno.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

/// Le date delle transazioni sono giorni di calendario: devono restare lo
/// stesso giorno qualunque sia il fuso del dispositivo che le legge.
///
/// Il fuso del processo non si cambia dall'interno del test: si prova
/// lanciando il file con `TZ` diversi (`TZ=America/New_York flutter test
/// test/dati/date_giorni_test.dart`, `TZ=Asia/Tokyo`, `TZ=Europe/Rome`). Le
/// righe scritte con `+14:00` (Kiribati, il fuso più a est) scalano in ogni
/// fuso più a ovest, quindi il difetto si vede anche con il fuso di casa.
void main() {
  late DatabaseDuckySaving db;
  late String contoId;

  setUp(() async {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    contoId = await db.creaConto('Conto', TipoConto.corrente);
  });
  tearDown(() => db.close());

  test('la conferma di una scadenza ha un id ricavato dal giorno', () async {
    // Lo stesso su ogni dispositivo e in ogni versione: se cambia il testo
    // del giorno, due conferme della stessa scadenza diventano doppioni.
    await db.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 1000,
      contoId: contoId,
      beneficiario: 'Affitto',
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 3, 5),
      automatica: false,
    );
    await db.generaRicorrenti(oggi: DateTime(2026, 3, 5));
    final s = (await db.elencoDaConfermare()).single.scadenza;
    await db.confermaScadenza(s.id);
    final t = await db.select(db.transazioni).getSingle();
    expect(
      t.id,
      const Uuid().v5(Namespace.url.value, 'duckysaving:${s.id}/2026-03-05'),
    );
  });

  /// Una transazione salvata con il testo [testo] nella colonna `data`, come
  /// l'ha scritta un dispositivo con la versione di oggi.
  Future<void> salvaComeTesto(String testo) async {
    final id = await db.aggiungiTransazione(
      contoId: contoId,
      data: DateTime(2027, 1, 1),
      importo: -1000,
    );
    await db.customUpdate(
      'UPDATE transazioni SET data = ? WHERE id = ?',
      variables: [Variable(testo), Variable(id)],
    );
  }

  group('formato vecchio (mezzanotte con il fuso di chi scrive)', () {
    for (final testo in [
      '2027-01-01T00:00:00.000 +01:00',
      '2027-01-01T00:00:00.000 +02:00',
      '2027-01-01T00:00:00.000Z',
      '2027-01-01T00:00:00.000 +14:00',
    ]) {
      test('$testo si legge come 1° gennaio 2027', () async {
        await salvaComeTesto(testo);
        final t = await db.select(db.transazioni).getSingle();
        expect(
          [t.data.year, t.data.month, t.data.day],
          [2027, 1, 1],
          reason: 'fuso del test: ${DateTime.now().timeZoneName}',
        );
      });
    }
  });

  group('formato nuovo (solo il giorno)', () {
    // Attorno ai cambi dell'ora legale in Europa (28 marzo e 31 ottobre
    // 2027) e negli Stati Uniti (14 marzo e 7 novembre 2027).
    for (final g in [
      DateTime(2027, 1, 1),
      DateTime(2026, 12, 31),
      DateTime(2027, 3, 13),
      DateTime(2027, 3, 14),
      DateTime(2027, 3, 27),
      DateTime(2027, 3, 28),
      DateTime(2027, 3, 29),
      DateTime(2027, 10, 30),
      DateTime(2027, 10, 31),
      DateTime(2027, 11, 1),
      DateTime(2027, 11, 7),
    ]) {
      test(
        '${g.year}-${g.month}-${g.day} si scrive e si rilegge uguale',
        () async {
          await db.aggiungiTransazione(contoId: contoId, data: g, importo: -1);
          final testo =
              (await db
                      .customSelect('SELECT data FROM transazioni')
                      .getSingle())
                  .read<String>('data');
          expect(testo, '${g.year}-${_due(g.month)}-${_due(g.day)}');
          final t = await db.select(db.transazioni).getSingle();
          expect(t.data, DateTime(g.year, g.month, g.day));
          expect(t.data.isUtc, isFalse);
        },
      );
    }

    test("l'ora, se c'è, non conta", () async {
      await db.aggiungiTransazione(
        contoId: contoId,
        data: DateTime(2027, 3, 28, 23, 59),
        importo: -1,
      );
      final t = await db.select(db.transazioni).getSingle();
      expect(t.data, DateTime(2027, 3, 28));
    });
  });

  /// Le altre colonne-giorno: ogni riga si scrive con un giorno, si
  /// controlla il testo salvato, poi si riscrive nel formato vecchio con
  /// `+14:00` e si rilegge.
  group('altre colonne-giorno', () {
    final giorno = DateTime(2027, 1, 1);
    const vecchio = '2027-01-01T00:00:00.000 +14:00';

    Future<String> testo(String tabella, String colonna) async =>
        (await db
                .customSelect('SELECT $colonna AS v FROM $tabella')
                .getSingle())
            .read<String>('v');

    Future<void> comeVecchio(String tabella, String colonna) =>
        db.customStatement("UPDATE $tabella SET $colonna = '$vecchio'");

    Future<void> ricorrenza() => db
        .into(db.ricorrenze)
        .insert(
          RicorrenzeCompanion.insert(
            id: 'r',
            tipo: TipoMovimento.uscita,
            importo: 100,
            contoId: contoId,
            frequenza: Frequenza.mensile,
            inizio: giorno,
            fine: Value(giorno),
          ),
        );

    test('ricorrenze.inizio e ricorrenze.fine', () async {
      await ricorrenza();
      expect(await testo('ricorrenze', 'inizio'), '2027-01-01');
      expect(await testo('ricorrenze', 'fine'), '2027-01-01');
      await comeVecchio('ricorrenze', 'inizio');
      await comeVecchio('ricorrenze', 'fine');
      final r = await db.select(db.ricorrenze).getSingle();
      expect([r.inizio, r.fine], [giorno, giorno]);
    });

    test('scadenze_in_attesa.data', () async {
      await ricorrenza();
      await db
          .into(db.scadenzeInAttesa)
          .insert(
            ScadenzeInAttesaCompanion.insert(
              id: 's',
              ricorrenzaId: 'r',
              data: giorno,
            ),
          );
      expect(await testo('scadenze_in_attesa', 'data'), '2027-01-01');
      await comeVecchio('scadenze_in_attesa', 'data');
      final r = await db.select(db.scadenzeInAttesa).getSingle();
      expect(r.data, giorno);
    });

    test('movimenti_da_abbinare.data', () async {
      await db
          .into(db.movimentiDaAbbinare)
          .insert(
            MovimentiDaAbbinareCompanion.insert(
              id: 'm',
              contoId: contoId,
              idEsterno: 'e',
              data: giorno,
              importo: -100,
              candidati: '[]',
            ),
          );
      expect(await testo('movimenti_da_abbinare', 'data'), '2027-01-01');
      await comeVecchio('movimenti_da_abbinare', 'data');
      final r = await db.select(db.movimentiDaAbbinare).getSingle();
      expect(r.data, giorno);
    });

    test('storico_banca.data (scaricato_il resta un istante)', () async {
      final istante = DateTime.utc(2027, 1, 1, 10, 30);
      await db
          .into(db.storicoBanca)
          .insert(
            StoricoBancaCompanion.insert(
              id: 'h',
              contoId: contoId,
              idEsterno: 'e',
              data: giorno,
              importo: -100,
              esito: EsitoBanca.values.first,
              scaricatoIl: Value(istante),
            ),
          );
      expect(await testo('storico_banca', 'data'), '2027-01-01');
      expect(await testo('storico_banca', 'scaricato_il'), hasLength(24));
      await comeVecchio('storico_banca', 'data');
      final r = await db.select(db.storicoBanca).getSingle();
      expect(r.data, giorno);
      expect(r.scaricatoIl, istante);
    });

    test('collegamenti_banca.data_inizio (consenso e scarico restano '
        'istanti)', () async {
      final istante = DateTime.utc(2027, 1, 1, 10, 30);
      await db
          .into(db.collegamentiBanca)
          .insert(
            CollegamentiBancaCompanion.insert(
              id: 'c',
              contoId: contoId,
              banca: 'Banca',
              descrizione: 'Conto',
              scadenzaConsenso: istante,
              ultimoScarico: Value(istante),
              dataInizio: Value(giorno),
            ),
          );
      expect(await testo('collegamenti_banca', 'data_inizio'), '2027-01-01');
      expect(
        await testo('collegamenti_banca', 'ultimo_scarico'),
        isNot(hasLength(10)),
      );
      await comeVecchio('collegamenti_banca', 'data_inizio');
      final r = await db.select(db.collegamentiBanca).getSingle();
      expect(r.dataInizio, giorno);
      expect([r.scadenzaConsenso, r.ultimoScarico], [istante, istante]);
    });
  });

  /// Righe vecchie e nuove sugli stessi giorni di confine: l'ultimo giorno
  /// dell'anno e del mese, il 1° gennaio e il 1° del mese. Ogni importo è una
  /// potenza di 2, così ogni somma dice quali righe ha preso.
  group('confronti con dati misti', () {
    late String categoriaId;
    const righe = {
      '2026-12-31T00:00:00.000 +01:00': -1,
      '2026-12-31': -2,
      '2027-01-01T00:00:00.000 +01:00': -4,
      '2027-01-01': -8,
      '2027-01-31T00:00:00.000 +01:00': -16,
      '2027-01-31': -32,
      '2027-02-01T00:00:00.000 +01:00': -64,
      '2027-02-01': -128,
    };

    setUp(() async {
      categoriaId = await db.creaCategoria(await db.creaGruppo('G'), 'C');
      for (final MapEntry(key: testo, value: importo) in righe.entries) {
        final id = await db.aggiungiTransazione(
          contoId: contoId,
          data: DateTime(2000),
          importo: importo,
          categoriaId: categoriaId,
        );
        await db.customUpdate(
          'UPDATE transazioni SET data = ? WHERE id = ?',
          variables: [Variable(testo), Variable(id)],
        );
      }
    });

    Future<int> registro(Mese mese) async => (await db.registroConto(
      contoId,
      mese: mese,
    )).fold<int>(0, (s, r) => s + r.transazione.importo);

    test('registro: ogni mese prende solo i suoi giorni', () async {
      expect(await registro(Mese(2026, 12)), -3);
      expect(await registro(Mese(2027, 1)), -60);
      expect(await registro(Mese(2027, 2)), -192);
    });

    test(
      'registro: i giorni scendono, anche tra righe vecchie e nuove',
      () async {
        final giorni = [
          for (final r in await db.registroConto(contoId)) r.transazione.data,
        ];
        for (var i = 1; i < giorni.length; i++) {
          expect(giorni[i].isAfter(giorni[i - 1]), isFalse);
        }
      },
    );

    test('speso per mese (Budget e Report)', () async {
      final s2026 = await db.spesaPerMese(2026);
      final s2027 = await db.spesaPerMese(2027);
      expect(s2026[Mese(2026, 12)]!.speso, 3);
      expect(s2027[Mese(2027, 1)]!.speso, 60);
      expect(s2027[Mese(2027, 2)]!.speso, 192);
    });

    test('andamento: parte dal mese della prima riga, patrimonio a fine '
        'mese', () async {
      final a = await db.andamentoMesi(Mese(2026, 1), Mese(2027, 2));
      expect(a.tabella.mesi.first, Mese(2026, 12));
      expect([for (final p in a.patrimonio) p.debiti], [-3, -63, -255]);
    });

    test('riempimento del Budget: spesa del mese precedente', () async {
      Future<int> nuovo(Mese mese) async => (await db.anteprimaRiempimento(
        [categoriaId],
        mese,
        RiempimentoBudget.spesaMesePrecedente,
      )).single.nuovo;
      expect(await nuovo(Mese(2027, 1)), 3);
      expect(await nuovo(Mese(2027, 2)), 60);
      expect(await nuovo(Mese(2027, 3)), 192);
    });

    test('budget dei mesi: speso di ogni mese', () async {
      Future<int> speso(Mese mese) async => (await db.budgetDeiMesi(mese, 1, [
        [categoriaId],
      ])).single.single.voci.single.speso;
      expect(await speso(Mese(2026, 12)), 3);
      expect(await speso(Mese(2027, 1)), 60);
      expect(await speso(Mese(2027, 2)), 192);
    });

    test('report del periodo: uscite del mese', () async {
      Future<int> uscite(Mese mese) async => (await db.reportPeriodo(
        mese,
        mese,
      )).uscitePerConto[contoId]![categoriaId]!.abs();
      expect(await uscite(Mese(2026, 12)), 3);
      expect(await uscite(Mese(2027, 1)), 60);
      expect(await uscite(Mese(2027, 2)), 192);
    });

    test('in attesa della banca: da 15 giorni prima, il 1° compreso', () async {
      final righe = await db.movimentiInAttesaBanca(
        contoId,
        oggi: DateTime(2027, 2, 16),
      );
      expect({for (final r in righe) r.importo}, {-64, -128});
    });

    test('nuovo anno: il saldo riportato si ferma al 31 dicembre', () async {
      final nuovo = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(nuovo.close);
      await preparaNuovoAnno(
        da: db,
        a: nuovo,
        partenza: Mese(2027, 1),
        modello: null,
      );
      final saldo = await nuovo
          .customSelect('SELECT sum(importo) AS s FROM transazioni')
          .getSingle();
      expect(saldo.read<int>('s'), -3);
    });
  });
}

String _due(int n) => n.toString().padLeft(2, '0');
