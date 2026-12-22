// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/struttura_iniziale.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/ui/formati.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Lingua.codice = 'it');

  test('senza app la lingua è l\'italiano', () {
    expect(Lingua.codice, 'it');
    expect(formattaImporto(280637), '2.806,37');
    expect(Mese(2026, 11).nome, 'novembre 2026');
    expect(meseAbbreviato(Mese(2026, 11)), 'nov');
    expect(dataCompleta(DateTime(2026, 11, 14)), '14/11/2026');
  });

  test('una lingua non supportata ripiega sull\'italiano', () {
    Lingua.imposta('fr');
    expect(Lingua.codice, 'it');
    Lingua.imposta('en');
    expect(Lingua.codice, 'en');
  });

  group('in inglese', () {
    setUp(() => Lingua.imposta('en'));

    test('i mesi hanno il nome inglese', () {
      expect(Mese(2026, 11).nome, 'November 2026');
      expect(titoloMese(Mese(2026, 1)), 'January 2026');
      expect(
        titoloPeriodo(Mese(2026, 9), Mese(2026, 11)),
        'September – November 2026',
      );
      expect(meseBreve(Mese(2026, 3)), 'Mar 2026');
    });

    test(
      'gli importi hanno la virgola per le migliaia e il punto decimale',
      () {
        expect(formattaImporto(280637), '2,806.37');
        expect(formattaImporto(-31240), '−312.40');
        expect(formattaImporto(123456789), '1,234,567.89');
        expect(formattaImporto(-31240, conValuta: true), '−€312.40');
        expect(formattaImporto(5, conValuta: true), '€0.05');
        expect(formattaImportoBreve(620000), '6,200');
        expect(formattaImportoBreve(135050), '1,350.50');
        expect(formattaEuroInteri(-1260), '−13');
      },
    );

    test('quello che si formatta si rilegge', () {
      for (final c in [0, 5, 99, 100, 123456, -31240, 280637, 123456789]) {
        expect(analizzaImporto(formattaImporto(c)), c);
        expect(analizzaImporto(formattaImporto(c, conValuta: true)), c);
      }
    });

    test('si rilegge anche la sola virgola delle migliaia', () {
      expect(analizzaImporto('1,234'), 123400);
      expect(analizzaImporto('1,234,567'), 123456700);
      expect(analizzaImporto('12,5'), 1250);
    });
  });

  test('i dati di esempio e la struttura iniziale seguono la lingua', () async {
    Lingua.imposta('en');
    final db = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(db.close);
    final id = await caricaDatiEsempio(db);
    // I test ritrovano le righe con il nome italiano.
    expect(id.conti.keys, contains('Conto corrente'));
    expect(
      (await db.select(db.conti).get()).map((c) => c.nome),
      contains('Checking account'),
    );
    expect(
      (await db.select(db.categorie).get()).map((c) => c.nome),
      contains('Rent'),
    );
    final vuoto = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(vuoto.close);
    await creaStrutturaIniziale(vuoto);
    expect(
      (await vuoto.select(vuoto.gruppiCategorie).get()).map((g) => g.nome),
      ['Fixed costs', 'Daily life', 'Goals'],
    );
  });

  test('i rifiuti del database seguono la lingua', () {
    final e = OperazioneNonConsentita(MotivoRifiuto.contoConRicorrenti, 3);
    expect(e.messaggio, contains('3 ricorrenti'));
    Lingua.imposta('en');
    expect(e.messaggio, contains('3 recurring'));
    expect(
      OperazioneNonConsentita.parti(ErroreParti.menoDiDue).messaggio,
      'At least two parts are needed.',
    );
    expect(CategoriaConRicorrenti(1).messaggio, contains('1 active'));
  });

  test('gli errori dei servizi seguono la lingua', () {
    ErroreBanca errore() {
      try {
        leggiChiavePem('niente');
      } on ErroreBanca catch (e) {
        return e;
      }
      throw StateError('doveva fallire');
    }

    expect(errore().messaggio, contains('chiave privata RSA'));
    Lingua.imposta('en');
    expect(errore().messaggio, contains('RSA private key'));
  });

  group('i formati misti si leggono in entrambe le lingue', () {
    for (final lingua in ['it', 'en']) {
      test(lingua, () {
        Lingua.imposta(lingua);
        expect(analizzaImporto('2.806,37'), 280637);
        expect(analizzaImporto('2,806.37'), 280637);
        expect(analizzaImporto('€12.50'), 1250);
        expect(analizzaImporto('-312,40 €'), -31240);
        expect(analizzaImporto('85'), 8500);
        expect(analizzaImporto('0,5'), 50);
      });
    }
  });
}
