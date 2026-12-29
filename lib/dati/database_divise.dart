// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Transazioni divise tra più categorie, assegnazioni e modifiche.
extension DiviseDatabase on DatabaseDuckySaving {
  /// Le parti di una transazione divisa, nell'ordine in cui sono state
  /// scritte; vuoto se non è divisa.
  Future<List<ParteTransazione>> partiDi(String transazioneId) =>
      (select(partiTransazione)
            ..where((p) => p.transazioneId.equals(transazioneId))
            ..orderBy([
              (p) => OrderingTerm(
                expression: const CustomExpression<int>('rowid'),
              ),
            ]))
          .get();

  /// Divide la transazione in [parti] (vedi [erroreParti]), che sostituiscono
  /// la sua categoria. Con un elenco vuoto torna intera, nella categoria
  /// [categoriaId]. Non si dividono trasferimenti, saldi iniziali e
  /// transazioni dei conti fuori budget.
  Future<void> impostaParti(
    String transazioneId,
    List<NuovaParte> parti, {
    String? categoriaId,
  }) => transaction(() async {
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    if (parti.isNotEmpty) {
      if (t.trasferimentoId != null || t.saldoIniziale) {
        throw OperazioneNonConsentita(MotivoRifiuto.trasferimentiNonSiDividono);
      }
      await _controllaDivisione(t.contoId, t.importo, parti);
    }
    await _scriviParti(transazioneId, parti);
    await (update(transazioni)..where((x) => x.id.equals(transazioneId))).write(
      TransazioniCompanion(
        categoriaId: Value(parti.isEmpty ? categoriaId : null),
        meseSuccessivo: parti.isEmpty && categoriaId == null
            ? const Value.absent()
            : const Value(false),
      ),
    );
  });

  Future<void> _controllaDivisione(
    String contoId,
    int importo,
    List<NuovaParte> parti,
  ) async {
    final errore = erroreParti(importo, parti);
    if (errore != null) throw OperazioneNonConsentita.parti(errore);
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingle();
    if (conto.fuoriBudget) {
      throw OperazioneNonConsentita(
        MotivoRifiuto.contoFuoriBudgetSenzaCategorie,
      );
    }
  }

  /// Riusa le righe già presenti, così con la sincronizzazione le modifiche
  /// si uniscono campo per campo.
  Future<void> _scriviParti(
    String transazioneId,
    List<NuovaParte> parti,
  ) async {
    final vecchie = await partiDi(transazioneId);
    for (final (i, p) in parti.indexed) {
      final riga = PartiTransazioneCompanion(
        transazioneId: Value(transazioneId),
        categoriaId: Value(p.categoriaId),
        importo: Value(p.importo),
        nota: Value(p.nota),
      );
      if (i < vecchie.length) {
        await (update(
          partiTransazione,
        )..where((x) => x.id.equals(vecchie[i].id))).write(riga);
      } else {
        await into(partiTransazione)
            .insert(riga.copyWith(id: Value(_uuid.v4())));
      }
    }
    for (final v in vecchie.skip(parti.length)) {
      await (delete(partiTransazione)..where((x) => x.id.equals(v.id))).go();
    }
  }

  /// Le parti di tutte le transazioni divise, per id della transazione.
  Future<Map<String, List<ParteTransazione>>> _tutteLeParti() async {
    final perTransazione = <String, List<ParteTransazione>>{};
    final righe =
        await (select(partiTransazione)..orderBy([
              (p) => OrderingTerm(
                expression: const CustomExpression<int>('rowid'),
              ),
            ]))
            .get();
    for (final p in righe) {
      perTransazione.putIfAbsent(p.transazioneId, () => []).add(p);
    }
    return perTransazione;
  }

  /// Gli importi per categoria di [righe]: ogni transazione com'è, oppure, se
  /// è divisa, una riga per parte con la sua categoria e il suo importo. Sono
  /// righe di calcolo, con id ripetuti: non si salvano. Budget e Report
  /// leggono le categorie solo da qui.
  Future<List<Transazione>> importiPerCategoria(
    Iterable<Transazione> righe,
  ) async {
    final parti = await _tutteLeParti();
    return [for (final t in righe) ..._espandi(t, _partiValide(t, parti))];
  }

