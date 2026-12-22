// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/ui/budget/schermata_budget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../aiuti/dati_sintetici.dart';

/// Il budget dei mesi affiancati, calcolato in una sola passata, deve dare
/// gli stessi numeri del calcolo mese per mese di prima (copiato qui sotto
/// com'era: [calcolaBudgetOriginale]).
void main() {
  String descrivi(RiepilogoBudget r) => [
    '${r.mese} da:${r.daAssegnare} e:${r.entrateMese} a:${r.assegnatoMese}',
    's:${r.sforamentoMesePrecedente} r:${r.rimastoMesePrecedente}',
    for (final v in r.voci)
      '${v.categoriaId} ${v.riportato}/${v.assegnato}/${v.attivita}'
          ' ${v.obiettivo?.mancante}/${v.obiettivo?.percentuale}'
          '/${v.obiettivo?.quotaMensile}',
  ].join('\n');

  test('calcolaBudgetMesi coincide con il calcolo mese per mese', () {
    var seme = 7;
    int casuale(int massimo) {
      seme = (seme * 1103515245 + 12345) & 0x7fffffff;
      return seme % massimo;
    }

    final categorie = [for (var i = 0; i < 8; i++) 'c$i'];
    final inizio = Mese(2024, 3);
    final assegnazioni = <Assegnazione>[];
    final movimenti = <MovimentoBudget>[];
    var m = inizio;
    for (var i = 0; i < 24; i++) {
      for (final c in categorie) {
        if (casuale(3) > 0) {
          assegnazioni.add(
            Assegnazione(categoriaId: c, mese: m, importo: casuale(9000)),
          );
        }
      }
      for (var j = 0; j < 30; j++) {
        final tipo = casuale(10);
        movimenti.add(
          MovimentoBudget(
            data: DateTime(m.anno, m.numero, 1 + casuale(28)),
            importo: tipo < 2 ? 50000 + casuale(50000) : -casuale(8000),
            categoriaId: tipo < 2 ? null : categorie[casuale(8)],
            trasferimento: tipo == 2,
            meseSuccessivo: tipo == 0,
          ),
        );
      }
      m = m.successivo;
    }
    // Entrate prima di ogni categoria: contano solo nei totali.
    movimenti.add(
      MovimentoBudget(data: DateTime(2023, 12, 5), importo: 100000),
    );
    final obiettivi = {
      'c1': Obiettivo(importo: 40000, scadenza: Mese(2025, 6)),
      'c4': const Obiettivo(importo: 10000),
    };
    final sforamento = {
      'c2': GestioneSforamento.categoria,
      'c5': GestioneSforamento.categoria,
    };
    final viste = [
      categorie.sublist(0, 6),
      categorie.sublist(6),
      ['senzaDati'],
    ];

    for (
      var primo = Mese(2023, 10);
      primo < Mese(2026, 6);
      primo = primo.successivo
    ) {
      for (final quanti in [1, 2, 3, 5]) {
        final mesi = calcolaBudgetMesi(
          primo: primo,
          quanti: quanti,
          viste: viste,
          assegnazioni: assegnazioni,
          movimenti: movimenti,
          obiettivi: obiettivi,
          sforamento: sforamento,
        );
        var mese = primo;
        for (var i = 0; i < quanti; i++) {
          for (var v = 0; v < viste.length; v++) {
            final atteso = calcolaBudgetOriginale(
              mese: mese,
              categorie: viste[v],
              assegnazioni: assegnazioni,
              movimenti: movimenti,
              obiettivi: obiettivi,
              sforamento: sforamento,
            );
            expect(
              descrivi(mesi[i][v]),
              descrivi(atteso),
              reason: 'primo $primo, quanti $quanti, mese $mese, vista $v',
            );
          }
          mese = mese.successivo;
        }
      }
    }
  });

  test(
    'caricaMesi dal database coincide con il budget mese per mese',
    () async {
      final db = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(db.close);
      final primo = await creaDatiSintetici(
        db,
        mesi: 18,
        nCategorie: 10,
        movimentiAlMese: 40,
        nascoste: 2,
      );
      for (final da in [primo.precedente, Mese(2019, 7), Mese(2020, 5)]) {
        final mesi = await caricaMesi(db, da, 3);
        var mese = da;
        for (final dati in mesi) {
          expect(
            descrivi(dati.riepilogo),
            descrivi(await db.budgetDelMese(mese)),
          );
          expect(
            descrivi(dati.riepilogoNascoste!),
            descrivi(await db.budgetDelMese(mese, nascoste: true)),
          );
          mese = mese.successivo;
        }
      }
    },
  );
}

