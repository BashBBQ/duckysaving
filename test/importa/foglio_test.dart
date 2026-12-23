// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:duckysaving/core/importo.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/importa/foglio.dart';
import 'package:duckysaving/importa/google.dart';
import 'package:duckysaving/importa/importa_foglio.dart';
import 'package:duckysaving/importa/tabella.dart';
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un `.xlsx` come lo salvano Excel e Google Fogli: testi nelle stringhe
/// condivise, numeri (anche le date) come valori numerici. Nelle righe, un
/// `num` o un testo che inizia con `=` diventa una cella numerica (senza
/// `=`), `null` una cella assente.
Uint8List xlsxFinto(Map<String, List<List<Object?>>> fogli) {
  final condivise = <String>[];
  String esc(String t) => const HtmlEscape().convert(t);
  final archivio = Archive();
  void file(String nome, String testo) =>
      archivio.addFile(ArchiveFile.string(nome, testo));
  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const nsR =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  final nomi = fogli.keys.toList();
  file(
    'xl/workbook.xml',
    '<workbook xmlns="$ns" xmlns:r="$nsR"><sheets>'
        '${[for (final (i, n) in nomi.indexed) '<sheet name="${esc(n)}" sheetId="${i + 1}" r:id="rId${i + 7}"/>'].join()}'
        '</sheets></workbook>',
  );
  file(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
        'relationships">'
        '${[for (var i = 0; i < nomi.length; i++) '<Relationship Id="rId${i + 7}" Target="worksheets/foglio${i + 1}.xml" Type="x"/>'].join()}'
        '</Relationships>',
  );
  for (final (i, n) in nomi.indexed) {
    final righe = StringBuffer();
    for (final (r, riga) in fogli[n]!.indexed) {
      if (riga.isEmpty) continue;
      righe.write('<x:row r="${r + 1}">');
      for (final (c, v) in riga.indexed) {
        if (v == null) continue;
        final rif = '${letteraColonna(c)}${r + 1}';
        if (v is num) {
          righe.write('<x:c r="$rif"><x:v>$v</x:v></x:c>');
        } else if (v is String && v.startsWith('=')) {
          righe.write('<x:c r="$rif" s="3"><x:v>${v.substring(1)}</x:v></x:c>');
        } else {
          condivise.add(v.toString());
          righe.write(
            '<x:c r="$rif" t="s"><x:v>${condivise.length - 1}</x:v></x:c>',
          );
        }
      }
      righe.write('</x:row>');
    }
    file(
      'xl/worksheets/foglio${i + 1}.xml',
      '<x:worksheet xmlns:x="$ns"><x:sheetData>$righe</x:sheetData>'
          '</x:worksheet>',
    );
  }
  file(
    'xl/sharedStrings.xml',
    '<sst xmlns="$ns">${[for (final s in condivise) '<si><r><t>${esc(s)}</t></r></si>'].join()}</sst>',
  );
  return ZipEncoder().encodeBytes(archivio);
}

/// Il foglio del piano del budget come quello del proprietario (dati
/// inventati): categoria, importo previsto, una colonna con subtotali e nomi
/// dei gruppi, colonne di calcolo, la riga del totale e note in fondo.
final pianoFinto = <List<Object?>>[
  ['Categoria', 'Budget previsto', 'Monthly', 'Totale annuale?'],
  ['Affitto', 450, 680.5, 5400],
  ['Palestra', 50, 'MONTHLY 60%', 600],
  ['Spotify', 20.99, null, 251.88],
  ['Cene fuori', 60, 166.67, 720],
  ['Svago', 106.67, 'FUN STUFF 20%', 1280.04],
  ['Regali', 30, 'SAVING GOAL 10%', 360],
  ['BUFFER', 0, null, 0],
  ['Totale', 717.66, 717.66, 8611.92],
  [],
  ['Strategia soldi extra'],
  ['1) Gli extra si assegnano solo quando arrivano'],
];

