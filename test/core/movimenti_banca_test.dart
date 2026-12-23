// SPDX-License-Identifier: GPL-3.0-or-later
// Movimenti della banca: centesimi, id, doppioni e regole di categoria.
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/importa/foglio.dart' show Corrispondenza;
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> riga({
  String? ref,
  String importo = '12.34',
  String ind = 'DBIT',
  String data = '2026-11-03',
  String status = 'BOOK',
  String? creditore,
  String? debitore,
  List<String>? causale,
}) => {
  'entry_reference': ?ref,
  'transaction_amount': {'currency': 'EUR', 'amount': importo},
  'credit_debit_indicator': ind,
  'status': status,
  'booking_date': data,
  if (creditore != null) 'creditor': {'name': creditore},
  if (debitore != null) 'debtor': {'name': debitore},
  'remittance_information': ?causale,
};

MovimentoBanca mov(
  String id,
  DateTime data,
  int importo, {
  String? beneficiario,
  String? causale,
  bool contabilizzato = true,
}) => MovimentoBanca(
  idEsterno: id,
  data: data,
  importo: importo,
  beneficiario: beneficiario,
  causale: causale,
  contabilizzato: contabilizzato,
);

void main() {
  group('centesimi', () {
    test('segno dall\'indicatore, mai virgola mobile', () {
      expect(centesimiBanca('12.34', 'DBIT'), -1234);
      expect(centesimiBanca('12.34', 'CRDT'), 1234);
      expect(centesimiBanca('-12.34', 'CRDT'), 1234);
      expect(centesimiBanca('0.1', 'DBIT'), -10);
      expect(centesimiBanca('1234567.89', 'CRDT'), 123456789);
      expect(centesimiBanca('0.29', null), 29);
      expect(centesimiBanca('-5', null), -500);
      expect(centesimiBanca('12,34', 'DBIT'), isNull);
      expect(centesimiBanca('', 'DBIT'), isNull);
    });
  });

  group('lettura', () {
    test('campi, beneficiario e causale', () {
      final m = movimentiDaJson([
        riga(
          ref: 'r1',
          creditore: 'Esselunga',
          causale: ['Pagamento POS', 'Milano'],
        ),
        riga(ref: 'r2', ind: 'CRDT', importo: '1500.00', debitore: 'Ditta Srl'),
        riga(ref: 'r3', causale: ['Canone mensile']),
        riga(ref: 'r4', status: 'PDNG'),
      ]);
      expect(m, hasLength(4));
      expect(m[0].importo, -1234);
      expect(m[0].beneficiario, 'Esselunga');
      expect(m[0].causale, 'Pagamento POS · Milano');
      expect(m[0].data, DateTime(2026, 11, 3));
      expect(m[1].importo, 150000);
      expect(m[1].beneficiario, 'Ditta Srl');
      expect(m[2].beneficiario, 'Canone mensile');
      expect(m[3].contabilizzato, isFalse);
    });

    test('righe senza data o importo restano fuori', () {
      expect(
        movimentiDaJson([
          riga(importo: 'x'),
          {'status': 'BOOK'},
          'boh',
        ]),
        isEmpty,
      );
    });

    test('id: entry_reference, altrimenti hash stabile con contatore', () {
      final a = movimentiDaJson([
        {...riga(ref: 'r1'), 'transaction_id': 't9'},
        riga(causale: ['caffè']),
        riga(causale: ['caffè']),
      ]);
      expect((a[0].idEsterno, a[0].idTransazione), ('r1', 't9'));
      expect(a[1].idEsterno, startsWith('h:'));
      expect(a[1].idEsterno, isNot(a[2].idEsterno));
      final b = movimentiDaJson([
        riga(causale: ['caffè']),
        riga(causale: ['caffè']),
      ]);
      expect(
        [b[0].idEsterno, b[1].idEsterno],
        [a[1].idEsterno, a[2].idEsterno],
      );
    });

    test('un transaction_id che cambia non cambia l\'id', () {
      final a = movimentiDaJson([
        {...riga(), 'transaction_id': 't1'},
      ]).single;
      final b = movimentiDaJson([
        {...riga(), 'transaction_id': 't2'},
      ]).single;
      expect(a.idEsterno, startsWith('h:'));
      expect(b.idEsterno, a.idEsterno);
    });
  });

  test('un movimento in sospeso non sposta l\'id di quello contabilizzato', () {
    // Primo scarico: la riga è ancora in sospeso e poi contabilizzata.
    // Secondo scarico: solo quella contabilizzata. Stesso id.
    final primo = movimentiDaJson([
      riga(causale: ['caffè'], status: 'PDNG'),
      riga(causale: ['caffè']),
    ]);
    final secondo = movimentiDaJson([
      riga(causale: ['caffè']),
    ]);
    expect(primo[1].idEsterno, secondo[0].idEsterno);
  });

  group('doppioni', () {
    final g3 = DateTime(2026, 11, 3);
    test(
      'già scaricato, abbinato, nuovo; i non contabilizzati restano fuori',
      () {
        final esiti = confrontaMovimenti(
          movimenti: [
            mov('a', g3, -1000),
            mov('b', g3, -2000),
            mov('c', DateTime(2026, 11, 5), -3000),
            mov('d', g3, -4000),
            mov('e', g3, -5000, contabilizzato: false),
            mov('a', g3, -1000),
          ],
          presenti: [
            (id: 't1', data: g3, importo: -1000, idEsterno: 'a'),
            (id: 't2', data: g3, importo: -2000, idEsterno: null),
            (
              id: 't3',
              data: DateTime(2026, 11, 3),
              importo: -3000,
              idEsterno: null,
            ),
            (id: 't4', data: g3, importo: -4000, idEsterno: 'altro'),
          ],
        );
        expect(esiti, hasLength(5));
        expect(
          esiti.whereType<GiaScaricato>().map((e) => e.movimento.idEsterno),
          ['a', 'a'],
        );
        final abbinati = esiti.whereType<Abbinato>().toList();
        expect(
          abbinati.map((e) => (e.movimento.idEsterno, e.transazioneId, e.tipo)),
          [
            ('b', 't2', Corrispondenza.uguale),
            ('c', 't3', Corrispondenza.simile),
          ],
        );
        // t4 è già legata a un altro movimento della banca: d è nuovo.
        expect(esiti.whereType<Nuovo>().single.movimento.idEsterno, 'd');
      },
    );

    test('due spese uguali nello stesso giorno: una sola abbinata', () {
      final esiti = confrontaMovimenti(
        movimenti: [mov('x', g3, -150), mov('y', g3, -150)],
        presenti: [(id: 't', data: g3, importo: -150, idEsterno: null)],
      );
      expect(esiti.whereType<Abbinato>(), hasLength(1));
      expect(esiti.whereType<Nuovo>(), hasLength(1));
    });

    test('entro 5 giorni è abbinato, oltre è nuovo', () {
      final vicino = confrontaMovimenti(
        movimenti: [mov('x', DateTime(2026, 11, 8), -150)],
        presenti: [(id: 't', data: g3, importo: -150, idEsterno: null)],
      );
      expect((vicino.single as Abbinato).transazioneId, 't');
      final lontano = confrontaMovimenti(
        movimenti: [mov('x', DateTime(2026, 11, 9), -150)],
        presenti: [(id: 't', data: g3, importo: -150, idEsterno: null)],
      );
      expect(lontano.single, isA<Nuovo>());
    });

    test('più candidate a date vicine: dubbio, dalla più vicina', () {
      final esiti = confrontaMovimenti(
        movimenti: [mov('x', DateTime(2026, 11, 5), -900)],
        presenti: [
          (id: 'lontana', data: g3, importo: -900, idEsterno: null),
          (
            id: 'vicina',
            data: DateTime(2026, 11, 6),
            importo: -900,
            idEsterno: null,
          ),
          (id: 'altro importo', data: g3, importo: -901, idEsterno: null),
          (id: 'già banca', data: g3, importo: -900, idEsterno: 'z'),
        ],
      );
      final d = esiti.single as Dubbio;
      expect(d.candidati, ['vicina', 'lontana']);
    });

    test('una candidata contesa da due movimenti: dubbio per entrambi', () {
      final esiti = confrontaMovimenti(
        movimenti: [
          mov('x', DateTime(2026, 11, 4), -500),
          mov('y', DateTime(2026, 11, 6), -500),
        ],
        presenti: [(id: 't', data: g3, importo: -500, idEsterno: null)],
      );
      expect(esiti.whereType<Dubbio>(), hasLength(2));
      expect(esiti.whereType<Abbinato>(), isEmpty);
    });

    test('stessa data prima delle vicine; id già in attesa si salta', () {
      final esiti = confrontaMovimenti(
        movimenti: [
          mov('x', g3, -500),
          mov('y', DateTime(2026, 11, 5), -500),
          mov('attesa', g3, -700),
        ],
        presenti: [
          (id: 't1', data: g3, importo: -500, idEsterno: null),
          (
            id: 't2',
            data: DateTime(2026, 11, 4),
            importo: -500,
            idEsterno: null,
          ),
        ],
        noti: {'attesa'},
      );
      expect(
        esiti.whereType<Abbinato>().map(
          (e) => (e.movimento.idEsterno, e.transazioneId),
        ),
        [('x', 't1'), ('y', 't2')],
      );
      expect(
        esiti.whereType<GiaScaricato>().single.movimento.idEsterno,
        'attesa',
      );
    });
  });

  group('doppioni già importati', () {
    TransazioneRegistro t(
      String id,
      int giorno,
      int importo, {
      String conto = 'c',
      String? banca,
    }) => (
      id: id,
      contoId: conto,
      data: DateTime(2026, 11, giorno),
      importo: importo,
      idEsterno: banca,
    );

    test('coppie più vicine, una transazione per coppia', () {
      final coppie = trovaDoppioniImportati([
        t('b1', 10, -500, banca: 'e1'),
        t('b2', 12, -500, banca: 'e2'),
        t('m1', 11, -500),
        t('m2', 20, -500), // Troppo lontana.
        t('m3', 10, -500, conto: 'altro'), // Altro conto.
        t('b3', 5, -800, banca: 'e3'), // Nessuna manuale.
        t('m4', 5, -801),
      ]);
      expect(coppie, hasLength(1));
      expect((coppie.single.banca, coppie.single.manuale), ('b1', 'm1'));
    });

    test('due banche e due manuali: abbinate per vicinanza', () {
      final coppie = trovaDoppioniImportati([
        t('b1', 10, -500, banca: 'e1'),
        t('b2', 14, -500, banca: 'e2'),
        t('m1', 13, -500),
        t('m2', 9, -500),
      ]);
      expect(
        {for (final c in coppie) c.banca: c.manuale},
        {'b2': 'm1', 'b1': 'm2'},
      );
    });
  });

  group('categoria', () {
    final regole = [
      (testo: 'esselunga', categoriaId: 'spesa'),
      (testo: 'Esselunga  Benzina', categoriaId: 'auto'),
      (testo: 'NETFLIX', categoriaId: 'svago'),
    ];
    final ultime = {'bar sport': 'bar', 'esselunga': 'altro'};

    String? cat(String? b, [String? c]) => categoriaPer(
      mov('i', DateTime(2026), -1, beneficiario: b, causale: c),
      regole: regole,
      ultime: ultime,
    );

    test('regola, la più lunga vince, anche nella causale', () {
      expect(cat('ESSELUNGA SPA'), 'spesa');
      expect(cat('Esselunga benzina Lodi'), 'auto');
      expect(cat('Pagamento', 'abbonamento netflix.com'), 'svago');
    });

    test('poi ultima categoria del beneficiario, altrimenti nessuna', () {
      expect(cat('Bar  Sport'), 'bar');
      expect(cat('Sconosciuto'), isNull);
      expect(cat(null), isNull);
    });
  });

  group('beneficiario', () {
    test('descrizioni di Webank e simili', () {
      expect(
        pulisciBeneficiario(
          'PAGAMENTO POS 12,30 EUR DEL 02.11.2026 C/O ESSELUNGA SPA '
          'CARTA ***1234',
        ),
        'Esselunga Spa',
      );
      expect(
        pulisciBeneficiario('PAGAMENTO CARTA C/O BAR SPORT ore 08:15'),
        'Bar Sport',
      );
      expect(
        pulisciBeneficiario(
          'ADDEBITO DIRETTO SDD CREDITORE: ENEL ENERGIA SPA ID MANDATO 123',
        ),
        'Enel Energia Spa',
      );
      expect(
        pulisciBeneficiario('BONIFICO SEPA BENEF. MARIO ROSSI CAUS. AFFITTO'),
        'Mario Rossi',
      );
      expect(
        pulisciBeneficiario('BONIFICO A VOSTRO FAVORE ORD. ACME SRL RIF. 77'),
        'Acme Srl',
      );
      // Parole simili dentro un nome non si toccano.
      expect(pulisciBeneficiario('Ordine Amazon'), 'Ordine Amazon');
    });

    test('descrizioni di ING', () {
      expect(
        pulisciBeneficiario(
          'Operazione Mastercard del 25/11/2026 alle ore 12:34 con Carta '
          'xxxxxxxxxxxx0000 Div=EUR Importo in divisa=46 / Importo in '
          'Euro=46 presso CLINICA ESEMPIO - Transazione C-less',
        ),
        'Clinica Esempio',
      );
      expect(
        pulisciBeneficiario(
          'Operazione Mastercard del 24/11/2026 alle ore 20:28 con Carta '
          'xxxxxxxxxxxx0000 Div=EUR Importo in divisa=6.3 / Importo in '
          'Euro=6.3 presso WWW.AMAZON.* 690UO60P5',
        ),
        'Amazon',
      );
      expect(
        pulisciBeneficiario(
          'Addebito SDD CORE Scad. 30/11/2026 Imp. 72 Creditor id. '
          'IT00A0000000000000000000000 ASSICURAZIONI ESEMPIO S.P.A. Id Mandato '
          '0000000000 Debitore MARIO ROSSI Rif. PREMIO POLIZZE',
        ),
        'Assicurazioni Esempio S.p.a',
      );
      expect(
        pulisciBeneficiario(
          'Giroconto Automatico N. CPUBPYHR2VWKJDSMWZA7R8BR2QUM',
        ),
        'Giroconto automatico',
      );
      expect(
        pulisciBeneficiario('Bonifico a favore di Mario Rossi Causale affitto'),
        'Mario Rossi',
      );
      expect(pulisciBeneficiario('Bar Sport'), 'Bar Sport');
    });

    test('il testo intero resta nella causale', () {
      final m = movimentiDaJson([
        riga(ref: 'r1', causale: ['Giroconto Automatico N. CPU7XJVZ']),
      ]).single;
      expect(m.beneficiario, 'Giroconto automatico');
      expect(m.causale, 'Giroconto Automatico N. CPU7XJVZ');
    });
  });

  group('trasferimenti tra conti propri', () {
    TransazioneRegistro t(String id, String conto, int giorno, int importo) => (
      id: id,
      contoId: conto,
      data: DateTime(2026, 11, giorno),
      importo: importo,
      idEsterno: 'x$id',
    );

    test('uscita e entrata uguali su conti diversi, entro 3 giorni', () {
      final righe = [
        t('u', 'ing', 10, -50000),
        t('e', 'webank', 11, 50000),
        t('altra', 'ing', 11, 50000), // stesso conto: no
        t('lontana', 'webank', 20, 2000),
        t('u2', 'ing', 10, -2000),
      ];
      expect(trovaTrasferimentiPropri(righe, nuove: {'u', 'e', 'u2'}), [
        (uscita: 'u', entrata: 'e'),
      ]);
      // Nessuna delle due è nuova: restano come sono.
      expect(trovaTrasferimentiPropri(righe, nuove: {'u2'}), isEmpty);
    });

    test('con più possibilità non si unisce nulla', () {
      final righe = [
        t('u', 'ing', 10, -1000),
        t('e1', 'webank', 10, 1000),
        t('e2', 'n26', 11, 1000),
      ];
      expect(trovaTrasferimentiPropri(righe, nuove: {'u'}), isEmpty);
    });
  });

  test('giorni tra banca e spesa scritta a mano', () {
    final banca = DateTime(2026, 11, 4);
    expect(giorniTra(banca, DateTime(2026, 11, 2)), -2);
    expect(giorniTra(banca, DateTime(2026, 11, 4, 18)), 0);
    expect(giorniTra(banca, DateTime(2026, 11, 5)), 1);
    // Cambio dell'ora legale: sempre giorni interi.
    expect(giorniTra(DateTime(2026, 10, 24), DateTime(2026, 10, 26)), 2);
  });

  test('candidata più probabile: parola in comune, poi data', () {
    final data = DateTime(2026, 11, 4);
    // La più vicina vince se nessuna ha parole in comune.
    expect(
      candidataPiuProbabile(
        data: data,
        testo: 'POS 1234',
        candidate: [
          (data: DateTime(2026, 11, 7), testo: 'Cinema'),
          (data: DateTime(2026, 11, 3), testo: 'Bar'),
        ],
      ),
      1,
    );
    // Il beneficiario in comune vince sulla data.
    expect(
      candidataPiuProbabile(
        data: data,
        testo: 'Pizzeria da Mario PAGAMENTO POS PIZZERIA',
        candidate: [
          (data: DateTime(2026, 11, 4), testo: 'Cinema'),
          (data: DateTime(2026, 11, 1), testo: 'pizzeria cena'),
        ],
      ),
      1,
    );
    // A parità resta la prima; nessuna candidata: null.
    expect(
      candidataPiuProbabile(
        data: data,
        testo: '',
        candidate: [
          (data: DateTime(2026, 11, 5), testo: 'A'),
          (data: DateTime(2026, 11, 3), testo: 'B'),
        ],
      ),
      0,
    );
    expect(
      candidataPiuProbabile(data: data, testo: 'x', candidate: const []),
      isNull,
    );
  });

  test('notaConDicitura: in coda, senza doppioni', () {
    expect(notaConDicitura(null, 'POS BAR'), 'POS BAR');
    expect(notaConDicitura('caffè', 'POS BAR'), 'caffè · POS BAR');
    expect(notaConDicitura('caffè · POS BAR', 'pos bar'), 'caffè · POS BAR');
    expect(notaConDicitura('caffè', null), 'caffè');
    expect(notaConDicitura(null, 'Bar', beneficiario: 'bar'), isNull);
  });

  group('suggerimenti di trasferimento', () {
    TransazioneRegistro t(String id, String conto, int giorno, int importo) => (
      id: id,
      contoId: conto,
      data: DateTime(2026, 12, giorno),
      importo: importo,
      idEsterno: null,
    );

    test(
      'una sola altra metà uguale e opposta, conto diverso, entro 3 giorni',
      () {
        final n = t('e', 'hype', 15, 40000);
        expect(
          trovaSuggerimentiTrasferimento(
            nuove: [n],
            altre: [
              t('u', 'ing', 13, -40000),
              t('stesso', 'hype', 15, -40000), // stesso conto
              t('lontana', 'ing', 10, -40000), // 5 giorni
              t('altro', 'ing', 15, -999),
            ],
          ),
          {'e': 'u'},
        );
      },
    );

    test('a pari distanza o se l\'altra metà è contesa non suggerisce', () {
      expect(
        trovaSuggerimentiTrasferimento(
          nuove: [t('e', 'hype', 15, 100)],
          altre: [t('u1', 'ing', 14, -100), t('u2', 'n26', 16, -100)],
        ),
        isEmpty,
      );
      // Più vicina vince.
      expect(
        trovaSuggerimentiTrasferimento(
          nuove: [t('e', 'hype', 15, 100)],
          altre: [t('u1', 'ing', 15, -100), t('u2', 'n26', 16, -100)],
        ),
        {'e': 'u1'},
      );
      // Due entrate per la stessa uscita: ambiguo.
      expect(
        trovaSuggerimentiTrasferimento(
          nuove: [t('e1', 'hype', 15, 100), t('e2', 'n26', 15, 100)],
          altre: [t('u', 'ing', 15, -100)],
        ),
        isEmpty,
      );
    });
  });
}
