// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/importa/importa_ynab4.dart';
import 'package:duckysaving/importa/ynab4.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Righe di un CSV come lo scrive YNAB 4: tabulazioni, testi tra virgolette,
/// importi e date senza, BOM all'inizio.
String csvYnab(List<String> intestazione, List<List<String>> righe) {
  String campo(String c) =>
      RegExp(r'^-?€|^\d').hasMatch(c) || c.length == 1 ? c : '"$c"';
  return '﻿${[intestazione.map((h) => '"$h"').join('\t'), for (final r in righe) r.map((c) => c.isEmpty ? '' : campo(c)).join('\t')].join('\r\n')}\r\n';
}

const _intestazioneRegistro = [
  'Account', 'Flag', 'Check Number', 'Date', 'Payee', 'Category', //
  'Master Category', 'Sub Category', 'Memo', 'Outflow', 'Inflow', 'Cleared',
  'Running Balance',
];

/// Riga del registro con dati inventati.
List<String> riga(
  String conto,
  String data,
  String beneficiario, {
  String categoria = '',
  String nota = '',
  String uscita = '€0,00',
  String entrata = '€0,00',
  String stato = 'C',
}) {
  var gruppo = '', sotto = '';
  if (categoria.startsWith('Vecchie:')) {
    gruppo = 'Hidden Categories';
    sotto = 'Vecchie ` ${categoria.substring(8)} ` A3';
  } else if (categoria.contains(':')) {
    gruppo = categoria.split(':').first;
    sotto = categoria.split(':').last;
  }
  return [
    conto, '', '', data, beneficiario, categoria, gruppo, sotto, nota, //
    uscita, entrata, stato, '€0,00',
  ];
}

const _entrata = 'Income:Available this month';

final registroFinto = csvYnab(_intestazioneRegistro, [
  riga(
    'Conto corrente',
    '31/12/2025',
    'Starting Balance',
    categoria: _entrata,
    entrata: '€1000,00',
  ),
  riga(
    'Contanti',
    '31/12/2025',
    'Starting Balance',
    categoria: _entrata,
    entrata: '€50,00',
  ),
  riga('Risparmio', '31/12/2025', 'Starting Balance', entrata: '€500,00'),
  riga('Vecchio conto', '09/01/2026', 'Starting Balance', categoria: _entrata),
  riga(
    'Conto corrente',
    '05/01/2026',
    'Supermercato',
    categoria: 'Spese:Spesa',
    nota: '(Split 1/2) frutta',
    uscita: '€120,00',
  ),
  riga(
    'Conto corrente',
    '05/01/2026',
    'Supermercato',
    categoria: 'Spese:Casa',
    nota: '(Split 2/2) detersivi',
    uscita: '€30,00',
    stato: 'U',
  ),
  // Due prelievi uguali nello stesso giorno.
  for (var i = 0; i < 2; i++) ...[
    riga(
      'Conto corrente',
      '10/01/2026',
      'Transfer : Contanti',
      uscita: '€40,00',
    ),
    riga(
      'Contanti',
      '10/01/2026',
      'Transfer : Conto corrente',
      entrata: '€40,00',
    ),
  ],
  // Dal budget a un conto fuori budget: è una spesa della categoria.
  riga(
    'Conto corrente',
    '15/01/2026',
    'Transfer : Risparmio',
    categoria: 'Risparmi:Fondo',
    uscita: '€100,00',
  ),
  riga(
    'Risparmio',
    '15/01/2026',
    'Transfer : Conto corrente',
    entrata: '€100,00',
  ),
  riga('Risparmio', '31/01/2026', 'Interessi', entrata: '€1,50'),
  riga('Conto corrente', '20/01/2026', 'Transfer : Contanti'),
  riga('Contanti', '20/01/2026', 'Transfer : Conto corrente'),
  riga(
    'Conto corrente',
    '27/01/2026',
    'Stipendio',
    categoria: _entrata,
    entrata: '€1500,00',
  ),
  riga(
    'Contanti',
    '03/02/2026',
    'Bar',
    categoria: 'Spese:Spesa',
    uscita: '€200,00',
  ),
  riga(
    'Conto corrente',
    '05/02/2026',
    'Ferramenta',
    categoria: 'Vecchie:Hobby',
    uscita: '€10,00',
  ),
]);

