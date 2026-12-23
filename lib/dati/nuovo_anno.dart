// SPDX-License-Identifier: GPL-3.0-or-later
/// "Nuovo anno da questo budget": riempie un budget vuoto partendo da uno
/// esistente, senza le sue transazioni (`docs/DECISIONI.md`, voce 65).
library;

import 'package:drift/drift.dart';

import '../core/mese.dart';
import '../core/ricorrenza.dart';
import '../l10n/contesto.dart';
import 'archivio_budget.dart';
import 'database.dart';
import 'giorno.dart';

/// Nome proposto per il budget nuovo: l'anno in fondo al nome si aggiorna,
/// altrimenti si aggiunge.
String nomeNuovoAnno(String nome, int anno) {
  final base = nome.replaceFirst(RegExp(r'\s*(19|20)\d\d$'), '').trim();
  return base.isEmpty ? '$anno' : '$base $anno';
}

/// Crea nell'[archivio] il budget [nome] a partire da [voce], aperto in
/// [db], e lo chiude (vedi [preparaNuovoAnno]). Un budget protetto, di cui
/// serve la [chiave], resta protetto con la stessa password. Se la copia non
/// riesce il budget nuovo si toglie.
Future<VoceBudget> creaNuovoAnno({
  required ArchivioBudget archivio,
  required VoceBudget voce,
  required DatabaseDuckySaving db,
  List<int>? chiave,
  required String nome,
  required Mese partenza,
  required Mese? modello,
  bool riporta = true,
}) async {
  final protezione = archivio.protezione(voce);
  // Protetto, ma il file della protezione è illeggibile: la copia nascerebbe
  // in chiaro.
  if (protezione == null && (chiave != null || archivio.protetto(voce))) {
    throw StateError(lCorrente.errChiaveIllegibile);
  }
  if (protezione != null && chiave == null) {
    throw StateError('Serve la password di "${voce.nome}".');
  }
  final nuova = await archivio.crea(nome);
  try {
    if (protezione != null) archivio.salvaProtezione(nuova, protezione);
    final destinazione = await archivio.apriConChiave(
      nuova,
      protezione == null ? null : chiave,
    );
    try {
      await preparaNuovoAnno(
        da: db,
        a: destinazione,
        partenza: partenza,
        modello: modello,
        riporta: riporta,
      );
    } finally {
      await destinazione.close();
    }
  } catch (_) {
    await archivio.elimina(nuova);
    rethrow;
  }
  return nuova;
}

/// Copia da [da] ad [a] (vuoto) conti aperti, gruppi, categorie, obiettivi
/// ancora da raggiungere, ricorrenti e regole per beneficiario. Ogni conto
/// parte dal primo giorno di [partenza] con il saldo che ha il giorno prima.
/// Nel mese di partenza ogni categoria riceve quanto assegnato in [modello]
/// (nulla se `null`) e, con [riporta], anche il disponibile accumulato. [da]
/// non cambia.
///
/// Le righe tengono gli stessi id: i due budget sono database separati.
Future<void> preparaNuovoAnno({
  required DatabaseDuckySaving da,
  required DatabaseDuckySaving a,
  required Mese partenza,
  required Mese? modello,
  bool riporta = true,
}) async {
  final inizio = partenza.inizio;

  // Prima si legge tutto, poi si scrive: i due database non si mescolano
  // nella stessa transazione.
  final conti = await (da.select(da.conti)..where((c) => c.chiuso.not())).get();
  final idConti = {for (final c in conti) c.id};
  final somma = da.transazioni.importo.sum();
  final saldi = {
    for (final r
        in await (da.selectOnly(da.transazioni)
              ..addColumns([da.transazioni.contoId, somma])
              ..where(da.transazioni.data.primaDelGiorno(inizio))
              ..groupBy([da.transazioni.contoId]))
            .get())
      r.read(da.transazioni.contoId)!: r.read(somma) ?? 0,
  };
  final gruppi = await da.select(da.gruppiCategorie).get();
  final categorie = await da.select(da.categorie).get();
  final budget = (await da.budgetDeiMesi(partenza, 1, [
    [for (final c in categorie) c.id],
  ])).single.single;
  final assegnatoModello = {
    if (modello != null)
      for (final r in await (da.select(
        da.assegnazioni,
      )..where((x) => x.mese.equals(modello.chiave))).get())
        r.categoriaId: r.importo,
  };
  final ricorrenze = await da.select(da.ricorrenze).get();
  final regole = await da.select(da.regoleBeneficiario).get();

  await a.annulla.senzaRegistrare(
    () => a.transaction(() async {
      for (final c in conti) {
        await a.into(a.conti).insert(c);
        await a.impostaSaldoIniziale(c.id, saldi[c.id] ?? 0, inizio);
      }
      for (final g in gruppi) {
        await a.into(a.gruppiCategorie).insert(g);
      }
      for (final c in categorie) {
        final riportato = budget.voce(c.id)!.riportato;
        final obiettivo = c.obiettivoImporto;
        final scadenzaObiettivo = c.obiettivoScadenza;
        final concluso =
            obiettivo != null &&
            (riportato >= obiettivo ||
                (scadenzaObiettivo != null &&
                    scadenzaObiettivo < partenza.chiave));
        await a
            .into(a.categorie)
            .insert(
              concluso
                  ? c.copyWith(
                      obiettivoImporto: const Value(null),
                      obiettivoScadenza: const Value(null),
                    )
                  : c,
            );
        // In una categoria nascosta non si mette denaro nuovo.
        await a.assegna(
          c.id,
          partenza,
          (c.nascosta ? 0 : assegnatoModello[c.id] ?? 0) +
              (riporta ? riportato : 0),
        );
      }
      for (final r in ricorrenze) {
        if (!idConti.contains(r.contoId) ||
            (r.versoContoId != null && !idConti.contains(r.versoContoId))) {
          continue;
        }
        final prossima = _primaDa(r, inizio);
        if (prossima == null) continue;
        await a.into(a.ricorrenze).insert(r.copyWith(generate: prossima));
      }
      for (final r in regole) {
        await a.into(a.regoleBeneficiario).insert(r);
      }
    }),
  );
}

/// Numero della prima scadenza di [r] da [giorno] in poi, `null` se la serie
/// finisce prima.
int? _primaDa(Ricorrenza r, DateTime giorno) {
  var n = 0;
  while (true) {
    final data = prossimaScadenza(
      inizio: r.inizio,
      frequenza: r.frequenza,
      generate: n,
      fine: r.fine,
    );
    if (data == null) return null;
    if (!data.isBefore(giorno)) return n;
    n++;
  }
}
