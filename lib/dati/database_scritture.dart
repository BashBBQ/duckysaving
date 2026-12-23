// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Creazione e modifica di conti, categorie e transazioni.
extension ScrittureDatabase on DatabaseDuckySaving {
  Future<String> creaConto(
    String nome,
    TipoConto tipo, {
    int ordine = 0,
    bool fuoriBudget = false,
    bool chiuso = false,
  }) async {
    final id = _uuid.v4();
    await into(conti).insert(
      ContiCompanion.insert(
        id: id,
        nome: nome,
        tipo: tipo,
        ordine: Value(ordine),
        fuoriBudget: Value(fuoriBudget),
        chiuso: Value(chiuso),
      ),
    );
    return id;
  }

  Future<String> creaGruppo(String nome, {int ordine = 0}) async {
    final id = _uuid.v4();
    await into(gruppiCategorie).insert(
      GruppiCategorieCompanion.insert(
        id: id,
        nome: nome,
        ordine: Value(ordine),
      ),
    );
    return id;
  }

  Future<String> creaCategoria(
    String gruppoId,
    String nome, {
    int ordine = 0,
    Obiettivo? obiettivo,
    GestioneSforamento sforamento = GestioneSforamento.daAssegnare,
    bool spesaFissa = false,
  }) async {
    final id = _uuid.v4();
    await into(categorie).insert(
      CategorieCompanion.insert(
        id: id,
        gruppoId: gruppoId,
        nome: nome,
        ordine: Value(ordine),
        obiettivoImporto: Value(obiettivo?.importo),
        obiettivoScadenza: Value(obiettivo?.scadenza?.chiave),
        sforamento: Value(sforamento),
        spesaFissa: Value(spesaFissa),
      ),
    );
    return id;
  }

