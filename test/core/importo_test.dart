// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _calcoli();
  group('formattaImporto', () {
    test('usa punto per le migliaia e virgola per i decimali', () {
      expect(formattaImporto(280637), '2.806,37');
      expect(formattaImporto(857897), '8.578,97');
      expect(formattaImporto(600000), '6.000,00');
      expect(formattaImporto(100000000), '1.000.000,00');
    });

    test('gestisce importi piccoli e zero', () {
      expect(formattaImporto(0), '0,00');
      expect(formattaImporto(10), '0,10');
      expect(formattaImporto(5), '0,05');
      expect(formattaImporto(8500), '85,00');
    });

    test('usa il segno meno tipografico', () {
      expect(formattaImporto(-31240), '−312,40');
      expect(formattaImporto(-1450), '−14,50');
      expect(formattaImporto(-5), '−0,05');
    });

    test('aggiunge il simbolo dell euro a richiesta', () {
      expect(formattaImporto(14000, conValuta: true), '140,00 €');
    });
  });

  test('formattaImportoBreve toglie i decimali solo se zero', () {
    expect(formattaImportoBreve(620000), '6.200');
    expect(formattaImportoBreve(135050), '1.350,50');
  });

  group('analizzaImporto', () {
    test('legge il formato italiano', () {
      expect(analizzaImporto('2.806,37'), 280637);
      expect(analizzaImporto('2806,37'), 280637);
      expect(analizzaImporto('1.000.000'), 100000000);
      expect(analizzaImporto('85'), 8500);
      expect(analizzaImporto('0,5'), 50);
      expect(analizzaImporto(',99'), 99);
    });

    test('legge i negativi e ignora euro e spazi', () {
      expect(analizzaImporto('−312,40'), -31240);
      expect(analizzaImporto('-312,40 €'), -31240);
      expect(analizzaImporto(' € 1 234,56 '), 123456);
      expect(analizzaImporto('+12'), 1200);
    });

    test('accetta il punto decimale se seguito da una o due cifre', () {
      expect(analizzaImporto('312.40'), 31240);
      expect(analizzaImporto('312.4'), 31240);
      expect(analizzaImporto('1.234'), 123400);
    });

    test('non perde centesimi dove un double sbaglierebbe', () {
      // 0,1 + 0,2 in virgola mobile non fa 0,3.
      expect(
        analizzaImporto('0,10') + analizzaImporto('0,20'),
        analizzaImporto('0,30'),
      );
      expect(analizzaImporto('1.446,03'), 144603);
    });

    test('rifiuta testi che non sono importi', () {
      for (final t in ['', 'abc', '12,345', '1,2,3', '€', '-', '12a']) {
        expect(
          () => analizzaImporto(t),
          throwsA(isA<ImportoNonValido>()),
          reason: t,
        );
      }
    });

    test('i punti delle migliaia vogliono gruppi di tre cifre', () {
      for (final t in [
        '0.125',
        '.125',
        '1.2345',
        '1234.567',
        '12.50.3',
        '1.2,50',
        '0.125,50',
        '1..234',
      ]) {
        expect(
          () => analizzaImporto(t),
          throwsA(isA<ImportoNonValido>()),
          reason: t,
        );
      }
      expect(
        () => calcolaImporto('200*0.125'),
        throwsA(isA<ImportoNonValido>()),
      );
      expect(analizzaImporto('-1.234'), -123400);
      expect(analizzaImporto('12.345.678,9'), 1234567890);
    });

    test('è l inverso di formattaImporto', () {
      for (final c in [0, 1, 99, 100, -31240, 857897, 123456789]) {
        expect(analizzaImporto(formattaImporto(c)), c);
      }
    });
  });
}

