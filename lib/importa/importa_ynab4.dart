// SPDX-License-Identifier: GPL-3.0-or-later
/// Scrittura nel database di un [PianoYnab4].
library;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/ricorrenza.dart';
import '../dati/database.dart';
import 'ynab4.dart';

/// Quanto è stato importato, per il messaggio finale.
typedef EsitoImportazione = ({
  int conti,
  int contiChiusi,
  int contiFuoriBudget,
  int categorie,
  int transazioni,
  int trasferimenti,
  int assegnazioni,
  int ricorrenti,
});

const _uuid = Uuid();

/// Tipo di conto ricavato dal nome: YNAB 4 non lo esporta.
TipoConto tipoDaNome(String nome) {
  final n = nome.toLowerCase();
  if (n.contains('contant') || n.contains('cash') || n.contains('portafogli')) {
    return TipoConto.contanti;
  }
  if (n.contains('carta di credito') || n.contains('credit card')) {
    return TipoConto.cartaDiCredito;
  }
  return TipoConto.corrente;
}

/// Sostituisce tutti i dati di [db] con quelli di [piano]: conti, gruppi,
/// categorie, transazioni, assegnazioni e ricorrenti. Le ricorrenti che
/// c'erano vengono tolte, perché fanno riferimento a conti e categorie che
/// non esistono più; al loro posto arrivano le transazioni programmate di
/// YNAB, se il piano le contiene.
///
/// I conti che in YNAB hanno solo un saldo iniziale a zero si creano chiusi,
/// così non affollano l'elenco.
Future<EsitoImportazione> importaYnab4(
  DatabaseDuckySaving db,
  PianoYnab4 piano,
) => db.transaction(() async {
  // Banche collegate e regole puntano a conti e categorie che spariscono.
  await db.delete(db.movimentiDaAbbinare).go();
  await db.delete(db.storicoBanca).go();
  await db.delete(db.collegamentiBanca).go();
  await db.delete(db.regoleBeneficiario).go();
  await db.delete(db.scadenzeInAttesa).go();
  await db.delete(db.ricorrenze).go();
  await db.delete(db.transazioni).go();
  await db.delete(db.assegnazioni).go();
  await db.delete(db.categorie).go();
  await db.delete(db.gruppiCategorie).go();
  await db.delete(db.conti).go();

  final idConti = <String, String>{};
  final idCategorie = <String, String>{};
  var transazioni = 0;

  await db.batch((b) {
    // Prima i conti nel budget, poi quelli fuori; dentro, l'ordine di YNAB.
    final conti = [
      ...piano.conti.where((c) => !c.fuoriBudget),
      ...piano.conti.where((c) => c.fuoriBudget),
    ];
    for (final (i, c) in conti.indexed) {
      final id = _uuid.v4();
      idConti[c.nome] = id;
      b.insert(
        db.conti,
        ContiCompanion.insert(
          id: id,
          nome: c.nome,
          tipo: tipoDaNome(c.nome),
          ordine: Value(i),
          fuoriBudget: Value(c.fuoriBudget),
          chiuso: Value(c.vuoto),
        ),
      );
    }

    var ordineCategoria = 0;
    for (final (i, g) in piano.gruppi.indexed) {
      final idGruppo = _uuid.v4();
      b.insert(
        db.gruppiCategorie,
        GruppiCategorieCompanion.insert(
          id: idGruppo,
          nome: g.nome,
          ordine: Value(i),
        ),
      );
      for (final c in g.categorie) {
        final id = _uuid.v4();
        idCategorie[c.chiave] = id;
        b.insert(
          db.categorie,
          CategorieCompanion.insert(
            id: id,
            gruppoId: idGruppo,
            nome: c.nome,
            ordine: Value(ordineCategoria++),
            nascosta: Value(c.nascosta),
            sforamento: Value(c.sforamento),
          ),
        );
      }
    }

    for (final m in piano.movimenti) {
      b.insert(
        db.transazioni,
        TransazioniCompanion.insert(
          id: _uuid.v4(),
          contoId: idConti[m.conto]!,
          data: m.data,
          importo: m.importo,
          beneficiario: Value(m.beneficiario),
          categoriaId: Value(idCategorie[m.categoria]),
          nota: Value(m.nota),
          riconciliata: Value(m.riconciliato),
          saldoIniziale: Value(m.saldoIniziale),
          meseSuccessivo: Value(m.meseSuccessivo && m.categoria == null),
        ),
      );
      transazioni++;
    }

    for (final t in piano.trasferimenti) {
      final id = _uuid.v4();
      for (final (conto, importo, categoria, riconciliata, meseSuccessivo) in [
        (t.da, -t.importo, t.categoriaDa, t.riconciliatoDa, t.meseSuccessivoDa),
        (t.a, t.importo, t.categoriaA, t.riconciliatoA, t.meseSuccessivoA),
      ]) {
        b.insert(
          db.transazioni,
          TransazioniCompanion.insert(
            id: _uuid.v4(),
            contoId: idConti[conto]!,
            data: t.data,
            importo: importo,
            categoriaId: Value(idCategorie[categoria]),
            nota: Value(t.nota),
            riconciliata: Value(riconciliata),
            trasferimentoId: Value(id),
            meseSuccessivo: Value(meseSuccessivo && categoria == null),
          ),
        );
      }
    }

    for (final r in piano.ricorrenze) {
      final trasferimento = r.tipo == TipoMovimento.trasferimento;
      b.insert(
        db.ricorrenze,
        RicorrenzeCompanion.insert(
          id: _uuid.v4(),
          tipo: r.tipo,
          importo: r.importo,
          contoId: idConti[r.conto]!,
          versoContoId: Value(trasferimento ? idConti[r.versoConto] : null),
          beneficiario: Value(r.beneficiario),
          categoriaId: Value(idCategorie[r.categoria]),
          nota: Value(r.nota),
          frequenza: r.frequenza,
          inizio: r.prossima,
          automatica: Value(r.automatica),
          meseSuccessivo: Value(r.meseSuccessivo && r.categoria == null),
        ),
      );
    }

    for (final a in piano.assegnazioni) {
      b.insert(
        db.assegnazioni,
        AssegnazioniCompanion.insert(
          categoriaId: idCategorie[a.categoria]!,
          mese: a.mese.chiave,
          importo: a.importo,
        ),
        mode: InsertMode.insertOrReplace,
      );
    }
  });

  return (
    conti: piano.conti.length,
    contiChiusi: piano.conti.where((c) => c.vuoto).length,
    contiFuoriBudget: piano.conti.where((c) => c.fuoriBudget).length,
    categorie: idCategorie.length,
    transazioni: transazioni,
    trasferimenti: piano.trasferimenti.length,
    assegnazioni: piano.assegnazioni.length,
    ricorrenti: piano.ricorrenze.length,
  );
});