  /// "Divisa: …" con i nomi delle categorie, per ogni transazione divisa.
  Future<Map<String, String>> nomiDivise() async {
    final nomi = {for (final c in await select(categorie).get()) c.id: c.nome};
    return {
      for (final MapEntry(:key, :value) in (await _tutteLeParti()).entries)
        key: _nomeDivisa(value, nomi),
    };
  }

  /// Vero se la transazione ha una parte in una delle categorie [ids].
  Expression<bool> _conParteIn($TransazioniTable t, Iterable<String> ids) =>
      t.id.isInQuery(
        selectOnly(partiTransazione)
          ..addColumns([partiTransazione.transazioneId])
          ..where(partiTransazione.categoriaId.isIn(ids)),
      );

  /// Vero se la transazione non ha parti.
  Expression<bool> _intera($TransazioniTable t) => t.id.isNotInQuery(
    selectOnly(partiTransazione)..addColumns([partiTransazione.transazioneId]),
  );

  /// Sposta [importo] (positivo, o zero per un promemoria) da un conto
  /// all'altro. Crea due righe, una
  /// per conto, legate dallo stesso id di trasferimento, che viene restituito.
  Future<String> aggiungiTrasferimento({
    required String daContoId,
    required String aContoId,
    required DateTime data,
    required int importo,
    String? nota,
    String? ricorrenzaId,
    String? categoriaId,
    bool meseSuccessivo = false,
    String? seme,
  }) async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    if (daContoId == aContoId) {
      throw ArgumentError('Un trasferimento richiede due conti diversi');
    }
    final trasferimentoId = seme == null ? _uuid.v4() : _idDa(seme);
    await transaction(() async {
      final (:categoriaPer, :meseSuccessivoPer) = await _metaTrasferimento(
        daContoId,
        aContoId,
        categoriaId,
        meseSuccessivo,
      );
      for (final (conto, segno) in [(daContoId, -1), (aContoId, 1)]) {
        await into(transazioni).insert(
          TransazioniCompanion.insert(
            id: seme == null ? _uuid.v4() : _idDa('$seme/$segno'),
            contoId: conto,
            data: _soloGiorno(data),
            importo: segno * importo,
            categoriaId: Value(categoriaPer(conto)),
            nota: Value(nota),
            trasferimentoId: Value(trasferimentoId),
            ricorrenzaId: Value(ricorrenzaId),
            meseSuccessivo: Value(meseSuccessivoPer(conto)),
          ),
        );
      }
    });
    return trasferimentoId;
  }

  /// La categoria (o il mese successivo) di un trasferimento conta solo tra
  /// un conto nel budget e uno fuori: va sulla metà nel budget, dove è
  /// un'uscita o un'entrata vera.
  Future<
    ({
      String? Function(String conto) categoriaPer,
      bool Function(String conto) meseSuccessivoPer,
    })
  >
  _metaTrasferimento(
    String daContoId,
    String aContoId,
    String? categoriaId,
    bool meseSuccessivo,
  ) async {
    String? Function(String conto) categoriaPer = (_) => null;
    bool Function(String conto) meseSuccessivoPer = (_) => false;
    if (categoriaId != null || meseSuccessivo) {
      final fuori = {
        for (final c in await (select(
          conti,
        )..where((c) => c.id.isIn([daContoId, aContoId]))).get())
          c.id: c.fuoriBudget,
      };
      if (fuori[daContoId] != fuori[aContoId]) {
        categoriaPer = (conto) => fuori[conto] == false ? categoriaId : null;
        meseSuccessivoPer = (conto) =>
            meseSuccessivo && categoriaId == null && fuori[conto] == false;
      }
    }
    return (categoriaPer: categoriaPer, meseSuccessivoPer: meseSuccessivoPer);
  }

  Future<void> segnaRiconciliata(String transazioneId, {bool valore = true}) =>
      (update(transazioni)..where((t) => t.id.equals(transazioneId))).write(
        TransazioniCompanion(riconciliata: Value(valore)),
      );

  /// Imposta l'obiettivo di una categoria; `null` lo toglie.
  Future<void> impostaObiettivo(String categoriaId, Obiettivo? obiettivo) =>
      (update(categorie)..where((c) => c.id.equals(categoriaId))).write(
        CategorieCompanion(
          obiettivoImporto: Value(obiettivo?.importo),
          obiettivoScadenza: Value(obiettivo?.scadenza?.chiave),
        ),
      );

  /// Riordina le categorie: [ordine] elenca tutte le categorie, ciascuna
  /// con il gruppo a cui appartiene, nell'ordine voluto. Così una categoria
  /// trascinata sotto un altro gruppo cambia anche gruppo.
  Future<void> riordinaCategorie(
    List<({String categoriaId, String gruppoId})> ordine,
  ) => transaction(() async {
    for (final (i, voce) in ordine.indexed) {
      await (update(
        categorie,
      )..where((c) => c.id.equals(voce.categoriaId))).write(
        CategorieCompanion(gruppoId: Value(voce.gruppoId), ordine: Value(i)),
      );
    }
  });

  /// Riordina i conti: [ids] elenca gli id nell'ordine voluto (prima i
  /// conti nel budget, poi quelli fuori budget, come nella barra laterale).
  Future<void> riordinaConti(List<String> ids) => transaction(() async {
    for (final (i, id) in ids.indexed) {
      await (update(
        conti,
      )..where((c) => c.id.equals(id))).write(ContiCompanion(ordine: Value(i)));
    }
  });

  /// Riordina i gruppi di categorie: [ordine] elenca gli id dei gruppi
  /// nell'ordine voluto.
  Future<void> riordinaGruppi(List<String> ordine) => transaction(() async {
    for (final (i, id) in ordine.indexed) {
      await (update(gruppiCategorie)..where((g) => g.id.equals(id))).write(
        GruppiCategorieCompanion(ordine: Value(i)),
      );
    }
  });

  /// Assegna in [mese] a ognuna delle [categorieId] l'importo indicato da
  /// [riferimento] (mese precedente o media dei tre mesi precedenti),
  /// sostituendo quanto già assegnato.
  Future<void> assegnaDaStorico(
    Iterable<String> categorieId,
    Mese mese,
    RiferimentoAssegnazione riferimento,
  ) async {
    await assegnaImporti(
      await proposteDaStorico(categorieId, mese, riferimento),
      mese,
    );
  }

  /// Sostituisce l'assegnato di [mese] con gli [importi] per categoria, in
  /// una sola operazione.
  Future<void> assegnaImporti(Map<String, int> importi, Mese mese) =>
      transaction(() async {
        for (final MapEntry(key: id, value: importo) in importi.entries) {
          await assegna(id, mese, importo);
        }
      });

  /// Importi che [assegnaDaStorico] assegnerebbe, per categoria.
  Future<Map<String, int>> proposteDaStorico(
    Iterable<String> categorieId,
    Mese mese,
    RiferimentoAssegnazione riferimento,
  ) async {
    final ids = categorieId.toList();
    final primo = mese.precedente.precedente.precedente;
    final righe =
        await (select(assegnazioni)..where(
              (a) =>
                  a.categoriaId.isIn(ids) &
                  a.mese.isBetweenValues(primo.chiave, mese.precedente.chiave),
            ))
            .get();
    final storico = {for (final id in ids) id: <Mese, int>{}};
    for (final r in righe) {
      storico[r.categoriaId]![Mese.daChiave(r.mese)] = r.importo;
    }
    return {
      for (final id in ids)
        id: importoDaStorico(storico[id]!, mese, riferimento),
    };
  }

  /// Cosa cambierebbe "Riempi il budget" in [mese] per le [categorieId]:
  /// solo le categorie il cui assegnato diventa diverso.
  ///
  /// La spesa di una categoria è quella netta del mese (i rimborsi oltre la
  /// spesa contano zero), senza trasferimenti tra conti del budget. Le
  /// ricorrenti contano come in [elencoSpesePreviste] (uscite e trasferimenti
  /// verso conti fuori budget, con categoria); quelle a importo variabile
  /// (zero) non contano.
  Future<List<({String categoriaId, int attuale, int nuovo})>>
  anteprimaRiempimento(
    Iterable<String> categorieId,
    Mese mese,
    RiempimentoBudget tipo,
  ) async {
    final ids = categorieId.toList();
    final attuali = {for (final id in ids) id: 0};
    for (final a
        in await (select(assegnazioni)..where(
              (a) => a.categoriaId.isIn(ids) & a.mese.equals(mese.chiave),
            ))
            .get()) {
      attuali[a.categoriaId] = a.importo;
    }
    final Map<String, int> nuovi;
    switch (tipo) {
      case RiempimentoBudget.assegnatoMesePrecedente:
        nuovi = await proposteDaStorico(
          ids,
          mese,
          RiferimentoAssegnazione.mesePrecedente,
        );
      case RiempimentoBudget.spesaMesePrecedente:
      case RiempimentoBudget.mediaSpesaTreMesi:
      case RiempimentoBudget.mediaSpesaAnno:
        final mesi = switch (tipo) {
          RiempimentoBudget.spesaMesePrecedente => 1,
          RiempimentoBudget.mediaSpesaTreMesi => 3,
          _ => 12,
        };
        final spesa = await _spesaPerCategoria(ids, mese, mesi);
        nuovi = {for (final id in ids) id: mediaSpesa(spesa[id]!, mese, mesi)};
      case RiempimentoBudget.ricorrenti:
        nuovi = {for (final id in ids) id: 0};
        final fuori = {
          for (final c in await select(conti).get())
            if (c.fuoriBudget) c.id,
        };
        for (final r in await select(ricorrenze).get()) {
          final id = r.categoriaId;
          if (r.inPausa ||
              !ricorrenzaContaComeSpesa(r, fuori) ||
              !nuovi.containsKey(id)) {
            continue;
          }
          final quante = scadenzeNelPeriodo(
            inizio: r.inizio,
            frequenza: r.frequenza,
            da: mese.inizio,
            a: DateTime(mese.fine.year, mese.fine.month, 0),
            fine: r.fine,
          ).length;
          nuovi[id!] = nuovi[id]! + quante * r.importo;
        }
      case RiempimentoBudget.disponibileZero:
        final riepilogo = await budgetDelMese(mese);
        nuovi = {
          for (final id in ids)
            id: switch (riepilogo.voce(id)) {
              final v? => v.assegnato - v.disponibile,
              null => attuali[id]!,
            },
        };
      case RiempimentoBudget.azzera:
        nuovi = {for (final id in ids) id: 0};
    }
    return [
      for (final id in ids)
        if (nuovi[id] != attuali[id])
          (categoriaId: id, attuale: attuali[id]!, nuovo: nuovi[id]!),
    ];
  }

  /// Applica [anteprimaRiempimento]: sostituisce l'assegnato di [mese] delle
  /// categorie che cambiano, in una sola operazione.
  Future<void> riempiBudget(
    Iterable<String> categorieId,
    Mese mese,
    RiempimentoBudget tipo,
  ) async {
    final cambi = await anteprimaRiempimento(categorieId, mese, tipo);
    await transaction(() async {
      for (final c in cambi) {
        await assegna(c.categoriaId, mese, c.nuovo);
      }
    });
  }

  /// Spesa netta (positiva) per categoria nei [mesi] mesi prima di [mese].
  Future<Map<String, Map<Mese, int>>> _spesaPerCategoria(
    List<String> ids,
    Mese mese,
    int mesi,
  ) async {
    var primo = mese;
    for (var i = 0; i < mesi; i++) {
      primo = primo.precedente;
    }
    final movimenti =
        await (select(transazioni)..where(
              (t) =>
                  (t.categoriaId.isIn(ids) | _conParteIn(t, ids)) &
                  t.data.dalGiorno(primo.inizio) &
                  t.data.primaDelGiorno(mese.inizio),
            ))
            .get();
    final regole = await _regoleBudget();
    final netto = {for (final id in ids) id: <Mese, int>{}};
    for (final t in await importiPerCategoria(movimenti)) {
      final m = regole.movimento(t);
      final perMese = netto[t.categoriaId];
      if (perMese == null || m == null || m.trasferimento) continue;
      perMese[m.mese] = (perMese[m.mese] ?? 0) + m.importo;
    }
    return {
      for (final MapEntry(:key, :value) in netto.entries)
        key: {
          for (final MapEntry(key: m, value: v) in value.entries)
            m: v < 0 ? -v : 0,
        },
    };
  }

  /// Segna come riconciliate tutte le transazioni del conto.
  Future<void> riconciliaConto(String contoId) =>
      (update(transazioni)..where((t) => t.contoId.equals(contoId))).write(
        const TransazioniCompanion(riconciliata: Value(true)),
      );

  /// Le due righe di un trasferimento: prima quella del conto di partenza
  /// (importo negativo, o la prima a zero), poi quella di arrivo.
  Future<(Transazione, Transazione)> righeTrasferimento(
    String trasferimentoId,
  ) async {
    final righe =
        await (select(transazioni)
              ..where((t) => t.trasferimentoId.equals(trasferimentoId))
              ..orderBy([(t) => OrderingTerm(expression: t.importo)]))
            .get();
    return (righe.first, righe.last);
  }

  /// Modifica una transazione, o un trasferimento su entrambi i conti, con i
  /// dati del modulo: si può cambiare anche il tipo. [importo] è positivo, o
  /// zero per un promemoria. Restano lo stato "riconciliata" sui conti che
  /// non cambiano e il legame con la ricorrenza. Il saldo iniziale si cambia
  /// da "Modifica conto". [meseSuccessivo] vale per un'entrata senza
  /// categoria.
  ///
  /// Per le transazioni divise: [parti] le sostituisce (vuoto la riunisce);
  /// senza [parti] e senza [categoriaId] la divisione resta com'è, e allora
  /// l'importo non può cambiare. Dandole una categoria o facendone un
  /// trasferimento la divisione si toglie.
  Future<void> modificaTransazione(
    String transazioneId, {
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required DateTime data,
    bool meseSuccessivo = false,
    List<NuovaParte>? parti,
  }) => transaction(() async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    if (t.saldoIniziale) {
      throw StateError('Il saldo iniziale si cambia da "Modifica conto"');
    }
    final vecchie = t.trasferimentoId == null
        ? [t]
        : await (select(
            transazioni,
          )..where((x) => x.trasferimentoId.equals(t.trasferimentoId!))).get();
    final firmato = tipo == TipoMovimento.uscita ? -importo : importo;
    final prima = await partiDi(transazioneId);
    final bool divisa;
    if (tipo == TipoMovimento.trasferimento) {
      if (parti != null && parti.isNotEmpty) {
        throw OperazioneNonConsentita(MotivoRifiuto.trasferimentoNonSiDivide);
      }
      divisa = false;
    } else if (parti != null && parti.isNotEmpty) {
      if (categoriaId != null) {
        throw ArgumentError('Una transazione divisa non ha una categoria sua');
      }
      await _controllaDivisione(contoId, firmato, parti);
      divisa = true;
    } else {
      divisa = parti == null && categoriaId == null && prima.isNotEmpty;
      if (divisa && firmato != t.importo) {
        throw OperazioneNonConsentita(MotivoRifiuto.divisaCambiaLeParti);
      }
    }
    // La divisione che resta non può finire su un conto fuori budget.
    if (divisa && parti == null) {
      await _controllaDivisione(contoId, firmato, [
        for (final p in prima)
          NuovaParte(categoriaId: p.categoriaId ?? '', importo: p.importo),
      ]);
    }
    if (!divisa) {
      await _scriviParti(transazioneId, const []);
    } else if (parti != null) {
      await _scriviParti(transazioneId, parti);
    }
    final riconciliate = {
      for (final v in vecchie)
        if (v.riconciliata) v.contoId,
    };
    // Il modulo non mostra la categoria di un trasferimento (serve solo verso
    // un conto fuori budget): resta quella che aveva.
    final categoriaTrasferimento = vecchie
        .map((v) => v.categoriaId)
        .nonNulls
        .firstOrNull;
    final meseSuccessivoTrasferimento = vecchie.any((v) => v.meseSuccessivo);
    // Le righe si cambiano sul posto, tenendo i loro id: così, con la
    // sincronizzazione, due modifiche fatte su dispositivi diversi si
    // uniscono campo per campo invece di lasciare due transazioni.
    final giorno = _soloGiorno(data);
    final List<TransazioniCompanion> nuove;
    if (tipo == TipoMovimento.trasferimento) {
      if (versoContoId == null || versoContoId == contoId) {
        throw ArgumentError('Un trasferimento richiede due conti diversi');
      }
      final trasferimentoId = t.trasferimentoId ?? _uuid.v4();
      final (:categoriaPer, :meseSuccessivoPer) = await _metaTrasferimento(
        contoId,
        versoContoId,
        categoriaTrasferimento,
        meseSuccessivoTrasferimento,
      );
      nuove = [
        for (final (conto, segno) in [(contoId, -1), (versoContoId, 1)])
          TransazioniCompanion(
            contoId: Value(conto),
            data: Value(giorno),
            importo: Value(segno * importo),
            categoriaId: Value(categoriaPer(conto)),
            beneficiario: const Value(null),
            nota: Value(nota),
            riconciliata: Value(riconciliate.contains(conto)),
            trasferimentoId: Value(trasferimentoId),
            ricorrenzaId: Value(t.ricorrenzaId),
            meseSuccessivo: Value(meseSuccessivoPer(conto)),
          ),
      ];
    } else {
      nuove = [
        TransazioniCompanion(
          contoId: Value(contoId),
          data: Value(giorno),
          importo: Value(tipo == TipoMovimento.uscita ? -importo : importo),
          categoriaId: Value(categoriaId),
          beneficiario: Value(beneficiario),
          nota: Value(nota),
          riconciliata: Value(riconciliate.contains(contoId)),
          trasferimentoId: const Value(null),
          ricorrenzaId: Value(t.ricorrenzaId),
          meseSuccessivo: Value(
            tipo == TipoMovimento.entrata &&
                !divisa &&
                meseSuccessivo &&
                categoriaId == null,
          ),
        ),
      ];
    }
    // Ogni riga nuova riusa una riga vecchia, di preferenza quella dello
    // stesso conto; quelle in più si eliminano o si aggiungono.
    final libere = [...vecchie];
    final riuso = <TransazioniCompanion, Transazione?>{};
    for (final n in nuove) {
      final stesso = libere.where((v) => v.contoId == n.contoId.value);
      if (stesso.isNotEmpty) {
        riuso[n] = stesso.first;
        libere.remove(stesso.first);
      }
    }
    for (final n in nuove) {
      if (riuso.containsKey(n)) continue;
      // Di un trasferimento, un movimento della banca non passa a un altro
      // conto: la riga nuova ne usa una senza id, o nasce da zero.
      final i = libere.indexWhere(
        (v) => vecchie.length == 1 || v.idEsterno == null,
      );
      riuso[n] = i < 0 ? null : libere.removeAt(i);
    }
    for (final v in libere) {
      if (v.idEsterno == null) {
        await (delete(transazioni)..where((x) => x.id.equals(v.id))).go();
      } else {
        // Un movimento scaricato dalla banca non si cancella: non tornerebbe
        // più. Resta una transazione normale.
        await (update(transazioni)..where((x) => x.id.equals(v.id))).write(
          const TransazioniCompanion(trasferimentoId: Value(null)),
        );
      }
    }
    for (final MapEntry(key: n, value: v) in riuso.entries) {
      if (v == null) {
        await into(transazioni).insert(n.copyWith(id: Value(_uuid.v4())));
      } else {
        await (update(transazioni)..where((x) => x.id.equals(v.id))).write(n);
      }
    }
  });

  Future<void> eliminaTransazione(String transazioneId) =>
      transaction(() async {
        final t = await (select(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).getSingleOrNull();
        if (t == null) return;
        // Un trasferimento si elimina sempre per intero, su entrambi i conti.
        final trasferimentoId = t.trasferimentoId;
        if (trasferimentoId != null) {
          await (delete(
            transazioni,
          )..where((r) => r.trasferimentoId.equals(trasferimentoId))).go();
        } else {
          await (delete(
            transazioni,
          )..where((r) => r.id.equals(transazioneId))).go();
        }
      });
}

/// Le parti di [t]; ignorate per un trasferimento o un saldo iniziale, che
/// non si dividono (possono capitare solo unendo modifiche di due
/// dispositivi).
List<ParteTransazione> _partiValide(
  Transazione t,
  Map<String, List<ParteTransazione>> parti,
) => t.trasferimentoId != null || t.saldoIniziale
    ? const []
    : parti[t.id] ?? const [];

List<Transazione> _espandi(Transazione t, List<ParteTransazione> parti) =>
    parti.isEmpty
    ? [t]
    : [
        for (final v in ripartisci(
          categoriaId: t.categoriaId,
          importo: t.importo,
          parti: [
            for (final p in parti)
              (categoriaId: p.categoriaId, importo: p.importo),
          ],
        ))
          t.copyWith(
            categoriaId: Value(v.categoriaId),
            importo: v.importo,
            meseSuccessivo: false,
          ),
      ];

String _nomeDivisa(List<ParteTransazione> parti, Map<String, String> nomi) {
  final l = lCorrente;
  final categorie = {
    for (final p in parti) nomi[p.categoriaId] ?? l.senzaCategoria,
  };
  return l.divisaNome(categorie.join(', '));
}