const _intestazioneBudget = [
  'Month', 'Category', 'Master Category', 'Sub Category', 'Budgeted', //
  'Outflows', 'Category Balance',
];

/// Budget finto: la categoria Spesa sfora a febbraio e porta lo sforamento
/// a marzo (freccia di YNAB); Hobby, nascosta, sfora e riparte da zero.
final budgetFinto = csvYnab(_intestazioneBudget, [
  for (final (mese, voci) in [
    (
      'gennaio 2026',
      [
        ('Spese:Spesa', '€150,00', '€120,00', '€30,00'),
        ('Spese:Casa', '€30,00', '€30,00', '€0,00'),
        ('Risparmi:Fondo', '€100,00', '€100,00', '€0,00'),
        ('Vecchie:Hobby', '€0,00', '€0,00', '€0,00'),
      ],
    ),
    (
      'febbraio 2026',
      [
        ('Spese:Spesa', '€50,00', '€200,00', '-€120,00'),
        ('Spese:Casa', '€0,00', '€0,00', '€0,00'),
        ('Risparmi:Fondo', '€0,00', '€0,00', '€0,00'),
        ('Vecchie:Hobby', '€0,00', '€10,00', '-€10,00'),
      ],
    ),
    (
      'marzo 2026',
      [
        ('Spese:Spesa', '€100,00', '€0,00', '-€20,00'),
        ('Spese:Casa', '€0,00', '€0,00', '€0,00'),
        ('Risparmi:Fondo', '€0,00', '€0,00', '€0,00'),
        ('Vecchie:Hobby', '€0,00', '€0,00', '€0,00'),
      ],
    ),
  ]) ...[
    [mese, '', 'Uncategorized Transactions', '', '€0,00', '€0,00', '€0,00'],
    for (final (categoria, assegnato, uscite, saldo) in voci)
      [
        mese,
        categoria,
        categoria.startsWith('Vecchie')
            ? 'Hidden Categories'
            : categoria.split(':').first,
        categoria.startsWith('Vecchie')
            ? 'Vecchie ` Hobby ` A3'
            : categoria.split(':').last,
        assegnato,
        uscite,
        saldo,
      ],
  ],
]);

/// `Budget.yfull` inventato, con gli stessi conti e categorie dei CSV
/// finti. Gli importi sono numeri decimali, come nel file vero.
const budgetCompletoFinto = '''
{
  "accounts": [
    {"entityId": "A1", "accountName": "Conto corrente"},
    {"entityId": "A2", "accountName": "Contanti"},
    {"entityId": "A3", "accountName": "Risparmio"},
    {"entityId": "A9", "accountName": "Cancellato", "isTombstone": true}
  ],
  "payees": [
    {"entityId": "P1", "name": "Supermercato"},
    {"entityId": "P2", "name": "Stipendio"},
    {"entityId": "P3", "name": "Transfer : Risparmio"},
    {"entityId": "P4", "name": "Ferramenta"}
  ],
  "masterCategories": [
    {"entityId": "M1", "name": "Spese", "subCategories": [
      {"entityId": "C1", "name": "Spesa"},
      {"entityId": "C2", "name": "Casa"}
    ]},
    {"entityId": "M2", "name": "Risparmi", "subCategories": [
      {"entityId": "C3", "name": "Fondo"}
    ]},
    {"entityId": "MasterCategory/__Hidden__", "name": "Hidden Categories",
      "subCategories": [
        {"entityId": "C4", "name": "Vecchie ` Hobby ` A3"}
    ]}
  ],
  "scheduledTransactions": [
    {"accountId": "A1", "payeeId": "P1", "categoryId": "C1",
      "amount": -12.5, "date": "2027-01-05", "frequency": "Monthly",
      "memo": "Spesa grande"},
    {"accountId": "A1", "payeeId": "P3", "targetAccountId": "A3",
      "categoryId": "C3", "amount": -100, "date": "2027-01-15",
      "frequency": "Monthly", "memo": "Risparmio automatico"},
    {"accountId": "A2", "targetAccountId": "A1", "amount": 40.1,
      "date": "2027-01-10", "frequency": "EveryOtherWeek"},
    {"accountId": "A1", "payeeId": "P2",
      "categoryId": "Category/__ImmediateIncome__", "amount": 0,
      "date": "2027-01-27", "frequency": "Monthly", "memo": "Stipendio"},
    {"accountId": "A1", "payeeId": "P4", "categoryId": "C4",
      "amount": -9.995, "date": "2027-03-01", "frequency": "Once"},
    {"accountId": "A1", "payeeId": "P1", "categoryId": "C2",
      "amount": -1, "date": "2027-01-01", "frequency": "Daily",
      "memo": "Pane"},
    {"accountId": "A9", "amount": -5, "date": "2027-01-01",
      "frequency": "Monthly", "memo": "Conto sparito"},
    {"accountId": "A1", "amount": -5, "date": "2027-01-01",
      "frequency": "Monthly", "isTombstone": true}
  ]
}
''';

