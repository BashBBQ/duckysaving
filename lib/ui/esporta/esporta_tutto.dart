// SPDX-License-Identifier: GPL-3.0-or-later
/// «Esporta in Excel» da Altro: tutto il budget in un file `.xlsx`, pensato
/// anche per essere letto da un altro programma (per esempio un'IA).
/// Fogli Transazioni, Budget per mese, Conti, Categorie, Ricorrenti e Info;
/// importi numerici in euro con due decimali, date aaaa-mm-gg, nessuna
/// cella unita. Tutto offline.
library;

import 'dart:typed_data';

import '../../core/andamento.dart' show mesiTra;
import '../../core/budget.dart';
import '../../core/mese.dart';
import '../../core/ricorrenza.dart';
import '../../dati/database.dart';
import '../../importa/tabella.dart';
import '../../l10n/app_localizations.dart';
import '../dialoghi.dart' show nomeTipoConto;
import '../formati.dart';
import '../ricorrenti/modulo_ricorrenza.dart' show nomeFrequenza;
import '../transazioni/schermata_transazioni.dart' show testiRiga;

/// Data come testo aaaa-mm-gg.
String dataIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${dueCifre(d.month)}-'
    '${dueCifre(d.day)}';

/// Sostituisce i beneficiari con «Beneficiario 1», «Beneficiario 2»…,
/// sempre lo stesso numero per lo stesso nome (maiuscole a parte).
class _Anonimi {
  _Anonimi(this.l);

  final AppLocalizations l;
  final _codici = <String, String>{};

  String beneficiario(String nome) {
    if (nome.trim().isEmpty) return '';
    return _codici.putIfAbsent(
      nome.trim().toLowerCase(),
      () => l.xlBeneficiarioN(_codici.length + 1),
    );
  }
}

