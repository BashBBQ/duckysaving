// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('scadenza', () {
    test('mensile dal 31: fine febbraio e poi di nuovo il 31', () {
      final inizio = DateTime(2026, 1, 31);
      expect(
        [for (var n = 0; n < 4; n++) scadenza(inizio, Frequenza.mensile, n)],
        [
          DateTime(2026, 1, 31),
          DateTime(2026, 2, 28),
          DateTime(2026, 3, 31),
          DateTime(2026, 4, 30),
        ],
      );
    });

    test('settimanale e ogni 2 settimane attraversano i mesi', () {
      final inizio = DateTime(2026, 11, 26);
      expect(scadenza(inizio, Frequenza.settimanale, 1), DateTime(2026, 12, 3));
      expect(
        scadenza(inizio, Frequenza.ogniDueSettimane, 3),
        DateTime(2027, 1, 7),
      );
    });

    test('trimestrale, semestrale e annuale attraversano gli anni', () {
      final inizio = DateTime(2026, 11, 15);
      expect(scadenza(inizio, Frequenza.trimestrale, 1), DateTime(2027, 2, 15));
      expect(scadenza(inizio, Frequenza.semestrale, 3), DateTime(2028, 5, 15));
      expect(scadenza(inizio, Frequenza.ogniDueMesi, 1), DateTime(2027, 1, 15));
      expect(
        scadenza(DateTime(2028, 2, 29), Frequenza.annuale, 1),
        DateTime(2029, 2, 28),
      );
    });
  });

  group('scadenze dovute', () {
    test('recupera tutte le volte arretrate fino a oggi compreso', () {
      final dovute = scadenzeDovute(
        inizio: DateTime(2026, 9, 1),
        frequenza: Frequenza.mensile,
        generate: 1,
        oggi: DateTime(2026, 11, 1, 18, 30),
      );
      expect(dovute.map((s) => s.numero), [1, 2]);
      expect(dovute.map((s) => s.data), [
        DateTime(2026, 10, 1),
        DateTime(2026, 11, 1),
      ]);
    });

    test('niente prima della prima scadenza', () {
      expect(
        scadenzeDovute(
          inizio: DateTime(2026, 12, 1),
          frequenza: Frequenza.mensile,
          generate: 0,
          oggi: DateTime(2026, 11, 30),
        ),
        isEmpty,
      );
    });

    test('la data di fine ferma la serie', () {
      final dovute = scadenzeDovute(
        inizio: DateTime(2026, 1, 10),
        frequenza: Frequenza.mensile,
        generate: 0,
        oggi: DateTime(2026, 11, 16),
        fine: DateTime(2026, 3, 10),
      );
      expect(dovute, hasLength(3));
      expect(
        prossimaScadenza(
          inizio: DateTime(2026, 1, 10),
          frequenza: Frequenza.mensile,
          generate: 3,
          fine: DateTime(2026, 3, 10),
        ),
        isNull,
      );
    });

    test('un inizio molto lontano non genera senza limite', () {
      final dovute = scadenzeDovute(
        inizio: DateTime(1900),
        frequenza: Frequenza.settimanale,
        generate: 0,
        oggi: DateTime(2026, 11, 16),
      );
      expect(dovute, hasLength(massimoScadenzeArretrate));
    });
  });

  group('frequenze di YNAB', () {
    List<DateTime> prime(DateTime inizio, Frequenza f, int quante) => [
      for (var n = 0; n < quante; n++) scadenza(inizio, f, n),
    ];

    test('ogni giorno e ogni 4 settimane', () {
      final inizio = DateTime(2026, 12, 30);
      expect(prime(inizio, Frequenza.giornaliera, 3), [
        DateTime(2026, 12, 30),
        DateTime(2026, 12, 31),
        DateTime(2027, 1, 1),
      ]);
      expect(
        scadenza(inizio, Frequenza.ogniQuattroSettimane, 1),
        DateTime(2027, 1, 27),
      );
    });

    test('due volte al mese: il giorno e 15 giorni dopo', () {
      expect(prime(DateTime(2026, 1, 10), Frequenza.dueVolteAlMese, 4), [
        DateTime(2026, 1, 10),
        DateTime(2026, 1, 25),
        DateTime(2026, 2, 10),
        DateTime(2026, 2, 25),
      ]);
    });

    test('due volte al mese oltre il 15: il giorno e 15 giorni prima', () {
      expect(prime(DateTime(2026, 1, 30), Frequenza.dueVolteAlMese, 4), [
        DateTime(2026, 1, 30),
        DateTime(2026, 2, 15),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 15),
      ]);
    });

    test('ogni 4 mesi e ogni 2 anni', () {
      final inizio = DateTime(2024, 2, 29);
      expect(
        scadenza(inizio, Frequenza.ogniQuattroMesi, 1),
        DateTime(2024, 6, 29),
      );
      expect(scadenza(inizio, Frequenza.ogniDueAnni, 1), DateTime(2026, 2, 28));
    });

    test('una volta sola: una scadenza e poi la serie è finita', () {
      final inizio = DateTime(2026, 11, 20);
      expect(
        scadenzeDovute(
          inizio: inizio,
          frequenza: Frequenza.unaVolta,
          generate: 0,
          oggi: DateTime(2027, 1, 1),
        ).map((s) => s.data),
        [inizio],
      );
      expect(
        prossimaScadenza(
          inizio: inizio,
          frequenza: Frequenza.unaVolta,
          generate: 1,
        ),
        isNull,
      );
    });
  });

  group('scadenze previste', () {
    test('solo dopo oggi ed entro fine mese', () {
      // Settimanale dal 1 novembre: 1, 8, 15, 22, 29. Oggi il 22: resta il 29.
      expect(
        scadenzePreviste(
          inizio: DateTime(2026, 11, 1),
          frequenza: Frequenza.settimanale,
          generate: 3,
          oggi: DateTime(2026, 11, 22),
          finoA: DateTime(2026, 11, 30),
        ),
        [DateTime(2026, 11, 29)],
      );
    });

    test('una serie finita prima della fine del mese si ferma alla fine', () {
      expect(
        scadenzePreviste(
          inizio: DateTime(2026, 11, 23),
          frequenza: Frequenza.giornaliera,
          generate: 0,
          oggi: DateTime(2026, 11, 22),
          finoA: DateTime(2026, 11, 30),
          fine: DateTime(2026, 11, 25),
        ).length,
        3,
      );
    });
  });

  test('importo riportato al mese', () {
    expect(centesimiAlMese(12000, Frequenza.annuale), 1000);
    expect(centesimiAlMese(1000, Frequenza.settimanale), 4333);
    expect(centesimiAlMese(5000, Frequenza.mensile), 5000);
    expect(centesimiAlMese(6000, Frequenza.trimestrale), 2000);
    expect(centesimiAlMese(24000, Frequenza.ogniDueAnni), 1000);
    expect(centesimiAlMese(-1000, Frequenza.settimanale), -4333);
    expect(centesimiAlMese(9999, Frequenza.unaVolta), 0);
  });
}
