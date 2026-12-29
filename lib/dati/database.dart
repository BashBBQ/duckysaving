// SPDX-License-Identifier: GPL-3.0-or-later
/// Database locale di DuckySaving, gestito con Drift su SQLite.
///
/// Gli id sono UUID testuali e non numeri progressivi: quando arriverà la
/// sincronizzazione, dispositivi diversi potranno creare righe senza
/// scontrarsi sugli id. Gli importi sono centesimi interi.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/saldo_banca.dart';
import '../core/andamento.dart';
import '../core/budget.dart';
import '../core/filtro_report.dart';
import '../core/mese.dart';
import '../core/movimenti_banca.dart';
import '../core/previsione.dart';
import '../core/report.dart';
import '../core/ricorrenza.dart';
import '../core/semaforo.dart';
import '../l10n/app_localizations.dart';
import '../l10n/contesto.dart';
import 'annulla.dart';
import 'giorno.dart';
import 'sincronizzazione.dart';

part 'database.g.dart';
part 'database_banche.dart';
part 'database_divise.dart';
part 'database_letture.dart';
part 'database_migrazioni.dart';
part 'database_ricorrenti.dart';
part 'database_scritture.dart';
part 'database_tabelle.dart';
part 'database_tipi.dart';

const _uuid = Uuid();

@DriftDatabase(
  tables: [
    Conti,
    GruppiCategorie,
    Categorie,
    Assegnazioni,
    Transazioni,
    PartiTransazione,
    Ricorrenze,
    ScadenzeInAttesa,
    CollegamentiBanca,
    RegoleBeneficiario,
    MovimentiDaAbbinare,
    StoricoBanca,
  ],
)
class DatabaseDuckySaving extends _$DatabaseDuckySaving {
  DatabaseDuckySaving(super.e);

  // Si apre attraverso ArchivioBudget (archivio_budget.dart): un file per
  // budget nella cartella dei dati dell'app.

  /// Registro per annullare le modifiche (`annulla.dart`).
  late final RegistroAnnulla annulla = RegistroAnnulla(this);