/// Il file `.xlsx` con tutto il budget. Con [da] e [a] (giorni compresi)
/// transazioni e mesi del Budget si limitano al periodo; senza, tutto.
/// Con [anonimo] i beneficiari diventano «Beneficiario N» e le note si
/// tolgono; conti e categorie restano.
Future<Uint8List> esportaTuttoInExcel(
  DatabaseDuckySaving db,
  AppLocalizations l, {
  required String nomeBudget,
  DateTime? da,
  DateTime? a,
  bool anonimo = false,
  DateTime? adesso,
}) async {
  final ora = adesso ?? DateTime.now();
  final anonimi = _Anonimi(l);
  String beneficiario(String nome) =>
      anonimo ? anonimi.beneficiario(nome) : nome;
  String nota(String? n) => anonimo ? '' : (n ?? '');

  final gruppi = {
    for (final g in await db.select(db.gruppiCategorie).get()) g.id: g,
  };
  final tutteCategorie = await db.select(db.categorie).get();
  final categoriePerId = {for (final c in tutteCategorie) c.id: c};
  String gruppoDi(String? categoriaId) {
    final c = categoriePerId[categoriaId];
    return c == null ? '' : gruppi[c.gruppoId]?.nome ?? '';
  }

  // Transazioni, dalla più vecchia.
  final inizioGiorno = da == null ? null : DateTime(da.year, da.month, da.day);
  final dopoFine = a == null ? null : DateTime(a.year, a.month, a.day + 1);
  final registro = [
    for (final r in await db.registroConto(null))
      if ((inizioGiorno == null ||
              !r.transazione.data.toLocal().isBefore(inizioGiorno)) &&
          (dopoFine == null || r.transazione.data.toLocal().isBefore(dopoFine)))
        r,
  ]..sort((x, y) => x.transazione.data.compareTo(y.transazione.data));
  final transazioni = <List<Object>>[
    [
      l.data,
      l.conto,
      l.beneficiario,
      l.categoria,
      l.gruppo,
      l.nota,
      l.tipoEntrata,
      l.tipoUscita,
      l.stato,
    ],
    for (final r in registro.expand((r) => r.perCategoria()))
      () {
        final t = r.transazione;
        final testi = testiRiga(l, r);
        return <Object>[
          DataCella(t.data.toLocal(), iso: true),
          r.conto,
          r.trasferimento
              ? testi.beneficiario
              : beneficiario(testi.beneficiario),
          testi.categoria,
          r.trasferimento ? '' : gruppoDi(t.categoriaId),
          nota(t.nota),
          if (t.importo > 0) ImportoCella(t.importo) else '',
          if (t.importo < 0) ImportoCella(-t.importo) else '',
          t.riconciliata ? l.riconciliata : l.daRiconciliare,
        ];
      }(),
  ];

  // Budget per mese: una riga per categoria e mese.
  final oggi = Mese.di(ora);
  Mese? primoMese;
  if (da != null) {
    primoMese = Mese.di(da);
  } else if (registro.isNotEmpty) {
    primoMese = Mese.di(registro.first.transazione.data.toLocal());
  }
  final assegnazioni = await db.select(db.assegnazioni).get();
  if (da == null && assegnazioni.isNotEmpty) {
    final primaAssegnazione = Mese.daChiave(
      assegnazioni.map((x) => x.mese).reduce((x, y) => x < y ? x : y),
    );
    if (primoMese == null || primaAssegnazione < primoMese) {
      primoMese = primaAssegnazione;
    }
  }
  final ultimoMese = a != null ? Mese.di(a) : oggi;
  primoMese ??= ultimoMese;
  final ordinate = await db.categorieOrdinate();
  final budget = <List<Object>>[
    [
      l.xlMese,
      l.gruppo,
      l.categoria,
      l.colAssegnato,
      l.colSpeso,
      l.colDisponibile,
    ],
  ];
  final mesi = mesiTra(primoMese, ultimoMese);
  final riepiloghi = mesi.isEmpty
      ? const <List<RiepilogoBudget>>[]
      : await db.budgetDeiMesi(primoMese, mesi.length, [
          [for (final (_, c) in ordinate) c.id],
        ]);
  for (final (i, m) in mesi.indexed) {
    final riepilogo = riepiloghi[i].single;
    final nome = '${m.anno}-${dueCifre(m.numero)}';
    for (final (g, c) in ordinate) {
      final v = riepilogo.voce(c.id);
      if (v == null) continue;
      budget.add([
        nome,
        g.nome,
        c.nome,
        ImportoCella(v.assegnato),
        ImportoCella(v.speso),
        ImportoCella(v.disponibile),
      ]);
    }
    budget.add([
      nome,
      '',
      l.daAssegnare,
      '',
      '',
      ImportoCella(riepilogo.daAssegnare),
    ]);
  }

  // Conti: aperti nell'ordine scelto, poi i chiusi.
  final conti = <List<Object>>[
    [l.conto, l.tipo, l.sezioneBudget, l.stato, l.saldo],
    for (final (chiuso, elenco) in [
      (false, await db.saldiConti()),
      (true, await db.saldiConti(chiusi: true)),
    ])
      for (final s in elenco)
        [
          s.conto.nome,
          nomeTipoConto(l, s.conto.tipo),
          s.conto.fuoriBudget ? l.fuoriBudget : l.xlNelBudget,
          chiuso ? l.xlChiuso : l.xlAperto,
          ImportoCella(s.saldo),
        ],
  ];

  // Categorie, anche quelle nascoste.
  final ordineGruppi = gruppi.values.toList()
    ..sort((x, y) => x.ordine.compareTo(y.ordine));
  final categorie = <List<Object>>[
    [
      l.gruppo,
      l.categoria,
      l.xlObiettivo,
      l.xlScadenzaObiettivo,
      l.xlSforamento,
      l.spesaFissa,
      l.xlNascosta,
    ],
    for (final g in ordineGruppi)
      for (final c
          in tutteCategorie.where((c) => c.gruppoId == g.id).toList()
            ..sort((x, y) => x.ordine.compareTo(y.ordine)))
        [
          g.nome,
          c.nome,
          if (c.obiettivoImporto case final o?) ImportoCella(o) else '',
          if (c.obiettivoScadenza case final s?)
            '${Mese.daChiave(s).anno}-${dueCifre(Mese.daChiave(s).numero)}'
          else
            '',
          c.sforamento == GestioneSforamento.categoria
              ? l.xlSforaCategoria
              : l.xlSforaDaAssegnare,
          c.spesaFissa ? l.xlSi : l.xlNo,
          c.nascosta ? l.xlSi : l.xlNo,
        ],
  ];

  // Ricorrenti.
  final ricorrenti = <List<Object>>[
    [
      l.tipo,
      l.beneficiario,
      l.conto,
      l.xlVersoConto,
      l.categoria,
      l.xlFrequenza,
      l.importo,
      l.xlInizio,
      l.xlFine,
      l.xlProssima,
      l.xlInserisciDaSola,
      l.nota,
    ],
    for (final r in await db.elencoRicorrenze())
      [
        switch (r.ricorrenza.tipo) {
          TipoMovimento.uscita => l.tipoUscita,
          TipoMovimento.entrata => l.tipoEntrata,
          TipoMovimento.trasferimento => l.tipoTrasferimento,
        },
        beneficiario(r.ricorrenza.beneficiario ?? ''),
        r.conto,
        r.versoConto ?? '',
        r.categoria ?? '',
        nomeFrequenza(l, r.ricorrenza.frequenza),
        ImportoCella(r.ricorrenza.importo),
        DataCella(r.ricorrenza.inizio.toLocal(), iso: true),
        if (r.ricorrenza.fine case final f?)
          DataCella(f.toLocal(), iso: true)
        else
          '',
        if (r.prossima case final p?) DataCella(p.toLocal(), iso: true) else '',
        r.ricorrenza.automatica ? l.xlSi : l.xlNo,
        nota(r.ricorrenza.nota),
      ],
  ];

  final info = <List<Object>>[
    [l.xlVoce, l.xlValore],
    [l.sezioneBudget, nomeBudget],
    [
      l.xlEsportatoIl,
      '${dataIso(ora)} ${dueCifre(ora.hour)}:${dueCifre(ora.minute)}',
    ],
    [
      l.xlPeriodo,
      da == null && a == null
          ? l.xlTutto
          : '${da == null ? l.xlDallInizio : dataIso(da)} – '
                '${a == null ? dataIso(ora) : dataIso(a)}',
    ],
    [l.xlAnonimizzati, anonimo ? l.xlSi : l.xlNo],
    [l.xlImporti, l.xlImportiNota],
    [l.xlFoglioBudgetPerMese, l.xlBudgetPerMeseNota],
    [l.sezioneTransazioni, '${registro.length}'],
  ];

  return scriviXlsx([
    (
      nome: l.sezioneTransazioni,
      righe: transazioni,
      larghezze: const [12, 20, 28, 26, 22, 30, 12, 12, 16],
    ),
    (
      nome: l.xlFoglioBudgetPerMese,
      righe: budget,
      larghezze: const [10, 22, 26, 14, 14, 14],
    ),
    (nome: l.schedaConti, righe: conti, larghezze: const [24, 18, 14, 10, 14]),
    (
      nome: l.xlFoglioCategorie,
      righe: categorie,
      larghezze: const [22, 26, 12, 18, 30, 12, 10],
    ),
    (
      nome: l.sezioneRicorrenti,
      righe: ricorrenti,
      larghezze: const [14, 26, 20, 20, 24, 22, 12, 12, 12, 12, 16, 30],
    ),
    (nome: l.xlFoglioInfo, righe: info, larghezze: const [32, 70]),
  ]);
}

/// Nome proposto per il file.
String nomeFileTutto(AppLocalizations l, String? budget, DateTime oggi) =>
    l.xlFileTutto(budget == null ? '' : ' - $budget', dataIso(oggi));
