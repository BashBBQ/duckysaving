// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ui' show Locale;

// Saldo della banca: lettura dei tipi, confronto con DuckySaving, testi e
// salvataggio sul dispositivo (non nel budget).
import 'dart:convert';

import 'package:duckysaving/banche/enable_banking.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/core/movimenti_banca.dart' show MovimentoSospeso;
import 'package:duckysaving/core/saldo_banca.dart';
import 'package:flutter_test/flutter_test.dart';

import '../banche/enable_banking_test.dart' show chiavePkcs1;

Map<String, Object?> _saldo(String tipo, String importo, [String v = 'EUR']) =>
    {
      'balance_type': tipo,
      'balance_amount': {'currency': v, 'amount': importo},
      'reference_date': '2026-12-05',
    };

final _ora = DateTime(2026, 12, 6, 9, 40);

void main() {
  final l = lookupAppLocalizations(const Locale('it'));
  group('saldiDaJson', () {
    test('contabile e disponibile, in centesimi interi', () {
      final s = saldiDaJson([
        _saldo('CLAV', '1500.10'),
        _saldo('CLBD', '1234.56'),
      ], quando: _ora);
      expect(s.contabile!.centesimi, 123456);
      expect(s.disponibile!.centesimi, 150010);
      expect(s.contabile!.data, DateTime(2026, 12, 5));
      expect(s.valuta, 'EUR');
      expect(s.perConfronto!.tipo, TipoSaldoBanca.contabile);
    });

    test('il saldo negativo e gli altri tipi ignorati', () {
      final s = saldiDaJson([
        _saldo('XPCD', '9.99'),
        _saldo('ITBD', '-20.5'),
      ], quando: _ora);
      expect(s.contabile!.centesimi, -2050);
      expect(s.disponibile, isNull);
    });

    test('solo il disponibile: si confronta quello', () {
      final s = saldiDaJson([_saldo('ITAV', '10.00')], quando: _ora);
      expect(s.contabile, isNull);
      expect(s.perConfronto!.tipo, TipoSaldoBanca.disponibile);
    });

    test('nessun saldo o righe illeggibili: vuoto, senza errori', () {
      expect(saldiDaJson([], quando: _ora).vuoto, isTrue);
      final s = saldiDaJson([
        'x',
        {'balance_type': 'CLBD'},
        _saldo('CLBD', 'abc'),
      ], quando: _ora);
      expect(s.vuoto, isTrue);
    });
  });

  group('confronto', () {
    final saldi = saldiDaJson([_saldo('CLBD', '100.00')], quando: _ora);

    test('differenza = app meno banca', () {
      expect(confrontaSaldo(saldi, 10250)!.differenza, 250);
      expect(confrontaSaldo(saldi, 9000)!.differenza, -1000);
      expect(confrontaSaldo(saldi, 10000)!.coincide, isTrue);
    });

    test('valuta diversa dall\'euro: non si confronta', () {
      final usd = saldiDaJson([_saldo('CLBD', '1.00', 'USD')], quando: _ora);
      expect(confrontaSaldo(usd, 100), isNull);
      expect(testoConfrontoSaldo(l, usd, 100).single, contains('USD'));
    });

    test('testi in italiano', () {
      expect(testoConfrontoSaldo(l, null, 0), isEmpty);
      expect(
        testoConfrontoSaldo(l, SaldiBanca(letti: _ora), 0).single,
        'La banca non fornisce il saldo del conto.',
      );
      final uguali = testoConfrontoSaldo(l, saldi, 10000);
      expect(uguali.first, contains('contabile, letto il 6/12 alle 9:40'));
      expect(uguali.first, contains('100,00 €'));
      expect(uguali.last, 'I saldi coincidono.');
      final piu = testoConfrontoSaldo(l, saldi, 10250);
      expect(piu.last, 'Differenza: 2,50 € in più in DuckySaving.');
      final meno = testoConfrontoSaldo(l, saldi, 9000);
      expect(meno.last, contains('10,00 € in meno'));
    });

    test(
      'contabile diverso ma disponibile uguale: confronta il disponibile',
      () {
        final s = saldiDaJson([
          _saldo('CLBD', '291.39'),
          _saldo('CLAV', '65.39'),
        ], quando: _ora);
        final t = testoConfrontoSaldo(l, s, 6539);
        expect(t.first, contains('disponibile'));
        expect(t[1], 'I saldi coincidono.');
        expect(t.last, contains('291,39 €'));
        // Se nemmeno il disponibile torna, resta il contabile.
        expect(testoConfrontoSaldo(l, s, 100).first, contains('contabile'));
      },
    );

    test('solo disponibile: lo dice', () {
      final d = saldiDaJson([_saldo('CLAV', '5.00')], quando: _ora);
      final t = testoConfrontoSaldo(l, d, 500);
      expect(t.first, contains('disponibile'));
      expect(t.last, contains('solo il saldo disponibile'));
    });
  });

  group('conti di accantonamento', () {
    test('il saldo dei conti segnati si somma e Hype coincide', () {
      final saldi = saldiDaJson([_saldo('CLBD', '291.39')], quando: _ora);
      final t = testoConfrontoSaldo(
        l,
        saldi,
        5940,
        inAttesa: [MovimentoInAttesa(importo: -599, nome: 'Telefono')],
        accantonati: [ContoAccantonato(nome: 'Bombardini 2027', saldo: 22600)],
      );
      expect(t[0], contains('DuckySaving: 285,40 €'));
      expect(t[1], 'Saldo disponibile: 65,39 €');
      expect(t[2], contains('Bombardini 2027 226,00 €'));
      expect(t[3], 'In attesa di addebito: 5,99 € (Telefono).');
      expect(t.any((r) => r.startsWith('Differenza')), isFalse);
    });

    test('saldo disponibile: contabile meno sospesi e accantonamenti', () {
      final saldi = saldiDaJson([_saldo('CLBD', '516.64')], quando: _ora);
      final t = testoConfrontoSaldo(
        l,
        saldi,
        29064,
        accantonati: [ContoAccantonato(nome: 'Bombardini 2027', saldo: 22600)],
        sospesi: [
          MovimentoSospeso(importo: -1420, nome: 'A'),
          MovimentoSospeso(importo: -400, nome: 'B'),
          MovimentoSospeso(importo: -3012, nome: 'C'),
        ],
      );
      expect(t[1], 'Saldo disponibile: 242,32 €');
      expect(t[2], startsWith('Compresi gli accantonamenti'));
    });

    test('senza sospesi né accantonati il disponibile non compare', () {
      final saldi = saldiDaJson([_saldo('CLBD', '10.00')], quando: _ora);
      expect(
        testoConfrontoSaldo(
          l,
          saldi,
          1000,
        ).any((r) => r.contains('disponibile:')),
        isFalse,
      );
    });

    test('senza accantonati la riga non compare', () {
      final saldi = saldiDaJson([_saldo('CLBD', '10.00')], quando: _ora);
      expect(
        testoConfrontoSaldo(l, saldi, 1000).any((r) => r.contains('Compresi')),
        isFalse,
      );
    });
  });

  group('addebiti in attesa', () {
    final saldi = saldiDaJson([_saldo('CLBD', '186.46')], quando: _ora);
    MovimentoInAttesa m(int importo, String nome) =>
        MovimentoInAttesa(importo: importo, nome: nome);

    test('differenza spiegata per intero: nessun avviso', () {
      final t = testoConfrontoSaldo(
        l,
        saldi,
        18047,
        inAttesa: [m(-599, 'Telefono')],
      );
      expect(t[1], 'In attesa di addebito: 5,99 € (Telefono).');
      expect(t.any((r) => r.startsWith('Differenza')), isFalse);
    });

    test('spiegata in parte: parte spiegata e resto', () {
      final t = testoConfrontoSaldo(
        l,
        saldi,
        17047,
        inAttesa: [m(-599, 'Telefono')],
      );
      expect(t[1], 'In attesa di addebito: 5,99 € (Telefono).');
      expect(t[2], 'Differenza: 10,00 € in meno in DuckySaving.');
    });

    test('si scelgono solo i movimenti che spiegano', () {
      final t = testoConfrontoSaldo(
        l,
        saldi,
        18047,
        inAttesa: [m(-2000, 'Spesa'), m(-400, 'A'), m(-199, 'B')],
      );
      expect(t[1], 'In attesa di addebito: 5,99 € (A, B).');
      expect(t, hasLength(2));
    });

    test('accrediti e addebiti insieme', () {
      expect(
        testoConfrontoSaldo(
          l,
          saldi,
          19646,
          inAttesa: [m(1000, 'Rimborso')],
        )[1],
        'In attesa di accredito: 10,00 € (Rimborso).',
      );
      final misti = testoConfrontoSaldo(
        l,
        saldi,
        19047,
        inAttesa: [m(1000, 'Rimborso'), m(-599, 'Telefono')],
      );
      expect(misti[1], 'In attesa di accredito: 4,01 € (Rimborso, Telefono).');
      expect(misti, hasLength(2));
    });

    test('segno opposto o importo troppo grande: resta la differenza', () {
      final t = testoConfrontoSaldo(
        l,
        saldi,
        18047,
        inAttesa: [m(599, 'Entrata'), m(-600, 'Altro')],
      );
      expect(t[1], 'Differenza: 5,99 € in meno in DuckySaving.');
    });

    test('saldi uguali: i movimenti in attesa non contano', () {
      final t = testoConfrontoSaldo(
        l,
        saldi,
        18646,
        inAttesa: [m(-599, 'Telefono')],
      );
      expect(t[1], 'I saldi coincidono.');
    });
  });

  group('salvataggio sul dispositivo', () {
    test('andata e ritorno nel portachiavi', () async {
      final memoria = PortachiaviMemoria();
      final segreti = SegretiBanca(memoria);
      expect(await segreti.saldi('h1'), isNull);
      final s = saldiDaJson([
        _saldo('CLBD', '12.34'),
        _saldo('CLAV', '20.00'),
      ], quando: _ora);
      // Il vecchio saldo del portachiavi: non si scrive più, si legge e basta.
      memoria.valori['enablebanking.saldo.h1'] = s.toJson();
      final letto = (await segreti.saldi('h1'))!;
      expect(letto.contabile!.centesimi, 1234);
      expect(letto.disponibile!.centesimi, 2000);
      expect(letto.letti, _ora);
      await segreti.eliminaSaldi('h1');
      expect(await segreti.saldi('h1'), isNull);
    });

    test('conti di accantonamento: salvati e tolti', () async {
      final segreti = SegretiBanca(PortachiaviMemoria());
      expect(await segreti.accantonati('h1'), isEmpty);
      await segreti.salvaAccantonati('h1', ['a', 'b']);
      expect(await segreti.accantonati('h1'), ['a', 'b']);
      await segreti.salvaAccantonati('h1', []);
      expect(await segreti.accantonati('h1'), isEmpty);
    });

    test('valore rovinato: nessun saldo, senza errori', () async {
      final memoria = PortachiaviMemoria();
      memoria.valori['enablebanking.saldo.h1'] = 'non json';
      expect(await SegretiBanca(memoria).saldi('h1'), isNull);
    });
  });

  test('EnableBanking.saldi chiama /balances e legge «balances»', () async {
    late Uri chiamato;
    final client = EnableBanking(
      idApp: 'id-app',
      chiave: leggiChiavePem(chiavePkcs1),
      trasporto: (metodo, uri, intestazioni, corpo) async {
        chiamato = uri;
        return (
          stato: 200,
          corpo: jsonEncode({
            'balances': [_saldo('CLBD', '1.00')],
          }),
        );
      },
    );
    final righe = await client.saldi('u/1');
    expect(chiamato.path, endsWith('/accounts/u%2F1/balances'));
    expect(saldiDaJson(righe, quando: _ora).contabile!.centesimi, 100);
  });

  test('banca senza saldi (errore HTTP): ErroreBanca, non altro', () async {
    final client = EnableBanking(
      idApp: 'id-app',
      chiave: leggiChiavePem(chiavePkcs1),
      trasporto: (m, u, i, c) async =>
          (stato: 403, corpo: jsonEncode({'message': 'no'})),
    );
    await expectLater(client.saldi('u'), throwsA(isA<ErroreBanca>()));
  });
}