  @override
  int get schemaVersion => 22;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, da, a) async {
      // Drift chiama onUpgrade anche quando la versione del file è più alta
      // (e scrive `user_version` solo dopo che la migrazione è riuscita):
      // un errore qui lascia il file com'era.
      if (da > a) throw BudgetDaVersionePiuNuova(da, a);
      // Ogni passo si può rifare: una tabella creata in questa stessa
      // migrazione ha già le colonne nuove, e una migrazione interrotta a
      // metà ne ha aggiunte solo alcune.
      Future<void> aggiungi(TableInfo tabella, GeneratedColumn colonna) async {
        final c = await customSelect(
          'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
          variables: [
            Variable(tabella.actualTableName),
            Variable(colonna.name),
          ],
        ).get();
        if (c.isEmpty) await m.addColumn(tabella, colonna);
      }

      if (da < 2) {
        await aggiungi(transazioni, transazioni.saldoIniziale);
        // Prima della versione 2 il saldo iniziale si riconosceva solo dal
        // beneficiario che l'app gli dava.
        await (update(transazioni)..where(
              (t) =>
                  t.beneficiario.equals('Saldo iniziale') &
                  t.categoriaId.isNull() &
                  t.trasferimentoId.isNull(),
            ))
            .write(const TransazioniCompanion(saldoIniziale: Value(true)));
      }
      if (da < 3) {
        await aggiungi(categorie, categorie.spesaFissa);
        // Si parte dalle categorie del gruppo "Spese fisse", se c'è.
        final fisse = await (select(
          gruppiCategorie,
        )..where((g) => g.nome.equals('Spese fisse'))).get();
        for (final g in fisse) {
          await (update(categorie)..where((c) => c.gruppoId.equals(g.id)))
              .write(const CategorieCompanion(spesaFissa: Value(true)));
        }
      }
      if (da < 4) {
        await aggiungi(transazioni, transazioni.ricorrenzaId);
        await m.createTable(ricorrenze);
      }
      if (da < 5) await m.createTable(scadenzeInAttesa);
      if (da < 6) await aggiungi(conti, conti.fuoriBudget);
      // Prima della versione 7 le ricorrenti erano tutte da confermare e
      // restano così; quelle nuove sono automatiche se non si sceglie
      // altrimenti. Sotto la versione 4 la tabella è appena stata creata e
      // ha già la colonna.
      if (da >= 4 && da < 7) {
        await aggiungi(ricorrenze, ricorrenze.automatica);
        await update(ricorrenze)
            .write(const RicorrenzeCompanion(automatica: Value(false)));
      }
      if (da < 8) {
        await aggiungi(transazioni, transazioni.meseSuccessivo);
        await aggiungi(ricorrenze, ricorrenze.meseSuccessivo);
      }
      if (da < 9) {
        await aggiungi(conti, conti.chiusoIl);
      }
      if (da < 10) {
        await aggiungi(transazioni, transazioni.idEsterno);
        await m.createTable(collegamentiBanca);
        await m.createTable(regoleBeneficiario);
      }
      if (da < 11) await m.createTable(movimentiDaAbbinare);
      if (da >= 10 && da < 12) {
        await aggiungi(collegamentiBanca, collegamentiBanca.dataInizio);
        await aggiungi(collegamentiBanca, collegamentiBanca.inizioScelto);
      }
      // Lo storico legge i collegamenti, che devono avere già tutte le colonne.
      if (da >= 10 && da < 18) {
        await aggiungi(collegamentiBanca, collegamentiBanca.ordine);
      }
      if (da < 13) {
        await m.createTable(storicoBanca);
        await _ricostruisciStorico();
      }
      if (da >= 10 && da < 14) await _conciliaAbbinateBanca();
      if (da < 15) {
        await aggiungi(ricorrenze, ricorrenze.inPausa);
      }
      if (da < 16) {
        // Solo un'ottimizzazione: nessuna regola dipende dagli indici.
        for (final indice in [
          idxTransazioniData,
          idxTransazioniContoData,
          idxTransazioniCategoriaData,
          idxTransazioniTrasferimento,
          idxAssegnazioniMese,
        ]) {
          await customStatement(
            indice.createStatementsByDialect.values.first.replaceFirst(
              'CREATE INDEX',
              'CREATE INDEX IF NOT EXISTS',
            ),
          );
        }
      }
      if (da < 17) {
        await m.createTable(partiTransazione);
        for (final indice in [idxPartiTransazione, idxPartiCategoria]) {
          await customStatement(
            indice.createStatementsByDialect.values.first.replaceFirst(
              'CREATE INDEX',
              'CREATE INDEX IF NOT EXISTS',
            ),
          );
        }
        await RegistroSinc(this).rileggi(partiTransazione.actualTableName);
      }
      if (da >= 10 && da < 18) {
        // L'ordine dei collegamenti era per descrizione: si parte da lì.
        await aggiungi(collegamentiBanca, collegamentiBanca.ordine);
        final attuali = await (select(
          collegamentiBanca,
        )..orderBy([(c) => OrderingTerm(expression: c.descrizione)])).get();
        for (final (i, c) in attuali.indexed) {
          await (update(collegamentiBanca)..where((x) => x.id.equals(c.id)))
              .write(CollegamentiBancaCompanion(ordine: Value(i)));
        }
      }
      // Sotto la versione 4 la tabella è appena stata creata con la colonna.
      if (da >= 4 && da < 19) {
        await aggiungi(ricorrenze, ricorrenze.importoDaBanca);
      }
      if (da < 20) await _soloGiorni(da);
      if (da >= 10 && da < 21) {
        await aggiungi(collegamentiBanca, collegamentiBanca.saldi);
      }
      if (da >= 10 && da < 22) {
        await aggiungi(collegamentiBanca, collegamentiBanca.accantonati);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await annulla.prepara();
      // Dopo una migrazione i trigger della sincronizzazione devono coprire
      // le tabelle nuove anche se ora è spenta.
      if (details.hadUpgrade) await RegistroSinc(this).prepara();
    },
  );

  /// [_colonneGiorno] per la sincronizzazione (`_applicaUna`).
  static Map<String, List<String>> get colonneGiorno => _colonneGiorno;

  /// Mese in cui [t] conta per Budget e Report: quello della data, o il
  /// successivo per un'entrata "Da assegnare: mese prossimo".
  static Mese meseDelBudget(Transazione t) {
    final mese = Mese.di(t.data);
    return t.meseSuccessivo && t.categoriaId == null ? mese.successivo : mese;
  }

  /// Coppie unite al massimo in una volta, perché l'operazione resti
  /// annullabile (due righe del registro per coppia).
  static const maxCoppieUnite = RegistroAnnulla.maxRigheOperazione ~/ 2 - 10;
}