void main() {
  group('celle', () {
    test('importi scritti in tanti modi', () {
      expect(centesimiDaTesto('1.234,56'), 123456);
      expect(centesimiDaTesto('-1,234.56'), -123456);
      expect(centesimiDaTesto('€ 12,5'), 1250);
      expect(centesimiDaTesto('(12,00)'), -1200);
      expect(centesimiDaTesto('12,00-'), -1200);
      expect(centesimiDaTesto('12.345'), 1234500);
      expect(centesimiDaTesto('−3,10 EUR'), -310);
      expect(centesimiDaTesto('+85'), 8500);
      expect(
        () => centesimiDaTesto('MONTHLY 60%'),
        throwsA(isA<ImportoNonValido>()),
      );
    });

    test('numeri di Excel senza virgola mobile', () {
      expect(centesimiDaNumero('12.300000000000001'), 1230);
      expect(centesimiDaNumero('20.99'), 2099);
      expect(centesimiDaNumero('-0.005'), -1);
      expect(centesimiDaNumero('1.5E-2'), 2);
      expect(centesimiDaNumero('1.2345E3'), 123450);
      expect(centesimiDaNumero('abc'), isNull);
    });

    test('date: giorni di Excel, formati italiani e ISO', () {
      const it = OrdineData.giornoMese;
      expect(
        dataCella(const Cella('46329', numero: true), it),
        DateTime(2026, 11, 3),
      );
      expect(dataCella(const Cella('03/11/2026'), it), DateTime(2026, 11, 3));
      expect(dataCella(const Cella('3.11.26'), it), DateTime(2026, 11, 3));
      expect(
        dataCella(const Cella('2026-11-03T10:22:00'), it),
        DateTime(2026, 11, 3),
      );
      expect(
        dataCella(const Cella('03/11/2026 10:22'), it),
        DateTime(2026, 11, 3),
      );
      expect(dataCella(const Cella('3 nov 2026'), it), DateTime(2026, 11, 3));
      expect(
        dataCella(const Cella('11/03/2026'), OrdineData.meseGiorno),
        DateTime(2026, 11, 3),
      );
      expect(
        () => dataCella(const Cella('31/02/2026'), it),
        throwsA(isA<CellaNonValida>()),
      );
      expect(dataCella(Cella.vuota, it), isNull);
    });

    test('ordine di giorno e mese dalle date del foglio', () {
      expect(
        ordineDate(const [Cella('01/02/2026'), Cella('25/02/2026')]),
        OrdineData.giornoMese,
      );
      expect(
        ordineDate(const [Cella('02/01/2026'), Cella('02/25/2026')]),
        OrdineData.meseGiorno,
      );
    });
  });

  group('lettura dei file', () {
    test('con lo zero davanti non ci sono migliaia', () {
      expect(centesimiDaTesto('0,500'), 50);
      expect(centesimiDaTesto('-0.125'), -13);
      expect(centesimiDaTesto(',500'), 50);
      expect(centesimiDaTesto('1.234'), 123400);
      expect(centesimiDaTesto('10,500'), 1050000);
    });

    test('CSV con «;» e tante virgole nelle descrizioni', () {
      const csv =
          'Data;Descrizione;Importo\n'
          '01/12/2026;Bar, Roma, Italia, carta;-1,50\n'
          '02/12/2026;A, B, C, D;-2,00\n';
      expect(separatoreCsv(csv), ';');
      expect(righeCsv(csv)[1], [
        '01/12/2026',
        'Bar, Roma, Italia, carta',
        '-1,50',
      ]);
    });

    test('CSV con virgole: un «;» in una descrizione non cambia nulla', () {
      const csv =
          'Data,Descrizione,Importo\n'
          '01/12/2026,a;b;c;d;e,-1.50\n'
          '02/12/2026,x,-2.00\n';
      expect(separatoreCsv(csv), ',');
    });

    test('xlsx con stringhe condivise, numeri, celle mancanti e più fogli', () {
      final fogli = leggiXlsx(
        xlsxFinto({
          'Piano': pianoFinto,
          'Altro': [
            [null, 'B1'],
          ],
        }),
      );
      expect(fogli.map((f) => f.nome), ['Piano', 'Altro']);
      final piano = fogli.first;
      expect(piano.cella(0, 1).testo, 'Budget previsto');
      expect(piano.cella(3, 1).testo, '20.99');
      expect(piano.cella(3, 1).numero, isTrue);
      expect(piano.cella(3, 2).isEmpty, isTrue);
      expect(piano.righe[9], isEmpty);
      expect(piano.cella(11, 0).testo, startsWith('1) Gli extra'));
      expect(fogli[1].cella(0, 0).isEmpty, isTrue);
      expect(fogli[1].cella(0, 1).testo, 'B1');
    });

    test('un file che non è un foglio viene rifiutato', () {
      expect(
        () => leggiFoglioDiCalcolo(
          'x.xlsx',
          Uint8List.fromList([0x50, 0x4B, 3, 4, 0, 0]),
        ),
        throwsA(isA<FoglioNonValido>()),
      );
      expect(
        () => leggiFoglioDiCalcolo('pagina.csv', utf8.encode('<html></html>')),
        throwsA(isA<FoglioNonValido>()),
      );
    });

    test(
      'CSV di una banca: Latin-1, punto e virgola, righe prima delle colonne',
      () {
        final testo =
            'Elenco movimenti;;;\r\n'
            'Conto: 1234;;;\r\n'
            '\r\n'
            'Data contabile;Data valuta;Descrizione;Importo\r\n'
            '03/11/2026;04/11/2026;"Pagamento POS; caffè";-1,50\r\n'
            '05/11/2026;05/11/2026;Stipendio;2.255,00\r\n';
        final fogli = leggiFoglioDiCalcolo(
          'movimenti.csv',
          Uint8List.fromList(latin1.encode(testo)),
        );
        final f = fogli.single;
        expect(f.nome, 'movimenti');
        expect(f.cella(4, 2).testo, 'Pagamento POS; caffè');
        final m = proponiMappatura(f);
        expect(m.tipo, TipoFoglio.transazioni);
        expect(m.intestazione, 3);
        expect(m.colonne, {
          Campo.data: 0,
          Campo.beneficiario: 2,
          Campo.importo: 3,
        });
        final l = leggiFoglio(f, m);
        expect(l.movimenti.map((x) => x.importo), [-150, 225500]);
        expect(l.movimenti.first.riga, 5);
        expect(l.movimenti.first.beneficiario, 'Pagamento POS; caffè');
      },
    );
  });

  group('mappatura e righe', () {
    test('il piano del budget del proprietario', () {
      final foglio = leggiXlsx(xlsxFinto({'Foglio1': pianoFinto})).single;
      var m = proponiMappatura(foglio);
      expect(m.tipo, TipoFoglio.budget);
      expect(m.colonne, {Campo.categoria: 0, Campo.importo: 1});
      // Senza gruppi.
      var l = leggiFoglio(foglio, m);
      expect(l.voci.map((v) => (v.categoria, v.importo, v.gruppo)), [
        ('Affitto', 45000, null),
        ('Palestra', 5000, null),
        ('Spotify', 2099, null),
        ('Cene fuori', 6000, null),
        ('Svago', 10667, null),
        ('Regali', 3000, null),
        ('BUFFER', 0, null),
      ]);
      expect(l.scartate, isEmpty);
      // Con la colonna C per i gruppi: i subtotali non contano e Affitto,
      // prima del primo nome, va nel primo gruppo.
      m = m.conColonna(Campo.gruppo, 2);
      l = leggiFoglio(foglio, m);
      expect(l.voci.map((v) => v.gruppo), [
        'MONTHLY 60%',
        'MONTHLY 60%',
        'MONTHLY 60%',
        'MONTHLY 60%',
        'FUN STUFF 20%',
        'SAVING GOAL 10%',
        'SAVING GOAL 10%',
      ]);
    });

    test('una colonna serve a un solo campo', () {
      const m = Mappatura(
        tipo: TipoFoglio.budget,
        colonne: {Campo.categoria: 0, Campo.importo: 1},
      );
      final n = m.conColonna(Campo.gruppo, 1);
      expect(n.colonne, {Campo.categoria: 0, Campo.gruppo: 1});
      expect(n.mancante, isNotNull);
      expect(n.conColonna(Campo.gruppo, null).colonne, {Campo.categoria: 0});
    });

    test(
      'uscite ed entrate separate, righe senza importo e righe sbagliate',
      () {
        final f = Foglio('t', [
          [
            const Cella('Data'),
            const Cella('Beneficiario'),
            const Cella('Uscita'),
            const Cella('Entrata'),
            const Cella('Note'),
          ],
          [
            const Cella('01/11/2026'),
            const Cella('Ufficio'),
            Cella.vuota,
            const Cella('2.255,00'),
          ],
          [const Cella('02/11/2026'), const Cella('Bar'), const Cella('4,50')],
          [const Cella('03/11/2026'), const Cella('Medico')],
          [const Cella('domani'), const Cella('Boh'), const Cella('1,00')],
          [const Cella('04/11/2026'), Cella.vuota, const Cella('dieci')],
          [],
          [
            const Cella('Saldo finale'),
            Cella.vuota,
            Cella.vuota,
            Cella.vuota,
            Cella.vuota,
          ],
        ]);
        final m = proponiMappatura(f);
        expect(m.colonne, {
          Campo.data: 0,
          Campo.uscita: 2,
          Campo.entrata: 3,
          Campo.beneficiario: 1,
          Campo.nota: 4,
        });
        final l = leggiFoglio(f, m);
        expect(l.movimenti.map((x) => (x.beneficiario, x.importo)), [
          ('Ufficio', 225500),
          ('Bar', -450),
          ('Medico', 0),
        ]);
        expect(l.scartate.map((s) => s.riga), [5, 6, 8]);
        expect(
          l.scartate.first.motivo(lProvvisoria),
          contains('data non valida'),
        );
      },
    );

    test('importo unico con le uscite in positivo', () {
      final f = Foglio('carta', [
        [const Cella('Data'), const Cella('Importo')],
        [const Cella('01/11/2026'), const Cella('12,00')],
        [const Cella('02/11/2026'), const Cella('-5,00')],
      ]);
      final m = proponiMappatura(f).copiaCon(usciteInPositivo: true);
      expect(leggiFoglio(f, m).movimenti.map((x) => x.importo), [-1200, 500]);
    });
  });

  test('doppioni: uguali, simili entro tre giorni, uno per uno', () {
    final d = DateTime(2026, 11, 10);
    final esito = trovaDoppioni(
      esistenti: [
        (chiave: 'a', data: d, importo: -450),
        (chiave: 'a', data: d.add(const Duration(days: 2)), importo: -1000),
        (chiave: 'b', data: d, importo: -700),
      ],
      nuove: [
        (chiave: 'a', data: d, importo: -450),
        (chiave: 'a', data: d, importo: -450),
        (chiave: 'a', data: d, importo: -1000),
        (chiave: 'a', data: d, importo: -700),
        (chiave: 'b', data: d.add(const Duration(days: 5)), importo: -700),
      ],
    );
    expect(esito.map((e) => (e.tipo, e.indice)), [
      (Corrispondenza.uguale, 0),
      (Corrispondenza.nessuna, null),
      (Corrispondenza.simile, 1),
      (Corrispondenza.nessuna, null),
      (Corrispondenza.nessuna, null),
    ]);
  });

  test('doppioni: i giorni sono di calendario, anche con l\'ora legale', () {
    // Con TZ=Europe/Rome, dal 30 marzo al 3 aprile 2024 passano 95 ore:
    // 4 giorni, non 3.
    final esito = trovaDoppioni(
      esistenti: [(chiave: 'a', data: DateTime(2024, 3, 30), importo: -450)],
      nuove: [
        (chiave: 'a', data: DateTime(2024, 4, 3), importo: -450),
        (chiave: 'a', data: DateTime(2024, 4, 2), importo: -450),
      ],
    );
    expect(esito.map((e) => (e.tipo, e.indice)), [
      (Corrispondenza.nessuna, null),
      (Corrispondenza.simile, 0),
    ]);
  });

  test('categorie con il gruppo', () {
    expect(dividiCategoria('Spese fisse: Affitto'), (
      gruppo: 'Spese fisse',
      nome: 'Affitto',
    ));
    expect(dividiCategoria('Casa > Bollette'), (
      gruppo: 'Casa',
      nome: 'Bollette',
    ));
    expect(dividiCategoria('Diesel/Bus'), (gruppo: null, nome: 'Diesel/Bus'));
  });

  test('link dei fogli Google', () {
    expect(
      linkEsportazioneGoogle(
        'https://docs.google.com/spreadsheets/d/1AbC-d_9/edit#gid=0',
      ).toString(),
      'https://docs.google.com/spreadsheets/d/1AbC-d_9/export?format=xlsx',
    );
    expect(
      linkEsportazioneGoogle(
        'docs.google.com/spreadsheets/u/1/d/XyZ/edit?usp=sharing',
      ).toString(),
      'https://docs.google.com/spreadsheets/d/XyZ/export?format=xlsx',
    );
    expect(
      linkEsportazioneGoogle(
        'https://docs.google.com/spreadsheets/d/e/2PACX-1v/pubhtml',
      ).toString(),
      'https://docs.google.com/spreadsheets/d/e/2PACX-1v/pub?output=xlsx',
    );
    expect(linkEsportazioneGoogle('https://example.com/foglio'), isNull);
  });

  test('il modello in inglese si rilegge da solo, con le colonne inglesi', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final fogli = leggiXlsx(modelloDaCompilare(en));
    expect(fogli.map((f) => f.nome), [
      'Budget',
      'Transactions',
      'Instructions',
    ]);
    final budget = proponiMappatura(fogli[0]);
    expect(budget.tipo, TipoFoglio.budget);
    final voci = leggiFoglio(fogli[0], budget).voci;
    expect(voci.first.gruppo, 'Fixed costs');
    expect(voci.first.importo, 75000);
    final trans = proponiMappatura(fogli[1]);
    expect(trans.tipo, TipoFoglio.transazioni);
    final letto = leggiFoglio(fogli[1], trans);
    expect(letto.scartate, isEmpty);
    expect(letto.movimenti.map((m) => m.importo), [
      225500,
      -75000,
      -6240,
      -450,
    ]);
    expect(letto.movimenti.first.data, DateTime(2026, 11, 1));
  });

  test('riconosce le intestazioni inglesi di un estratto conto', () {
    final f = Foglio('banca', [
      [
        const Cella('Transaction date'),
        const Cella('Description'),
        const Cella('Debit'),
        const Cella('Credit'),
        const Cella('Account'),
      ],
    ]);
    final m = proponiMappatura(f);
    expect(m.tipo, TipoFoglio.transazioni);
    expect(m.colonne, {
      Campo.data: 0,
      Campo.beneficiario: 1,
      Campo.uscita: 2,
      Campo.entrata: 3,
      Campo.conto: 4,
    });
  });

  test('il modello da compilare si rilegge da solo', () {
    final fogli = leggiXlsx(modelloDaCompilare(lProvvisoria));
    expect(fogli.map((f) => f.nome), ['Budget', 'Transazioni', 'Istruzioni']);
    final budget = proponiMappatura(fogli[0]);
    expect(budget.tipo, TipoFoglio.budget);
    expect(budget.colonne, {
      Campo.categoria: 1,
      Campo.gruppo: 0,
      Campo.importo: 2,
    });
    final voci = leggiFoglio(fogli[0], budget).voci;
    expect(voci.first.gruppo, 'Spese fisse');
    expect(voci.first.importo, 75000);
    final trans = proponiMappatura(fogli[1]);
    expect(trans.tipo, TipoFoglio.transazioni);
    expect(trans.colonne.keys.toSet(), {
      Campo.data,
      Campo.conto,
      Campo.beneficiario,
      Campo.categoria,
      Campo.nota,
      Campo.uscita,
      Campo.entrata,
    });
    final l = leggiFoglio(fogli[1], trans);
    expect(l.scartate, isEmpty);
    expect(l.movimenti.map((m) => m.importo), [225500, -75000, -6240, -450]);
  });

  group('nel database', () {
    late DatabaseDuckySaving db;

    setUp(() async {
      db = DatabaseDuckySaving(NativeDatabase.memory());
      await caricaDatiEsempio(db);
    });
    tearDown(() => db.close());

    Future<String> idConto(String nome) async =>
        (await db.select(db.conti).get()).firstWhere((c) => c.nome == nome).id;

    group('categorie con lo stesso nome', () {
      Future<AnteprimaImportazione> prepara(String csv) {
        final f = Foglio('t', leggiRigheCsv(csv));
        return preparaImportazione(
          db,
          leggiFoglio(f, proponiMappatura(f)),
          mese: const Mese(2026, 12),
        );
      }

      Future<String> varie(String gruppo) async =>
          db.creaCategoria(await db.creaGruppo(gruppo), 'Varie');

      test(
        '«Gruppo: Categoria» non prende quella di un altro gruppo',
        () async {
          await varie('Casa');
          await db.creaGruppo('Auto');
          final a = await prepara(
            'Data;Importo;Categoria;Conto\n01/12/2026;-5;Auto: Varie;C\n',
          );
          expect(a.movimenti.single.categoriaId, isNull);
          expect(a.movimenti.single.categoriaNuova, (
            gruppo: 'Auto',
            nome: 'Varie',
          ));
        },
      );

      test('nel piano restano entrambe, anche se una c\'è già', () async {
        final casa = await varie('Casa');
        final a = await prepara(
          'Gruppo;Categoria;Importo\nCasa;Varie;10\nAuto;Varie;20\n',
        );
        expect(a.scartate, isEmpty);
        expect(a.voci.map((v) => v.categoriaId), [casa, null]);
        await importaFoglio(db, a);
        final nomi = (await db.select(db.categorie).get()).where(
          (c) => c.nome == 'Varie',
        );
        expect(nomi, hasLength(2));
      });

      test('un gruppo scritto diversamente trova l\'unica categoria', () async {
        final casa = await varie('Casa');
        final a = await prepara(
          'Gruppo;Categoria;Importo\nSpese di casa;Varie;10\n',
        );
        expect(a.voci.single.categoriaId, casa);
      });
    });

    test('transazioni: conti e categorie per nome, doppioni, beneficiario', () async {
      final corrente = await idConto('Conto corrente');
      final registro = await db.registroConto(corrente);
      final esistente = registro
          .firstWhere(
            (r) =>
                r.transazione.importo < 0 && r.transazione.beneficiario != null,
          )
          .transazione;
      final f = Foglio('t', [
        [
          const Cella('Data'),
          const Cella('Conto'),
          const Cella('Beneficiario'),
          const Cella('Categoria'),
          const Cella('Importo'),
        ],
        [
          Cella(
            '${esistente.data.day}/${esistente.data.month}/${esistente.data.year}',
          ),
          Cella.vuota,
          const Cella('Chiunque'),
          Cella.vuota,
          Cella('${esistente.importo / 100}'.replaceAll('.', ',')),
        ],
        [
          const Cella('20/11/2026'),
          const Cella('conto CORRENTE'),
          Cella(esistente.beneficiario!),
          Cella.vuota,
          const Cella('-1,00'),
        ],
        [
          const Cella('21/11/2026'),
          const Cella('PayPal'),
          const Cella('Negozio'),
          const Cella('Svago: Libri'),
          const Cella('-15,00'),
        ],
        [
          const Cella('22/11/2026'),
          Cella.vuota,
          const Cella('Bar'),
          const Cella('ristoranti e bar'),
          const Cella('-3,00'),
        ],
      ]);
      final lettura = leggiFoglio(f, proponiMappatura(f));
      expect(lettura.movimenti, hasLength(4));
      final a = await preparaImportazione(
        db,
        lettura,
        contoId: corrente,
        mese: Mese(2026, 11),
      );
      expect(a.movimenti.map((m) => m.doppione), [
        Corrispondenza.uguale,
        Corrispondenza.nessuna,
        Corrispondenza.nessuna,
        Corrispondenza.nessuna,
      ]);
      expect(a.movimenti.map((m) => m.scelta), [false, true, true, true]);
      expect(a.movimenti[1].contoId, corrente);
      expect(
        a.movimenti[1].categoriaDalBeneficiario,
        esistente.categoriaId != null,
      );
      expect(a.movimenti[1].categoriaId, esistente.categoriaId);
      expect(a.movimenti[2].contoId, isNull);
      expect(a.contiNuovi, ['PayPal']);
      expect(a.categorieNuove, ['Svago: Libri']);
      expect(a.gruppiNuovi, ['Svago']);
      expect(a.movimenti[3].categoria, 'Ristoranti e bar');

      final prima = (await db.select(db.transazioni).get()).length;
      final esito = await importaFoglio(db, a);
      expect(esito, (transazioni: 3, conti: 1, categorie: 1, assegnazioni: 0));
      expect((await db.select(db.transazioni).get()).length, prima + 3);
      final paypal = await idConto('PayPal');
      final righe = await db.registroConto(paypal);
      expect(righe.single.transazione.importo, -1500);
      expect(righe.single.transazione.riconciliata, isFalse);

      // Importando di nuovo lo stesso foglio sono tutti doppioni.
      final ancora = await preparaImportazione(
        db,
        lettura,
        contoId: corrente,
        mese: Mese(2026, 11),
      );
      expect(
        ancora.movimenti.every((m) => m.doppione == Corrispondenza.uguale),
        isTrue,
      );
      expect(ancora.scelti, isEmpty);
    });

    test(
      'senza conto nel foglio e senza conto scelto la riga è scartata',
      () async {
        final f = Foglio('t', [
          [const Cella('Data'), const Cella('Importo')],
          [const Cella('01/11/2026'), const Cella('-1,00')],
        ]);
        final l = leggiFoglio(f, proponiMappatura(f));
        final a = await preparaImportazione(db, l, mese: Mese(2026, 11));
        expect(a.movimenti, isEmpty);
        expect(a.scartate.single.motivo(lProvvisoria), 'manca il conto');
        final b = await preparaImportazione(
          db,
          l,
          nuovoConto: 'Hype',
          mese: Mese(2026, 11),
        );
        expect(b.contiNuovi, ['Hype']);
        await importaFoglio(db, b);
        expect(
          (await db.registroConto(await idConto('Hype')))
              .single
              .transazione
              .importo,
          -100,
        );
      },
    );

    test(
      'piano del budget: categorie riusate o nuove, assegnato del mese',
      () async {
        final foglio = leggiXlsx(
          xlsxFinto({
            'Piano': [
              ['Gruppo', 'Categoria', 'Importo mensile'],
              ['Spese fisse', 'affitto', 800],
              ['Spese fisse', 'Palestra', 50],
              ['Svago', 'Cene fuori', 60],
              ['Svago', 'Cene fuori', 70],
            ],
          }),
        ).single;
        final l = leggiFoglio(foglio, proponiMappatura(foglio));
        final mese = Mese(2026, 12);
        final a = await preparaImportazione(db, l, mese: mese);
        expect(a.voci.map((v) => (v.voce.categoria, v.gruppo, v.nuova)), [
          ('affitto', 'Spese fisse', false),
          ('Palestra', 'Spese fisse', true),
          ('Cene fuori', 'Svago', true),
        ]);
        expect(a.scartate.single.riga, 5);
        expect(a.gruppiNuovi, ['Svago']);
        expect(a.categorieNuove, [
          'Spese fisse: Palestra',
          'Svago: Cene fuori',
        ]);
        final esito = await importaFoglio(db, a);
        expect(esito, (
          transazioni: 0,
          conti: 0,
          categorie: 2,
          assegnazioni: 3,
        ));
        final categorie = {
          for (final c in await db.select(db.categorie).get()) c.id: c.nome,
        };
        final perNome = {
          for (final a in await (db.select(
            db.assegnazioni,
          )..where((a) => a.mese.equals(mese.chiave))).get())
            categorie[a.categoriaId]: a.importo,
        };
        expect(perNome['Affitto'], 80000);
        expect(perNome['Palestra'], 5000);
        expect(perNome['Cene fuori'], 6000);
      },
    );
  });
}
