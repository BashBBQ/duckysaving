/// Esportazione in Excel: le transazioni di tutti i conti, il Budget dei
/// mesi del periodo e la tabella "Entrate e uscite" mese per mese.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../core/filtro_report.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../importa/tabella.dart';
import '../formati.dart';
import '../transazioni/schermata_transazioni.dart' show testiRiga;

/// Il file `.xlsx` con tre fogli: "Transazioni" (tutte, dalla più
/// recente), "Budget" e "Entrate e uscite" da [inizio] a [mese], mese per
/// mese. Come nel Report, il periodo parte al più presto dal mese della
/// prima transazione.
/// Gli importi sono numeri con due decimali e le date sono date, così in
/// Excel si sommano e si ordinano.
Future<Uint8List> esportaInExcel(
  DatabaseDuckySaving db, {
  required Mese mese,
  required Mese inizio,
  FiltroReport filtro = const FiltroReport(),
}) async {
  final registro = await db.registroConto(null);
  final transazioni = <List<Object>>[
    [
      'Data',
      'Conto',
      'Beneficiario',
      'Categoria',
      'Nota',
      'Uscita',
      'Entrata',
      'Riconciliata',
    ],
    for (final r in registro.expand((r) => r.perCategoria()))
      () {
        final t = r.transazione;
        final testi = testiRiga(r);
        return <Object>[
          DataCella(t.data),
          r.conto,
          testi.beneficiario,
          testi.categoria,
          t.nota ?? '',
          if (t.importo < 0) ImportoCella(-t.importo) else '',
          if (t.importo > 0) ImportoCella(t.importo) else '',
          t.riconciliata ? 'Sì' : 'No',
        ];
      }(),
  ];

  final andamento = await db.andamentoMesi(inizio, mese, filtro: filtro);
  final tabella = andamento.tabella;

  // Il Budget di ogni mese del periodo, uno sotto l'altro.
  final categorie = await db.categorieOrdinate();
  final righeBudget = <List<Object>>[
    ['Mese', 'Gruppo', 'Categoria', 'Assegnato', 'Speso', 'Disponibile'],
  ];
  for (final m in tabella.mesi) {
    final budget = await db.budgetDelMese(m);
    final nome = meseBreve(m);
    righeBudget.addAll([
      for (final (g, c) in categorie)
        if (budget.voce(c.id) case final v?)
          [
            nome,
            g.nome,
            c.nome,
            ImportoCella(v.assegnato),
            ImportoCella(v.speso),
            ImportoCella(v.disponibile),
          ],
      [
        nome,
        '',
        'Totale',
        ImportoCella(budget.totaleAssegnato),
        ImportoCella(budget.totaleSpeso),
        ImportoCella(budget.totaleDisponibile),
      ],
      [nome, '', 'Da assegnare', ImportoCella(budget.daAssegnare)],
      [],
    ]);
  }
  righeBudget.removeLast();
  final primo = tabella.mesi.first;
  final nomeBudget = primo == mese
      ? 'Budget ${meseBreve(mese)}'
      : 'Budget ${meseBreve(primo)} - ${meseBreve(mese)}';

  List<Object> riga(String nome, List<int> valori, int media, int totale) => [
    nome,
    for (final v in valori) ImportoCella(v),
    ImportoCella(media),
    ImportoCella(totale),
  ];
  final entrateUscite = <List<Object>>[
    ['Voce', for (final m in tabella.mesi) meseBreve(m), 'Media', 'Totale'],
    riga(
      'Totale entrate',
      tabella.entrate.valori,
      tabella.entrate.media,
      tabella.entrate.totale,
    ),
    for (final g in tabella.gruppi) ...[
      riga(andamento.nomeGruppo(g.id), g.valori, g.media, g.totale),
      for (final c in g.figlie)
        riga(
          '    ${andamento.nomeCategoria(c.id)}',
          c.valori,
          c.media,
          c.totale,
        ),
    ],
    riga(
      'Totale uscite',
      tabella.uscite.valori,
      tabella.uscite.media,
      tabella.uscite.totale,
    ),
    riga(
      'Netto',
      tabella.netto.valori,
      tabella.netto.media,
      tabella.netto.totale,
    ),
  ];

  return scriviXlsx([
    (
      nome: 'Transazioni',
      righe: transazioni,
      larghezze: const [12, 20, 28, 28, 30, 12, 12, 12],
    ),
    (
      nome: nomeBudget,
      righe: righeBudget,
      larghezze: const [12, 24, 28, 14, 14, 14],
    ),
    (
      nome: 'Entrate e uscite',
      righe: entrateUscite,
      larghezze: [32, for (final _ in tabella.mesi) 12, 12, 14],
    ),
  ]);
}

/// Nome proposto per il file esportato.
String nomeFileEsportato(String? budget, Mese mese) =>
    'DuckySaving${budget == null ? '' : ' - $budget'} - '
    '${mese.anno}-${dueCifre(mese.numero)}.xlsx';

/// Salva il file esportato dove sceglie l'utente; vero se salvato.
Future<bool> salvaEsportazione(Uint8List byte, String nome) async {
  final dove = await FilePicker.saveFile(
    dialogTitle: 'Salva l\'esportazione in Excel',
    fileName: nome,
    bytes: byte,
    mimeType:
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
  return dove != null;
}
