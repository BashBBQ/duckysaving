// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/mese.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:drift/drift.dart';

/// Budget sintetico di [mesi] mesi da gennaio 2019: [nCategorie] categorie,
/// un'assegnazione per categoria e mese, [movimentiAlMese] movimenti al mese
/// (entrate, spese che a volte sforano, trasferimenti e un conto fuori
/// budget). Con [nascoste] le ultime categorie sono nascoste. I numeri sono
/// deterministici: stesso input, stessi dati.
Future<Mese> creaDatiSintetici(
  DatabaseDuckySaving db, {
  int mesi = 96,
  int nCategorie = 20,
  int movimentiAlMese = 200,
  int nascoste = 0,
}) async {
  final corrente = await db.creaConto('Corrente', TipoConto.corrente);
  final risparmi = await db.creaConto('Risparmi', TipoConto.deposito);
  final fuori = await db.creaConto(
    'Investimenti',
    TipoConto.deposito,
    fuoriBudget: true,
  );
  final gruppo = await db.creaGruppo('Spese');
  final categorie = <String>[];
  for (var i = 0; i < nCategorie; i++) {
    categorie.add(
      await db.creaCategoria(
        gruppo,
        'Categoria $i',
        ordine: i,
        sforamento: i % 3 == 0
            ? GestioneSforamento.categoria
            : GestioneSforamento.daAssegnare,
        obiettivo: i % 5 == 0
            ? Obiettivo(importo: 500000, scadenza: Mese(2026, 6))
            : null,
      ),
    );
  }
  for (var i = nCategorie - nascoste; i < nCategorie; i++) {
    await (db.update(db.categorie)..where((c) => c.id.equals(categorie[i])))
        .write(const CategorieCompanion(nascosta: Value(true)));
  }

  var seme = 12345;
  int casuale(int massimo) {
    seme = (seme * 1103515245 + 12345) & 0x7fffffff;
    return seme % massimo;
  }

  final primo = Mese(2019, 1);
  var mese = primo;
  var n = 0;
  await db.batch((b) {
    for (var m = 0; m < mesi; m++) {
      for (final c in categorie) {
        b.insert(
          db.assegnazioni,
          AssegnazioniCompanion.insert(
            categoriaId: c,
            mese: mese.chiave,
            importo: 5000 + casuale(20000),
          ),
        );
      }
      for (var i = 0; i < movimentiAlMese; i++) {
        final giorno = 1 + casuale(28);
        final tipo = casuale(20);
        final data = DateTime(mese.anno, mese.numero, giorno);
        String? categoria;
        var conto = corrente;
        var importo = -(100 + casuale(15000));
        var meseSuccessivo = false;
        String? trasferimento;
        if (tipo == 0) {
          importo = 200000 + casuale(100000);
          meseSuccessivo = casuale(2) == 0;
        } else if (tipo == 1) {
          trasferimento = 'tr${n++}';
          conto = casuale(2) == 0 ? risparmi : fuori;
          importo = 1000 + casuale(50000);
        } else {
          categoria = categorie[casuale(categorie.length)];
        }
        if (trasferimento != null) {
          for (final (cid, imp) in [(corrente, -importo), (conto, importo)]) {
            b.insert(
              db.transazioni,
              TransazioniCompanion.insert(
                id: 't${n++}',
                contoId: cid,
                data: data,
                importo: imp,
                trasferimentoId: Value(trasferimento),
              ),
            );
          }
        } else {
          b.insert(
            db.transazioni,
            TransazioniCompanion.insert(
              id: 't${n++}',
              contoId: conto,
              data: data,
              importo: importo,
              categoriaId: Value(categoria),
              meseSuccessivo: Value(meseSuccessivo),
            ),
          );
        }
      }
      mese = mese.successivo;
    }
  });
  return primo;
}