  /// Cambia il nome di una categoria (lo storico lo segue: punta all'id).
  Future<void> rinominaCategoria(String categoriaId, String nome) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(nome: Value(nome)),
      );

  /// Cambia il nome di un gruppo di categorie. Il nome non può essere vuoto.
  Future<void> rinominaGruppo(String gruppoId, String nome) async {
    final pulito = nome.trim();
    if (pulito.isEmpty) {
      throw OperazioneNonConsentita(MotivoRifiuto.gruppoSenzaNome);
    }
    await (update(gruppiCategorie)..where((g) => g.id.equals(gruppoId))).write(
      GruppiCategorieCompanion(nome: Value(pulito)),
    );
  }

  /// Quanti movimenti legano le categorie di [gruppoId]: transazioni,
  /// assegnazioni, ricorrenze e regole per beneficiario.
  Future<int> movimentiDelGruppo(String gruppoId) async {
    final ids = await _categorieDelGruppo(gruppoId);
    if (ids.isEmpty) return 0;
    return await transazioni
            .count(where: (x) => x.categoriaId.isIn(ids))
            .getSingle() +
        await assegnazioni
            .count(where: (x) => x.categoriaId.isIn(ids))
            .getSingle() +
        await ricorrenze
            .count(where: (x) => x.categoriaId.isIn(ids))
            .getSingle() +
        await regoleBeneficiario
            .count(where: (x) => x.categoriaId.isIn(ids))
            .getSingle() +
        await partiTransazione
            .count(where: (x) => x.categoriaId.isIn(ids))
            .getSingle();
  }

  Future<List<String>> _categorieDelGruppo(String gruppoId) async => [
    for (final c in await (select(
      categorie,
    )..where((c) => c.gruppoId.equals(gruppoId))).get())
      c.id,
  ];

  /// Elimina il gruppo [gruppoId] con le sue categorie. Transazioni,
  /// assegnazioni (sommate, mese per mese, a quelle già presenti),
  /// ricorrenze e regole per beneficiario passano a [destinazioneId], che
  /// deve essere una categoria di un altro gruppo. Se il gruppo non ha
  /// movimenti la destinazione non serve. Tutto in una sola transazione.
  Future<void> eliminaGruppo(
    String gruppoId, {
    String? destinazioneId,
  }) => transaction(() async {
    final ids = await _categorieDelGruppo(gruppoId);
    if (ids.isNotEmpty && destinazioneId != null) {
      final dest = await (select(
        categorie,
      )..where((c) => c.id.equals(destinazioneId))).getSingleOrNull();
      if (dest == null || dest.gruppoId == gruppoId) {
        throw OperazioneNonConsentita(MotivoRifiuto.destinazioneAltroGruppo);
      }
    }
    if (destinazioneId == null && await movimentiDelGruppo(gruppoId) > 0) {
      throw OperazioneNonConsentita(MotivoRifiuto.gruppoConMovimenti);
    }
    if (destinazioneId != null && ids.isNotEmpty) {
      await (update(transazioni)..where((x) => x.categoriaId.isIn(ids))).write(
        TransazioniCompanion(categoriaId: Value(destinazioneId)),
      );
      await (update(partiTransazione)..where((x) => x.categoriaId.isIn(ids)))
          .write(PartiTransazioneCompanion(categoriaId: Value(destinazioneId)));
      await (update(ricorrenze)..where((x) => x.categoriaId.isIn(ids))).write(
        RicorrenzeCompanion(categoriaId: Value(destinazioneId)),
      );
      await (update(
        regoleBeneficiario,
      )..where((x) => x.categoriaId.isIn(ids))).write(
        RegoleBeneficiarioCompanion(categoriaId: Value(destinazioneId)),
      );
      final righe = await (select(
        assegnazioni,
      )..where((x) => x.categoriaId.isIn(ids))).get();
      for (final r in righe) {
        final esistente =
            await (select(assegnazioni)..where(
                  (x) =>
                      x.categoriaId.equals(destinazioneId) &
                      x.mese.equals(r.mese),
                ))
                .getSingleOrNull();
        await (delete(assegnazioni)..where(
              (x) =>
                  x.categoriaId.equals(r.categoriaId) & x.mese.equals(r.mese),
            ))
            .go();
        await into(assegnazioni).insertOnConflictUpdate(
          AssegnazioniCompanion.insert(
            categoriaId: destinazioneId,
            mese: r.mese,
            importo: r.importo + (esistente?.importo ?? 0),
          ),
        );
      }
    }
    await (delete(categorie)..where((c) => c.gruppoId.equals(gruppoId))).go();
    await (delete(gruppiCategorie)..where((g) => g.id.equals(gruppoId))).go();
  });

  /// Nasconde [categoriaId] dal Budget e dalle scelte, o la ripristina.
  /// Transazioni, assegnazioni e importi restano dove sono. Per nasconderla
  /// non devono esserci ricorrenze che la usano.
  Future<void> impostaNascosta(
    String categoriaId,
    bool nascosta, {
    DateTime? oggi,
  }) async {
    if (nascosta) {
      final attive = (await ricorrentiAttive(categoriaId, oggi: oggi)).length;
      // Quelle in pausa o concluse non impediscono di nasconderla.
      if (attive > 0) throw CategoriaConRicorrenti(attive);
    }
    await (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
      CategorieCompanion(nascosta: Value(nascosta)),
    );
  }

  /// Ricorrenti di [categoriaId] che preparano ancora delle scadenze: né in
  /// pausa né concluse.
  Future<List<Ricorrenza>> ricorrentiAttive(
    String categoriaId, {
    DateTime? oggi,
  }) async => [
    for (final r in await (select(
      ricorrenze,
    )..where((r) => r.categoriaId.equals(categoriaId))).get())
      if (!r.inPausa &&
          prossimaScadenza(
                inizio: r.inizio,
                frequenza: r.frequenza,
                generate: r.generate,
                fine: r.fine,
              ) !=
              null)
        r,
  ];

  /// Categorie nascoste con il loro gruppo, nell'ordine del Budget.
  Future<List<(GruppoCategorie, Categoria)>> categorieNascoste() =>
      categorieOrdinate(nascoste: true);

  /// Chiude un conto: sparisce dalla barra e dalle scelte, lo storico resta.
  /// Il saldo deve essere zero; altrimenti [trasferisciA] indica il conto
  /// aperto che riceve il saldo (con un trasferimento alla data [data]).
  /// Non si chiude un conto usato da ricorrenze o collegato a una banca.
  Future<void> chiudiConto(
    String contoId, {
    String? trasferisciA,
    DateTime? data,
  }) => transaction(() async {
    final saldo = (await saldiConti()).firstWhere(
      (s) => s.conto.id == contoId,
      orElse: () => throw OperazioneNonConsentita(MotivoRifiuto.contoGiaChiuso),
    );
    final usi =
        await (select(ricorrenze)..where(
              (r) => r.contoId.equals(contoId) | r.versoContoId.equals(contoId),
            ))
            .get();
    if (usi.isNotEmpty) {
      throw OperazioneNonConsentita(
        MotivoRifiuto.contoConRicorrenti,
        usi.length,
      );
    }
    final banca = await _bancaDelConto(contoId);
    if (banca != null) {
      throw OperazioneNonConsentita(MotivoRifiuto.contoCollegatoABanca, banca);
    }
    if (saldo.saldo != 0) {
      if (trasferisciA == null || trasferisciA == contoId) {
        throw OperazioneNonConsentita(MotivoRifiuto.saldoNonZero);
      }
      final destinazione = await (select(
        conti,
      )..where((c) => c.id.equals(trasferisciA))).getSingleOrNull();
      if (destinazione == null || destinazione.chiuso) {
        throw OperazioneNonConsentita(MotivoRifiuto.destinazioneChiusa);
      }
      final giorno = data ?? DateTime.now();
      if (saldo.saldo > 0) {
        await aggiungiTrasferimento(
          daContoId: contoId,
          aContoId: trasferisciA,
          data: giorno,
          importo: saldo.saldo,
          nota: lCorrente.notaChiusuraConto,
        );
      } else {
        await aggiungiTrasferimento(
          daContoId: trasferisciA,
          aContoId: contoId,
          data: giorno,
          importo: -saldo.saldo,
          nota: lCorrente.notaChiusuraConto,
        );
      }
    }
    await (update(conti)..where((c) => c.id.equals(contoId))).write(
      ContiCompanion(
        chiuso: const Value(true),
        chiusoIl: Value(DateTime.now()),
      ),
    );
  });

  /// Riapre un conto chiuso: torna in fondo all'elenco dei conti.
  Future<void> riapriConto(String contoId) => transaction(() async {
    final ultimo =
        await (select(conti)
              ..orderBy([(c) => OrderingTerm.desc(c.ordine)])
              ..limit(1))
            .getSingle();
    await (update(conti)..where((c) => c.id.equals(contoId))).write(
      ContiCompanion(
        chiuso: const Value(false),
        chiusoIl: const Value(null),
        ordine: Value(ultimo.ordine + 1),
      ),
    );
  });

  /// Segna [categoriaId] come spesa fissa, o la toglie.
  Future<void> impostaSpesaFissa(String categoriaId, bool valore) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(spesaFissa: Value(valore)),
      );

  /// Sceglie come trattare a fine mese lo sforamento di [categoriaId].
  /// Vale per tutti i mesi, anche quelli già passati.
  Future<void> impostaSforamento(
    String categoriaId,
    GestioneSforamento sforamento,
  ) => (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
    CategorieCompanion(sforamento: Value(sforamento)),
  );

  /// Quanto è assegnato a [categoriaId] in [mese], letto adesso.
  Future<int> assegnatoDi(String categoriaId, Mese mese) async {
    final riga =
        await (select(assegnazioni)..where(
              (a) =>
                  a.categoriaId.equals(categoriaId) &
                  a.mese.equals(mese.chiave),
            ))
            .getSingleOrNull();
    return riga?.importo ?? 0;
  }

  /// Imposta quanto è assegnato a [categoriaId] in [mese], sostituendo il
  /// valore precedente. Assegnare zero toglie la riga.
  Future<void> assegna(String categoriaId, Mese mese, int importo) async {
    if (importo == 0) {
      await (delete(assegnazioni)..where(
            (a) =>
                a.categoriaId.equals(categoriaId) & a.mese.equals(mese.chiave),
          ))
          .go();
      return;
    }
    await into(assegnazioni).insertOnConflictUpdate(
      AssegnazioniCompanion.insert(
        categoriaId: categoriaId,
        mese: mese.chiave,
        importo: importo,
      ),
    );
  }

  /// «Copri eccesso»: toglie in [mese] da ogni categoria di [prelievi] il
  /// suo importo (positivo, in centesimi) dall'assegnato. Con [destinazione]
  /// la somma passa a quella categoria (copre uno sforamento); senza, torna
  /// in «Da assegnare» (copre un assegnato in eccesso). Una sola operazione,
  /// annullabile.
  Future<void> copriEccesso(
    Mese mese,
    Map<String, int> prelievi, {
    String? destinazione,
  }) => transaction(() async {
    var totale = 0;
    for (final MapEntry(key: id, value: q) in prelievi.entries) {
      if (q <= 0 || id == destinazione) continue;
      await assegna(id, mese, await assegnatoDi(id, mese) - q);
      totale += q;
    }
    if (destinazione != null && totale > 0) {
      await assegna(
        destinazione,
        mese,
        await assegnatoDi(destinazione, mese) + totale,
      );
    }
  });

  /// Cambia nome e tipo di un conto e, se indicato, se è fuori budget.
  Future<void> aggiornaConto(
    String contoId,
    String nome,
    TipoConto tipo, {
    bool? fuoriBudget,
  }) => (update(conti)..where((c) => c.id.equals(contoId))).write(
    ContiCompanion(
      nome: Value(nome),
      tipo: Value(tipo),
      fuoriBudget: Value.absentIfNull(fuoriBudget),
    ),
  );

  /// La transazione "Saldo iniziale" del conto, se c'è (la più vecchia).
  Future<Transazione?> saldoInizialeConto(String contoId) async {
    final righe =
        await (select(transazioni)
              ..where((t) => t.contoId.equals(contoId) & t.saldoIniziale)
              ..orderBy([(t) => OrderingTerm(expression: t.data)])
              ..limit(1))
            .get();
    return righe.isEmpty ? null : righe.first;
  }

  /// Imposta il saldo iniziale del conto alla data indicata: corregge la
  /// transazione "Saldo iniziale" se esiste, altrimenti la crea; con importo
  /// zero la toglie. Come ogni entrata senza categoria, il saldo iniziale va
  /// in "Da assegnare" del mese di [data] (se negativo, lo riduce).
  Future<void> impostaSaldoIniziale(
    String contoId,
    int importo,
    DateTime data,
  ) => transaction(() async {
    final attuale = await saldoInizialeConto(contoId);
    if (attuale == null) {
      if (importo == 0) return;
      await aggiungiTransazione(
        contoId: contoId,
        data: data,
        importo: importo,
        beneficiario: 'Saldo iniziale',
        riconciliata: true,
        saldoIniziale: true,
      );
    } else if (importo == 0) {
      await (delete(transazioni)..where((t) => t.id.equals(attuale.id))).go();
    } else {
      await (update(transazioni)..where((t) => t.id.equals(attuale.id))).write(
        TransazioniCompanion(
          importo: Value(importo),
          data: Value(_soloGiorno(data)),
        ),
      );
    }
  });

  /// Registra un'entrata o un'uscita su un conto. Senza [categoriaId]
  /// l'importo va (o viene tolto) da "Da assegnare", nel mese della [data]
  /// oppure, con [meseSuccessivo], in quello dopo. Con [parti] la transazione
  /// è divisa tra più categorie (vedi [impostaParti]).
  Future<String> aggiungiTransazione({
    required String contoId,
    required DateTime data,
    required int importo,
    String? categoriaId,
    String? beneficiario,
    String? nota,
    bool riconciliata = false,
    bool saldoIniziale = false,
    String? ricorrenzaId,
    bool meseSuccessivo = false,
    String? seme,
    List<NuovaParte> parti = const [],
  }) => transaction(() async {
    if (parti.isNotEmpty && categoriaId != null) {
      throw ArgumentError('Una transazione divisa non ha una categoria sua');
    }
    final id = seme == null ? _uuid.v4() : _idDa(seme);
    await into(transazioni).insert(
      TransazioniCompanion.insert(
        id: id,
        contoId: contoId,
        data: _soloGiorno(data),
        importo: importo,
        categoriaId: Value(categoriaId),
        beneficiario: Value(beneficiario),
        nota: Value(nota),
        riconciliata: Value(riconciliata),
        saldoIniziale: Value(saldoIniziale),
        ricorrenzaId: Value(ricorrenzaId),
        meseSuccessivo: Value(
          meseSuccessivo && categoriaId == null && !saldoIniziale,
        ),
      ),
    );
    if (parti.isNotEmpty) await impostaParti(id, parti);
    return id;
  });
}