void main() {
  group('lettura dei file', () {
    test('CSV con tabulazioni, virgolette, BOM e righe di Windows', () {
      final righe = leggiCsv(
        '﻿"A"\t"B"\t"C"\r\n"uno"\t"con ""virgolette"""\t€1,00\r\n',
      );
      expect(righe, [
        {'A': 'uno', 'B': 'con "virgolette"', 'C': '€1,00'},
      ]);
    });

    test('CSV con le virgole', () {
      final righe = leggiCsv('A,B\n"x, y",2\n');
      expect(righe, [
        {'A': 'x, y', 'B': '2'},
      ]);
    });

    test('CSV con punto e virgola, righe vuote e a capo tra virgolette', () {
      final righe = leggiCsv('﻿A;B\n\n"x\ny";2\r\n\r\n;\n3\n\n');
      expect(righe, [
        {'A': 'x\ny', 'B': '2'},
        {'A': '', 'B': ''},
        {'A': '3', 'B': ''},
      ]);
      expect(leggiCsv(''), isEmpty);
    });

    test('importi', () {
      expect(importoYnab('€2150,00'), 215000);
      expect(importoYnab('-€10,47'), -1047);
      expect(importoYnab('€1.234,56'), 123456);
      expect(importoYnab(r'$1,234.56'), 123456);
      expect(importoYnab('€0,00'), 0);
      expect(importoYnab(''), 0);
      expect(importoYnab('(€12,00)'), -1200);
      expect(importoYnab('CHF 12.50'), 1250);
      expect(() => importoYnab('€'), throwsA(isA<FileYnabNonValido>()));
    });

    test('mesi', () {
      expect(meseYnab('dicembre 2025'), const Mese(2025, 12));
      expect(meseYnab('December 2025'), const Mese(2025, 12));
      expect(meseYnab('dic 2025'), const Mese(2025, 12));
      expect(meseYnab('03/2026'), const Mese(2026, 3));
      expect(() => meseYnab('boh'), throwsA(isA<FileYnabNonValido>()));
    });

    test('riconosce i due file e rifiuta gli altri', () {
      expect(sembraRegistroYnab(registroFinto), isTrue);
      expect(sembraBudgetYnab(registroFinto), isFalse);
      expect(sembraBudgetYnab(budgetFinto), isTrue);
      expect(
        () => analizzaYnab4(registro: 'a,b\n1,2\n'),
        throwsA(isA<FileYnabNonValido>()),
      );
    });

    test('date nel formato americano', () {
      final piano = analizzaYnab4(
        registro: csvYnab(_intestazioneRegistro, [
          riga(
            'Conto',
            '12/31/2025',
            'Starting Balance',
            categoria: _entrata,
            entrata: r'$10.00',
          ),
        ]),
      );
      expect(piano.movimenti.single.data, DateTime(2025, 12, 31));
      expect(piano.movimenti.single.importo, 1000);
    });
  });

  group('analisi', () {
    late PianoYnab4 piano;
    setUp(
      () => piano = analizzaYnab4(registro: registroFinto, budget: budgetFinto),
    );

    test('conti nel budget, fuori budget e vuoti', () {
      expect(
        {for (final c in piano.conti) c.nome: (c.fuoriBudget, c.vuoto)},
        {
          'Conto corrente': (false, false),
          'Contanti': (false, false),
          'Risparmio': (true, false),
          'Vecchio conto': (false, true),
        },
      );
    });

    test('gruppi e categorie nell\'ordine del budget', () {
      expect(
        {
          for (final g in piano.gruppi)
            g.nome: [for (final c in g.categorie) c.nome],
        },
        {
          'Spese': ['Spesa', 'Casa'],
          'Risparmi': ['Fondo'],
          gruppoCategorieNascoste: ['Hobby'],
        },
      );
      expect(piano.categorie.last.nascosta, isTrue);
    });

    test('sforamento ricavato dai saldi del budget', () {
      final regole = {for (final c in piano.categorie) c.nome: c.sforamento};
      expect(regole['Spesa'], GestioneSforamento.categoria);
      expect(regole['Hobby'], GestioneSforamento.daAssegnare);
      expect(regole['Casa'], GestioneSforamento.daAssegnare);
    });

    test('trasferimenti accoppiati, anche uguali nello stesso giorno', () {
      expect(piano.trasferimenti, hasLength(3));
      expect(piano.trasferimentiSpaiati, 0);
      expect(piano.trasferimentiAZero, 2);
      final versoRisparmio = piano.trasferimenti.singleWhere(
        (t) => t.a == 'Risparmio',
      );
      expect(versoRisparmio.importo, 10000);
      expect(versoRisparmio.categoriaDa, 'Risparmi:Fondo');
      expect(versoRisparmio.categoriaA, isNull);
    });

    test('movimenti: transazioni divise, entrate e saldi iniziali', () {
      // Il saldo iniziale a zero non si importa.
      expect(piano.movimenti, hasLength(9));
      final frutta = piano.movimenti.firstWhere((m) => m.nota == 'frutta');
      expect(frutta.categoria, 'Spese:Spesa');
      expect(frutta.importo, -12000);
      final stipendio = piano.movimenti.firstWhere(
        (m) => m.beneficiario == 'Stipendio',
      );
      expect(stipendio.categoria, isNull);
      expect(stipendio.riconciliato, isTrue);
      expect(
        piano.movimenti.where((m) => m.saldoIniziale).map((m) => m.importo),
        [100000, 5000, 50000],
      );
      expect(
        piano.movimenti.firstWhere((m) => m.nota == 'detersivi').riconciliato,
        isFalse,
      );
    });

    test('assegnazioni diverse da zero', () {
      expect(piano.assegnazioni, hasLength(5));
      expect(piano.primoMese, const Mese(2025, 12));
      expect(piano.ultimoMese, const Mese(2026, 3));
    });
  });

  group('importazione nel database', () {
    test('sostituisce anche banche collegate e regole', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      final id = await caricaDatiEsempio(db);
      final conto = id.conti.values.first;
      await db.salvaRegolaBeneficiario('abc', id.categorie.values.first);
      await db.salvaCollegamentoBanca(
        uid: 'u',
        contoId: conto,
        banca: 'ING',
        descrizione: 'conto',
        scadenzaConsenso: DateTime(2027),
      );
      for (final giorno in [8, 9]) {
        await db.aggiungiTransazione(
          contoId: conto,
          data: DateTime(2026, 12, giorno),
          importo: -1234,
        );
      }
      await db.importaMovimentiBanca(conto, [
        MovimentoBanca(
          idEsterno: 'REF1',
          data: DateTime(2026, 12, 10),
          importo: -1234,
          beneficiario: 'Banca',
          causale: null,
          contabilizzato: true,
        ),
      ]);
      expect(await db.select(db.movimentiDaAbbinare).get(), isNotEmpty);

      await importaYnab4(
        db,
        analizzaYnab4(
          registro: csvYnab(_intestazioneRegistro, [
            riga('Conto', '01/12/2026', 'Prova', uscita: '€1,00'),
          ]),
        ),
      );

      expect(await db.select(db.collegamentiBanca).get(), isEmpty);
      expect(await db.select(db.regoleBeneficiario).get(), isEmpty);
      expect(await db.select(db.movimentiDaAbbinare).get(), isEmpty);
      expect(await db.select(db.storicoBanca).get(), isEmpty);
    });

    late DatabaseDuckySaving db;
    setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<EsitoImportazione> importa() => importaYnab4(
      db,
      analizzaYnab4(registro: registroFinto, budget: budgetFinto),
    );

    test('saldi dei conti', () async {
      final esito = await importa();
      expect(esito.conti, 4);
      expect(esito.contiChiusi, 1);
      expect(esito.trasferimenti, 3);
      final saldi = {
        for (final s in await db.saldiConti())
          s.conto.nome: (s.saldo, s.conto.fuoriBudget),
      };
      // Il conto vuoto è chiuso e non compare.
      expect(saldi, {
        'Conto corrente': (216000, false),
        'Contanti': (-7000, false),
        'Risparmio': (60150, true),
      });
    });

    test('il budget dà gli stessi saldi di YNAB', () async {
      await importa();
      final nomi = {
        for (final c in await db.select(db.categorie).get()) c.id: c.nome,
      };
      Future<Map<String, int>> disponibili(Mese m) async => {
        for (final v in (await db.budgetDelMese(m)).voci)
          nomi[v.categoriaId]!: v.disponibile,
      };
      expect(await disponibili(const Mese(2026, 1)), {
        'Spesa': 3000,
        'Casa': 0,
        'Fondo': 0,
      });
      expect(await disponibili(const Mese(2026, 2)), {
        'Spesa': -12000,
        'Casa': 0,
        'Fondo': 0,
      });
      expect(await disponibili(const Mese(2026, 3)), {
        'Spesa': -2000,
        'Casa': 0,
        'Fondo': 0,
      });
      // Entrate 2.550 (saldi iniziali nel budget e stipendio), assegnati 430,
      // sforamento di Hobby tolto a marzo; gli interessi del conto fuori
      // budget non contano.
      expect((await db.budgetDelMese(const Mese(2026, 1))).daAssegnare, 227000);
      expect((await db.budgetDelMese(const Mese(2026, 2))).daAssegnare, 222000);
      final marzo = await db.budgetDelMese(const Mese(2026, 3));
      expect(marzo.daAssegnare, 211000);
      // Regola di controllo: conti nel budget = disponibili + Da assegnare.
      expect(marzo.totaleDisponibile + marzo.daAssegnare, 216000 - 7000);
    });

    test('il Report esclude i conti fuori budget', () async {
      await importa();
      final gennaio = (await db.reportPeriodo(
        const Mese(2026, 1),
        const Mese(2026, 1),
      )).report;
      expect(gennaio.entrate, 150000);
      // Spesa, Casa e il trasferimento verso Risparmio con la categoria Fondo.
      expect(gennaio.uscite, 25000);
    });

    test('sostituisce i dati che c\'erano', () async {
      await caricaDatiEsempio(db);
      await importa();
      expect(
        [for (final c in await db.select(db.conti).get()) c.nome],
        unorderedEquals([
          'Conto corrente',
          'Contanti',
          'Risparmio',
          'Vecchio conto',
        ]),
      );
      expect(await db.elencoRicorrenze(), isEmpty);
    });
  });

  group('transazioni programmate da Budget.yfull', () {
    late PianoYnab4 piano;
    setUp(
      () => piano = analizzaYnab4(
        registro: registroFinto,
        budget: budgetFinto,
        budgetCompleto: '﻿$budgetCompletoFinto',
      ),
    );

    RicorrenzaYnab conNota(String nota) =>
        piano.ricorrenze.singleWhere((r) => r.nota == nota);

    test('importi decimali in centesimi', () {
      expect(centesimiDaNumero('-12.5'), -1250);
      expect(centesimiDaNumero('40.1'), 4010);
      expect(centesimiDaNumero('-9.995'), -1000);
      expect(centesimiDaNumero('0'), 0);
      expect(centesimiDaNumero('1e3'), 100000);
      expect(centesimiDaNumero('abc'), isNull);
    });

    test('riconosce il file', () {
      expect(sembraBudgetCompletoYnab(budgetCompletoFinto), isTrue);
      expect(sembraBudgetCompletoYnab(registroFinto), isFalse);
    });

    test('uscite, entrate e frequenze', () {
      expect(piano.ricorrenze, hasLength(6));
      final pane = conNota('Pane');
      expect(pane.frequenza, Frequenza.giornaliera);
      final spesa = conNota('Spesa grande');
      expect(spesa.tipo, TipoMovimento.uscita);
      expect(spesa.importo, 1250);
      expect(spesa.conto, 'Conto corrente');
      expect(spesa.beneficiario, 'Supermercato');
      expect(spesa.categoria, 'Spese:Spesa');
      expect(spesa.frequenza, Frequenza.mensile);
      expect(spesa.prossima, DateTime(2027, 1, 5));
      expect(spesa.automatica, isTrue);
    });

    test('trasferimenti: verso fuori budget con categoria, e al contrario', () {
      final risparmio = conNota('Risparmio automatico');
      expect(risparmio.tipo, TipoMovimento.trasferimento);
      expect(risparmio.conto, 'Conto corrente');
      expect(risparmio.versoConto, 'Risparmio');
      expect(risparmio.categoria, 'Risparmi:Fondo');
      expect(risparmio.beneficiario, isNull);
      // Importo positivo: il denaro arriva sul conto della programmata.
      final prelievo = piano.ricorrenze.singleWhere(
        (r) => r.frequenza == Frequenza.ogniDueSettimane,
      );
      expect(prelievo.conto, 'Conto corrente');
      expect(prelievo.versoConto, 'Contanti');
      expect(prelievo.importo, 4010);
    });

    test('senza importo: importo variabile, da confermare', () {
      final stipendio = conNota('Stipendio');
      expect(stipendio.tipo, TipoMovimento.entrata);
      expect(stipendio.importo, 0);
      expect(stipendio.categoria, isNull);
      expect(stipendio.automatica, isFalse);
    });

    test('una volta sola e categoria nascosta', () {
      final hobby = piano.ricorrenze.singleWhere(
        (r) => r.beneficiario == 'Ferramenta',
      );
      expect(hobby.categoria, 'Vecchie:Hobby');
      expect(hobby.importo, 1000);
      expect(hobby.frequenza, Frequenza.unaVolta);
    });

    test('quelle che non si possono importare dicono perché', () {
      expect(piano.ricorrenzeScartate.map((m) => m(lProvvisoria)), [
        'Conto sparito: il conto non è tra quelli importati',
      ]);
    });

    test('nel database diventano ricorrenti che funzionano', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      final esito = await importaYnab4(db, piano);
      expect(esito.ricorrenti, 6);
      expect(await db.elencoRicorrenze(), hasLength(6));

      // A fine gennaio 2027: spesa, risparmio (due metà), due prelievi (due
      // metà ciascuno) e il pane di ogni giorno; lo stipendio, con importo
      // variabile, resta da confermare.
      await db.generaRicorrenti(oggi: DateTime(2027, 1, 31));
      expect(await db.quanteDaConfermare(), 1);
      final gennaio = [
        for (final r in await db.registroConto(null))
          if (r.transazione.ricorrenzaId != null) r,
      ];
      expect(gennaio, hasLength(7 + 31));
      // Il trasferimento verso il conto fuori budget ha la categoria sulla
      // metà nel budget, e il Budget lo conta come spesa del Fondo.
      final versoRisparmio = gennaio.where(
        (r) =>
            r.trasferimento &&
            (r.conto == 'Risparmio' || r.contoCollegato == 'Risparmio'),
      );
      expect(
        {for (final r in versoRisparmio) r.conto: r.categoria},
        {'Conto corrente': 'Fondo', 'Risparmio': null},
      );
      final budget = await db.budgetDelMese(const Mese(2027, 1));
      final nomi = {
        for (final c in await db.select(db.categorie).get()) c.id: c.nome,
      };
      expect(
        budget.voci.singleWhere((v) => nomi[v.categoriaId] == 'Fondo').speso,
        10000,
      );
    });
  });

  group('conti fuori budget creati dall\'app', () {
    late DatabaseDuckySaving db;
    setUp(() => db = DatabaseDuckySaving(NativeDatabase.memory()));
    tearDown(() => db.close());

    test(
      'un trasferimento verso un conto fuori budget riduce "Da assegnare"',
      () async {
        final corrente = await db.creaConto('Corrente', TipoConto.corrente);
        final prestito = await db.creaConto(
          'Prestito a Luca',
          TipoConto.corrente,
          fuoriBudget: true,
        );
        final novembre = DateTime(2026, 11, 2);
        await db.impostaSaldoIniziale(corrente, 100000, novembre);
        await db.impostaSaldoIniziale(prestito, 30000, novembre);
        await db.aggiungiTrasferimento(
          daContoId: corrente,
          aContoId: prestito,
          data: novembre,
          importo: 20000,
        );
        final budget = await db.budgetDelMese(const Mese(2026, 11));
        expect(budget.daAssegnare, 80000);

        await db.aggiornaConto(
          prestito,
          'Prestito a Luca',
          TipoConto.corrente,
          fuoriBudget: false,
        );
        // Tornato nel budget, il trasferimento non conta più e il saldo
        // iniziale del conto va in "Da assegnare".
        expect(
          (await db.budgetDelMese(const Mese(2026, 11))).daAssegnare,
          130000,
        );
      },
    );
  });

  group('entrate per il mese successivo', () {
    const prossimo = 'Income:Available next month';
    final registro = csvYnab(_intestazioneRegistro, [
      riga(
        'Conto corrente',
        '31/10/2026',
        'Starting Balance',
        categoria: _entrata,
        entrata: '€100,00',
      ),
      riga(
        'Conto corrente',
        '27/10/2026',
        'Datore di lavoro',
        categoria: prossimo,
        entrata: '€2000,00',
      ),
      riga(
        'Conto corrente',
        '05/11/2026',
        'Rimborso',
        categoria: _entrata,
        entrata: '€30,00',
      ),
    ]);

    test('"Available next month" diventa "Da assegnare: mese prossimo"', () {
      final piano = analizzaYnab4(registro: registro);
      final stipendio = piano.movimenti.singleWhere(
        (m) => m.beneficiario == 'Datore di lavoro',
      );
      expect(stipendio.categoria, isNull);
      expect(stipendio.meseSuccessivo, isTrue);
      expect(
        piano.movimenti
            .where((m) => m.beneficiario != 'Datore di lavoro')
            .every((m) => !m.meseSuccessivo),
        isTrue,
      );
    });

    test('nel Budget lo stipendio di ottobre conta a novembre', () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      await importaYnab4(db, analizzaYnab4(registro: registro));
      expect((await db.budgetDelMese(const Mese(2026, 10))).daAssegnare, 10000);
      expect(
        (await db.budgetDelMese(const Mese(2026, 11))).daAssegnare,
        213000,
      );
      final report = await db.reportPeriodo(
        const Mese(2026, 11),
        const Mese(2026, 11),
      );
      expect(report.report.entrate, 203000);
    });

    test('le programmate con "Available next month" la mantengono', () {
      final piano = analizzaYnab4(
        registro: registroFinto,
        budget: budgetFinto,
        budgetCompleto: budgetCompletoFinto.replaceFirst(
          'Category/__ImmediateIncome__',
          'Category/__DeferredIncome__',
        ),
      );
      final stipendio = piano.ricorrenze.singleWhere(
        (r) => r.nota == 'Stipendio',
      );
      expect(stipendio.meseSuccessivo, isTrue);
      expect(piano.ricorrenze.where((r) => r.meseSuccessivo), hasLength(1));
    });
  });
}