void _calcoli() {
  group('calcolaImporto', () {
    test('numeri semplici come analizzaImporto', () {
      expect(calcolaImporto('2.806,37'), 280637);
      expect(calcolaImporto('-312,40 €'), -31240);
      expect(calcolaImporto('85'), 8500);
    });
    test('somma e sottrazione', () {
      expect(calcolaImporto('200+50'), 25000);
      expect(calcolaImporto('200,00 + 49,99'), 24999);
      expect(calcolaImporto('100−30'), 7000);
      expect(calcolaImporto('10-25'), -1500);
    });
    test('moltiplicazione, divisione e precedenza', () {
      expect(calcolaImporto('12,50*3'), 3750);
      expect(calcolaImporto('12,50×3'), 3750);
      expect(calcolaImporto('10+2x3'), 1600);
      expect(calcolaImporto('90/4'), 2250);
      expect(calcolaImporto('100÷3'), 3333);
      expect(calcolaImporto('200:8'), 2500);
    });
    test('parentesi e segni', () {
      expect(calcolaImporto('(100-20)/3'), 2667);
      expect(calcolaImporto('2*(3+4)'), 1400);
      expect(calcolaImporto('-(5+5)'), -1000);
      expect(calcolaImporto('5+-2'), 300);
    });
    test('niente errori da virgola mobile', () {
      expect(calcolaImporto('0,1+0,2'), 30);
      expect(calcolaImporto('1,10*3'), 330);
      expect(calcolaImporto('0,10/3*3'), 10);
    });
    test('arrotonda a metà via dallo zero', () {
      expect(calcolaImporto('0,01/2'), 1);
      expect(calcolaImporto('-0,01/2'), -1);
      expect(calcolaImporto('1/3'), 33);
    });
    test('operatore iniziale parte dal valore attuale', () {
      expect(calcolaImporto('+50', base: 20000), 25000);
      expect(calcolaImporto('*2', base: 20000), 40000);
      expect(calcolaImporto('/4', base: 20000), 5000);
      expect(calcolaImporto('+50*2', base: 20000), 30000);
      expect(calcolaImporto('+50'), 5000);
      expect(calcolaImporto('-50', base: 20000), 15000);
      expect(calcolaImporto('-50+10', base: 20000), 16000);
      expect(calcolaImporto('- 10*2', base: 20000), 18000);
      // Il meno tipografico è il segno di un importo scritto dall'app.
      expect(calcolaImporto('−50,00', base: 20000), -5000);
      expect(calcolaImporto('0-50', base: 20000), -5000);
      expect(calcolaImporto('-50'), -5000);
      expect(calcolaImporto('200,00+50', base: 20000), 25000);
    });
    test('errori', () {
      for (final t in [
        '',
        '+',
        '2+',
        '(2',
        '2)',
        '5/0',
        'abc',
        '2**3',
        '1,234+1',
      ]) {
        expect(
          () => calcolaImporto(t),
          throwsA(isA<ImportoNonValido>()),
          reason: t,
        );
      }
    });
  });

  test('formattaEuroInteri arrotonda anche i negativi', () {
    expect(formattaEuroInteri(1260), '13');
    expect(formattaEuroInteri(1240), '12');
    expect(formattaEuroInteri(-1260), '${segnoMeno}13');
    expect(formattaEuroInteri(-1240), '${segnoMeno}12');
    expect(formattaEuroInteri(-1250), '${segnoMeno}13');
    expect(formattaEuroInteri(119950), '1.200');
  });

  test('un importo troppo lungo non è valido', () {
    expect(
      () => analizzaImporto('99999999999999999999'),
      throwsA(isA<ImportoNonValido>()),
    );
    expect(
      () => calcolaImporto('1+99999999999999999999'),
      throwsA(isA<ImportoNonValido>()),
    );
    expect(analizzaImporto('000000000000000000012,50'), 1250);
    expect(analizzaImporto('999999999999999,99'), 99999999999999999);
  });

  group('analizzaImporto e centesimiDaTesto leggono diversamente', () {
    // Differenze volute: il campo digitato (analizzaImporto) segue la lingua
    // e rifiuta ciò che è ambiguo; la lettura di file YNAB e fogli
    // (centesimiDaTesto) non sa la lingua e deve accettare tutto ciò che
    // trova. Fonderli cambierebbe i risultati: vedi il commento in importo.dart.
    tearDown(() => Lingua.codice = 'it');

    test('un solo separatore seguito da tre cifre', () {
      // "1.234" è un migliaio per entrambi.
      expect(analizzaImporto('1.234'), 123400);
      expect(centesimiDaTesto('1.234'), 123400);
      // "1,234": per il campo digitato dipende dalla lingua, per i file no.
      expect(() => analizzaImporto('1,234'), throwsA(isA<ImportoNonValido>()));
      Lingua.codice = 'en';
      expect(analizzaImporto('1,234'), 123400);
      expect(centesimiDaTesto('1,234'), 123400);
    });

    test('davanti solo zero', () {
      expect(() => analizzaImporto('0.123'), throwsA(isA<ImportoNonValido>()));
      expect(centesimiDaTesto('0.123'), 12);
    });

    test('tre o più decimali', () {
      expect(() => analizzaImporto('12,345'), throwsA(isA<ImportoNonValido>()));
      expect(centesimiDaTesto('12,345'), 1234500);
      expect(
        () => analizzaImporto('12,3456'),
        throwsA(isA<ImportoNonValido>()),
      );
      expect(centesimiDaTesto('12,3456'), 1235);
    });

    test('forme dei file: parentesi, meno in coda, EUR', () {
      expect(centesimiDaTesto('(12,00)'), -1200);
      expect(centesimiDaTesto('12,00-'), -1200);
      expect(centesimiDaTesto('EUR 12,00'), 1200);
      expect(
        () => analizzaImporto('(12,00)'),
        throwsA(isA<ImportoNonValido>()),
      );
      expect(() => analizzaImporto('12,00-'), throwsA(isA<ImportoNonValido>()));
    });
  });
}
