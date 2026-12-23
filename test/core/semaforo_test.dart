// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/semaforo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('semaforo dei mesi', () {
    expect(semaforoMese(assegnato: 0, speso: 0), isNull);
    expect(semaforoMese(assegnato: 10000, speso: 8999), Semaforo.verde);
    expect(semaforoMese(assegnato: 10000, speso: 9000), Semaforo.giallo);
    expect(semaforoMese(assegnato: 10000, speso: 10000), Semaforo.giallo);
    expect(semaforoMese(assegnato: 10000, speso: 10001), Semaforo.rosso);
    expect(semaforoMese(assegnato: 0, speso: 1), Semaforo.rosso);
    expect(percentualeSpeso(assegnato: 211500, speso: 144603), 68);
    expect(percentualeSpeso(assegnato: 0, speso: 5), isNull);
  });

  group('calendario della spesa', () {
    const novembre = Mese(2026, 11);
    MovimentoGiorno uscita(int giorno, int importo, {bool fissa = false}) =>
        MovimentoGiorno(
          data: DateTime(2026, 11, giorno),
          importo: -importo,
          fissa: fissa,
        );

    final movimenti = [
      uscita(1, 75000, fissa: true),
      uscita(2, 1000),
      uscita(3, 3000),
      uscita(3, 1000),
      uscita(4, 9000),
      MovimentoGiorno(data: DateTime(2026, 11, 4), importo: 1000), // rimborso
      MovimentoGiorno(
        data: DateTime(2026, 11, 5),
        importo: -50000,
        trasferimento: true,
      ),
      MovimentoGiorno(
        data: DateTime(2026, 11, 6),
        importo: -50000,
        saldoIniziale: true,
      ),
      MovimentoGiorno(data: DateTime(2026, 10, 31), importo: -9999),
    ];

    test('mese passato: media su tutti i giorni', () {
      final c = calcolaCalendario(
        mese: novembre,
        movimenti: movimenti,
        oggi: DateTime(2027, 1, 10),
      );
      expect(c.giorni, hasLength(30));
      expect(c.giorniContati, 30);
      // Variabile: 10 + 40 + 80 = 130 €, media 4,33 €.
      expect(c.totaleVariabile, 13000);
      expect(c.media, 433);
      expect(c.giorni[0].fissa, 75000);
      expect(c.semaforo(c.giorni[0]), isNull); // solo spesa fissa
      // Ogni giorno con spesa supera il doppio della media: tutti rossi.
      expect(c.semaforo(c.giorni[1]), Semaforo.rosso); // 10 €
      expect(c.semaforo(c.giorni[2]), Semaforo.rosso); // 40 €
      expect(c.giorni[3].variabile, 8000); // 90 − 10 di rimborso
      expect(c.semaforo(c.giorni[4]), isNull); // trasferimento
      expect(c.semaforo(c.giorni[5]), isNull); // saldo iniziale
    });

    test('marzo 2024: il 31 c\'è anche se inizia l\'ora legale', () {
      // Con TZ=Europe/Rome il 31 marzo 2024 dura 23 ore: sottrarre 24 ore
      // dal 1° aprile dava il 30.
      final c = calcolaCalendario(
        mese: const Mese(2024, 3),
        movimenti: [
          MovimentoGiorno(data: DateTime(2024, 3, 31), importo: -500),
        ],
        oggi: DateTime(2024, 5, 1),
      );
      expect(c.giorni, hasLength(31));
      expect(c.giorni[30].variabile, 500);
    });

    test('mese in corso: media sui giorni fino a oggi', () {
      final c = calcolaCalendario(
        mese: novembre,
        movimenti: movimenti,
        oggi: DateTime(2026, 11, 4),
      );
      expect(c.giorniContati, 4);
      // Media 32,50 €: 40 € è giallo, 10 € verde, 80 € rosso.
      expect(c.semaforo(c.giorni[2]), Semaforo.giallo);
      expect(c.semaforo(c.giorni[1]), Semaforo.verde);
      expect(c.semaforo(c.giorni[3]), Semaforo.rosso);
    });

    test('mese futuro: nessun colore', () {
      final c = calcolaCalendario(
        mese: novembre,
        movimenti: movimenti,
        oggi: DateTime(2026, 10, 1),
      );
      expect(c.giorniContati, 0);
      expect(c.semaforo(c.giorni[2]), isNull);
    });
  });
}