/// Copia di `calcolaBudget` prima del calcolo in una passata.
RiepilogoBudget calcolaBudgetOriginale({
  required Mese mese,
  required List<String> categorie,
  required Iterable<Assegnazione> assegnazioni,
  required Iterable<MovimentoBudget> movimenti,
  Map<String, Obiettivo> obiettivi = const {},
  Map<String, GestioneSforamento> sforamento = const {},
}) {
  // Assegnato e attività per mese e categoria, solo fino al mese richiesto.
  final assegnato = <int, Map<String, int>>{};
  final attivita = <int, Map<String, int>>{};
  var entrate = 0;
  var assegnatoDelMese = 0;
  var entrateDelMese = 0;
  var totaleAssegnato = 0;
  int? primoMese;

  void segnaMese(int chiave) {
    if (primoMese == null || chiave < primoMese!) primoMese = chiave;
  }

  for (final a in assegnazioni) {
    if (a.mese > mese) continue;
    if (a.mese == mese) assegnatoDelMese += a.importo;
    final perCategoria = assegnato.putIfAbsent(a.mese.chiave, () => {});
    perCategoria[a.categoriaId] =
        (perCategoria[a.categoriaId] ?? 0) + a.importo;
    totaleAssegnato += a.importo;
    segnaMese(a.mese.chiave);
  }

  for (final m in movimenti) {
    if (m.trasferimento) continue;
    final meseMovimento = m.mese;
    if (meseMovimento > mese) continue;
    final id = m.categoriaId;
    if (id == null) {
      entrate += m.importo;
      if (meseMovimento == mese) entrateDelMese += m.importo;
    } else {
      final perCategoria = attivita.putIfAbsent(meseMovimento.chiave, () => {});
      perCategoria[id] = (perCategoria[id] ?? 0) + m.importo;
      segnaMese(meseMovimento.chiave);
    }
  }

  // Si scorrono i mesi dal primo con dati a quello richiesto, portando avanti
  // il disponibile positivo e accumulando gli sforamenti dei mesi chiusi.
  final idCategorie = <String>{
    ...categorie,
    for (final m in assegnato.values) ...m.keys,
    for (final m in attivita.values) ...m.keys,
  };
  final riportato = {for (final id in idCategorie) id: 0};
  var sforamentiChiusi = 0;
  var sforamentoPrecedente = 0;

  if (primoMese != null) {
    for (var m = Mese.daChiave(primoMese!); m < mese; m = m.successivo) {
      sforamentoPrecedente = 0;
      for (final id in idCategorie) {
        final disponibile =
            riportato[id]! +
            (assegnato[m.chiave]?[id] ?? 0) +
            (attivita[m.chiave]?[id] ?? 0);
        if (disponibile < 0 && sforamento[id] != GestioneSforamento.categoria) {
          sforamentiChiusi += disponibile;
          sforamentoPrecedente += disponibile;
          riportato[id] = 0;
        } else {
          riportato[id] = disponibile;
        }
      }
    }
  }

  final voci = <VoceBudget>[];
  for (final id in categorie) {
    final voce = VoceBudget(
      categoriaId: id,
      riportato: riportato[id]!,
      assegnato: assegnato[mese.chiave]?[id] ?? 0,
      attivita: attivita[mese.chiave]?[id] ?? 0,
    );
    final obiettivo = obiettivi[id];
    voci.add(
      obiettivo == null
          ? voce
          : VoceBudget(
              categoriaId: id,
              riportato: voce.riportato,
              assegnato: voce.assegnato,
              attivita: voce.attivita,
              obiettivo: statoObiettivo(
                obiettivo: obiettivo,
                mese: mese,
                riportato: voce.riportato,
                attivita: voce.attivita,
                disponibile: voce.disponibile,
              ),
            ),
    );
  }

  // Le categorie non richieste ma con movimenti incidono comunque sul totale:
  // "Da assegnare" si ricava da tutto il denaro, non solo da quello mostrato.
  return RiepilogoBudget(
    mese: mese,
    voci: voci,
    daAssegnare: entrate - totaleAssegnato + sforamentiChiusi,
    entrateMese: entrateDelMese,
    assegnatoMese: assegnatoDelMese,
    sforamentoMesePrecedente: sforamentoPrecedente,
    rimastoMesePrecedente:
        entrate -
        entrateDelMese -
        (totaleAssegnato - assegnatoDelMese) +
        (sforamentiChiusi - sforamentoPrecedente),
  );
}
