// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Banche (BANCHE.md).
extension BancheDatabase on DatabaseDuckySaving {
  Future<List<CollegamentoBanca>> elencoCollegamentiBanca() =>
      (select(collegamentiBanca)..orderBy([
            (c) => OrderingTerm(expression: c.ordine),
            (c) => OrderingTerm(expression: c.descrizione),
          ]))
          .get();

  /// Riordina i conti collegati: [ids] elenca gli id dei collegamenti
  /// nell'ordine voluto.
  Future<void> riordinaCollegamenti(List<String> ids) => transaction(() async {
    for (final (i, id) in ids.indexed) {
      await (update(collegamentiBanca)..where((c) => c.id.equals(id))).write(
        CollegamentiBancaCompanion(ordine: Value(i)),
      );
    }
  });

  /// Movimenti di [contoId] che la banca non ha ancora: non legati a un
  /// movimento scaricato né riconciliati, degli ultimi
  /// [giorniAttesaBanca] giorni (o futuri), dal più recente. Per ogni
  /// movimento in "Da abbinare" si toglie la sua prima candidata, perché la
  /// banca quella spesa l'ha già.
  Future<List<MovimentoInAttesa>> movimentiInAttesaBanca(
    String contoId, {
    DateTime? oggi,
  }) async {
    final giorno = _soloGiorno(oggi ?? DateTime.now());
    final dal = DateTime(
      giorno.year,
      giorno.month,
      giorno.day - giorniAttesaBanca,
    );
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.contoId.equals(contoId) &
                    t.idEsterno.isNull() &
                    t.riconciliata.not() &
                    t.saldoIniziale.not() &
                    t.data.dalGiorno(dal),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    final arrivate = <String>{};
    for (final m in await (select(
      movimentiDaAbbinare,
    )..where((m) => m.contoId.equals(contoId))).get()) {
      final prima = m.candidati
          .split(',')
          .where((id) => !arrivate.contains(id))
          .firstOrNull;
      if (prima != null) arrivate.add(prima);
    }
    return [
      for (final t in righe)
        if (!arrivate.contains(t.id))
          MovimentoInAttesa(
            importo: t.importo,
            nome:
                t.beneficiario ??
                (t.trasferimentoId != null
                    ? lCorrente.bnVoceTrasferimento
                    : lCorrente.bnVoceSenzaNome),
          ),
    ];
  }

  /// Collega il conto bancario [uid] (il suo `identification_hash`) al conto [contoId], o aggiorna il
  /// collegamento (per esempio dopo un rinnovo del consenso).
  Future<void> salvaCollegamentoBanca({
    required String uid,
    required String contoId,
    required String banca,
    required String descrizione,
    required DateTime scadenzaConsenso,
  }) async {
    final esistente = await (select(
      collegamentiBanca,
    )..where((c) => c.id.equals(uid))).getSingleOrNull();
    // Un collegamento nuovo va in fondo; uno rinnovato resta dov'è.
    final ultimo = esistente != null
        ? null
        : await (select(collegamentiBanca)
                ..orderBy([(c) => OrderingTerm.desc(c.ordine)])
                ..limit(1))
              .getSingleOrNull();
    await into(collegamentiBanca).insertOnConflictUpdate(
      CollegamentiBancaCompanion.insert(
        id: uid,
        contoId: contoId,
        banca: banca,
        descrizione: descrizione,
        scadenzaConsenso: scadenzaConsenso,
        ultimoScarico: Value(
          esistente?.contoId == contoId ? esistente?.ultimoScarico : null,
        ),
        dataInizio: Value(
          esistente?.contoId == contoId ? esistente?.dataInizio : null,
        ),
        inizioScelto: Value(
          esistente?.contoId == contoId && (esistente?.inizioScelto ?? false),
        ),
        ordine: Value(
          esistente?.ordine ?? (ultimo == null ? 0 : ultimo.ordine + 1),
        ),
      ),
    );
  }

  /// Sceglie da quando importare i movimenti del collegamento [uid]: da
  /// [data] o, se `null`, tutto. Lo scarico successivo riparte da lì (i
  /// movimenti già importati si riconoscono e si saltano).
  Future<void> impostaDataInizio(String uid, DateTime? data) =>
      (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
        CollegamentiBancaCompanion(
          dataInizio: Value(data == null ? null : _soloGiorno(data)),
          inizioScelto: const Value(true),
          ultimoScarico: const Value(null),
        ),
      );

  /// Salva i saldi letti dalla banca per il collegamento [uid]: stanno nel
  /// budget e si sincronizzano, con la data e l'ora dello scarico. Fuori da
  /// «Annulla»: non è una scelta dell'utente e non deve prendere il posto
  /// della sua ultima modifica.
  Future<void> salvaSaldiBanca(String uid, SaldiBanca saldi) =>
      annulla.senzaRegistrare(
        () => (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
          CollegamentiBancaCompanion(saldi: Value(saldi.toJson())),
        ),
      );

  /// Salva i conti di accantonamento scelti per il collegamento [uid]: stanno
  /// nel budget e si sincronizzano.
  Future<void> salvaAccantonatiBanca(String uid, List<String> ids) =>
      (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
        CollegamentiBancaCompanion(accantonati: Value(jsonEncode(ids))),
      );

  Future<void> eliminaCollegamentoBanca(String uid) =>
      (delete(collegamentiBanca)..where((c) => c.id.equals(uid))).go();

  Future<List<RegolaCategoria>> elencoRegoleBeneficiario() => (select(
    regoleBeneficiario,
  )..orderBy([(r) => OrderingTerm(expression: r.testo)])).get();

  /// Aggiunge la regola [testo] → [categoriaId]; se c'è già una regola con lo
  /// stesso testo, ne cambia la categoria.
  Future<void> salvaRegolaBeneficiario(String testo, String categoriaId) =>
      transaction(() async {
        final chiave = chiaveTesto(testo);
        final tutte = await select(regoleBeneficiario).get();
        final uguale = tutte
            .where((r) => chiaveTesto(r.testo) == chiave)
            .firstOrNull;
        if (uguale != null) {
          await (update(
            regoleBeneficiario,
          )..where((r) => r.id.equals(uguale.id))).write(
            RegoleBeneficiarioCompanion(categoriaId: Value(categoriaId)),
          );
        } else {
          await into(regoleBeneficiario).insert(
            RegoleBeneficiarioCompanion.insert(
              id: _uuid.v4(),
              testo: testo.trim(),
              categoriaId: categoriaId,
            ),
          );
        }
      });

  Future<void> eliminaRegolaBeneficiario(String id) =>
      (delete(regoleBeneficiario)..where((r) => r.id.equals(id))).go();

  /// Uscite arrivate dalla banca ancora senza categoria, dalla più recente.
  Future<List<Transazione>> daCategorizzare() async {
    final regole = await _regoleBudget();
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.idEsterno.isNotNull() &
                    t.categoriaId.isNull() &
                    _intera(t) &
                    t.importo.isSmallerThanValue(0),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    // Fuori budget le uscite non hanno categoria; un trasferimento verso un
    // conto fuori budget invece è, nel budget, una spesa da categorizzare.
    return [
      for (final t in righe)
        if (regole.movimento(t) case final m? when !m.trasferimento) t,
    ];
  }

  /// Dà la categoria [categoriaId] alla transazione [transazioneId] e, se
  /// [regola] non è vuota, crea la regola e la applica alle altre uscite da
  /// categorizzare che la rispettano. Restituisce quante transazioni ha
  /// cambiato.
  Future<int> categorizza(
    String transazioneId,
    String categoriaId, {
    String? regola,
  }) => transaction(() async {
    if ((await partiDi(transazioneId)).isNotEmpty) {
      throw OperazioneNonConsentita(MotivoRifiuto.giaDivisa);
    }
    await (update(transazioni)..where((t) => t.id.equals(transazioneId))).write(
      TransazioniCompanion(categoriaId: Value(categoriaId)),
    );
    var cambiate = 1;
    final testo = regola?.trim() ?? '';
    if (testo.isNotEmpty) {
      await salvaRegolaBeneficiario(testo, categoriaId);
      final chiave = chiaveTesto(testo);
      for (final t in await daCategorizzare()) {
        final dove = chiaveTesto('${t.beneficiario ?? ''} ${t.nota ?? ''}');
        if (!dove.contains(chiave)) continue;
        await (update(transazioni)..where((r) => r.id.equals(t.id))).write(
          TransazioniCompanion(categoriaId: Value(categoriaId)),
        );
        cambiate++;
      }
    }
    return cambiate;
  });

  /// Importa nel conto [contoId] i movimenti scaricati dalla banca: salta
  /// quelli già scaricati, abbina quelli già inseriti a mano o da foglio
  /// (dando loro l'id della banca: restano con categoria e note dell'utente),
  /// mette nella lista "Da abbinare" quelli con più candidate e aggiunge gli
  /// altri, con la categoria delle regole o dell'ultimo uso del beneficiario.
  /// Se [uid] (id del collegamento) è indicato, segna la data dell'ultimo
  /// scarico.
  Future<
    ({
      int nuove,
      int abbinate,
      int saltate,
      int daCategorizzare,
      int daAbbinare,
      List<String> idNuove,
    })
  >
  importaMovimentiBanca(
    String contoId,
    List<MovimentoBanca> movimenti, {
    String? uid,
    DateTime? ora,
  }) => transaction(() async {
    // I movimenti prima della data di partenza del collegamento restano
    // fuori: quel periodo è già registrato a mano.
    final collegamento = uid == null
        ? null
        : await (select(
            collegamentiBanca,
          )..where((c) => c.id.equals(uid))).getSingleOrNull();
    // Un conto chiuso (anche prima che la chiusura chiedesse di scollegare la
    // banca, o su un altro dispositivo) non riceve movimenti.
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingle();
    final inizio = collegamento?.dataInizio;
    final banca = collegamento?.banca ?? await _bancaDelConto(contoId);
    final adesso = ora ?? DateTime.now();
    final daImportare = [
      for (final m in movimenti)
        if (!conto.chiuso && (inizio == null || !m.data.isBefore(inizio))) m,
    ];
    final presenti = await (select(
      transazioni,
    )..where((t) => t.contoId.equals(contoId))).get();
    final inAttesa = await (select(
      movimentiDaAbbinare,
    )..where((m) => m.contoId.equals(contoId))).get();
    // `entry_reference` è unico per conto bancario, non tra conti diversi:
    // il confronto si fa solo sul conto collegato.
    // Ciò che è nello storico non torna, anche se la transazione è stata poi
    // scartata, eliminata o spostata su un altro conto.
    final visti = await (select(
      storicoBanca,
    )..where((s) => s.contoId.equals(contoId))).get();
    final esiti = confrontaMovimenti(
      movimenti: daImportare,
      noti: {
        for (final m in inAttesa) m.idEsterno,
        for (final m in visti) m.idEsterno,
      },
      presenti: [
        for (final t in presenti)
          if (!t.saldoIniziale)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
      ],
    );
    final categorie = await _categorieBanca(contoId);
    final perId = {for (final t in presenti) t.id: t};
    Future<void> storico(
      MovimentoBanca m,
      EsitoBanca esito,
      String? transazioneId,
    ) => _registraStorico(
      contoId: contoId,
      idEsterno: m.idEsterno,
      banca: banca,
      data: _soloGiorno(m.data),
      importo: m.importo,
      beneficiario: m.beneficiario,
      causale: m.causale,
      esito: esito,
      transazioneId: transazioneId,
      scaricatoIl: adesso,
    );
    var nuove = 0, abbinate = 0, saltate = 0, senza = 0, dubbi = 0;
    final idNuove = <String>[];
    for (final e in esiti) {
      switch (e) {
        case GiaScaricato():
          saltate++;
        case Abbinato(:final transazioneId):
          final t = perId[transazioneId];
          await (update(
            transazioni,
          )..where((t) => t.id.equals(transazioneId))).write(
            TransazioniCompanion(
              idEsterno: Value(e.movimento.idEsterno),
              riconciliata: const Value(true),
              nota: Value(
                notaConDicitura(
                  t?.nota,
                  e.movimento.causale ?? e.movimento.beneficiario,
                  beneficiario: t?.beneficiario,
                ),
              ),
            ),
          );
          await storico(
            e.movimento,
            perId[transazioneId]?.ricorrenzaId == null
                ? EsitoBanca.abbinataManuale
                : EsitoBanca.abbinataRicorrente,
            transazioneId,
          );
          abbinate++;
        case Dubbio(:final movimento, :final candidati):
          await into(movimentiDaAbbinare).insert(
            MovimentiDaAbbinareCompanion.insert(
              id: await _idBanca(
                movimentiDaAbbinare,
                contoId,
                movimento.idEsterno,
              ),
              contoId: contoId,
              idEsterno: movimento.idEsterno,
              data: _soloGiorno(movimento.data),
              importo: movimento.importo,
              beneficiario: Value(movimento.beneficiario),
              causale: Value(movimento.causale),
              candidati: candidati.join(','),
            ),
          );
          await storico(movimento, EsitoBanca.daAbbinare, null);
          dubbi++;
        case Nuovo(:final movimento):
          // Ricorrente con importo dalla banca: il movimento è la sua volta.
          final scadenza = await _scadenzaPerMovimento(contoId, movimento);
          if (scadenza != null) {
            final id = await _confermaConMovimento(scadenza, movimento);
            await storico(movimento, EsitoBanca.abbinataRicorrente, id);
            abbinate++;
            break;
          }
          final (:id, :categorizzata) = await _inserisciDaBanca(
            contoId,
            movimento,
            categorie,
          );
          if (!categorizzata) senza++;
          await storico(movimento, EsitoBanca.nuova, id);
          idNuove.add(id);
          nuove++;
      }
    }
    if (uid != null && !conto.chiuso) {
      Future<void> salvaData() =>
          (update(collegamentiBanca)..where((c) => c.id.equals(uid))).write(
            CollegamentiBancaCompanion(ultimoScarico: Value(adesso)),
          );
      // Senza novità la sola data dell'ultimo scarico non è una modifica da
      // proporre di annullare («Modifica salvata»): si salva fuori registro.
      if (nuove + abbinate + dubbi == 0) {
        await annulla.senzaRegistrare(salvaData);
      } else {
        await salvaData();
      }
    }
    return (
      nuove: nuove,
      abbinate: abbinate,
      saltate: saltate,
      daCategorizzare: senza,
      daAbbinare: dubbi,
      idNuove: idNuove,
    );
  });

  /// Unisce in trasferimenti i bonifici tra conti propri scaricati da banche
  /// diverse ([trovaTrasferimentiPropri]): le due metà prendono lo stesso
  /// `trasferimentoId` e perdono la categoria, così non contano come spesa
  /// ed entrata. Tra un conto nel budget e uno fuori budget la metà nel
  /// budget tiene la categoria ([_metaTrasferimento]). [idNuove] sono le transazioni appena scaricate. Restituisce
  /// quanti trasferimenti ha creato.
  Future<int> unisciTrasferimentiBanca(List<String> idNuove) {
    if (idNuove.isEmpty) return Future.value(0);
    return transaction(() async {
      final collegati = {
        for (final c in await elencoCollegamentiBanca()) c.contoId,
      };
      final nuove = await (select(
        transazioni,
      )..where((t) => t.id.isIn(idNuove))).get();
      if (nuove.isEmpty || collegati.length < 2) return 0;
      final primo = nuove
          .map((t) => t.data)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final dal = DateTime(
        primo.year,
        primo.month,
        primo.day - giorniTrasferimento - 1,
      );
      final righe =
          await (select(transazioni)..where(
                (t) =>
                    t.idEsterno.isNotNull() &
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.equals(false) &
                    _intera(t) &
                    t.contoId.isIn(collegati) &
                    t.data.dalGiorno(dal),
              ))
              .get();
      final coppie = trovaTrasferimentiPropri([
        for (final t in righe)
          (
            id: t.id,
            contoId: t.contoId,
            data: t.data,
            importo: t.importo,
            idEsterno: t.idEsterno,
          ),
      ], nuove: idNuove.toSet());
      final fuori = (await _regoleBudget()).contiFuori;
      final contoDi = {for (final t in righe) t.id: t.contoId};
      for (final c in coppie) {
        await _fondiInTrasferimento(
          uscita: c.uscita,
          entrata: c.entrata,
          fuoriUscita: fuori.contains(contoDi[c.uscita]),
          fuoriEntrata: fuori.contains(contoDi[c.entrata]),
        );
      }
      return coppie.length;
    });
  }

  /// Dà alle due transazioni lo stesso `trasferimentoId`. Tra un conto nel
  /// budget e uno fuori la metà nel budget è una spesa (o un'entrata) vera:
  /// tiene la sua categoria, come nei trasferimenti scritti a mano. Negli
  /// altri casi nessuna metà ha categoria.
  Future<void> _fondiInTrasferimento({
    required String uscita,
    required String entrata,
    required bool fuoriUscita,
    required bool fuoriEntrata,
  }) async {
    final trasferimentoId = _uuid.v4();
    final misto = fuoriUscita != fuoriEntrata;
    for (final (id, fuori) in [
      (uscita, fuoriUscita),
      (entrata, fuoriEntrata),
    ]) {
      final tiene = misto && !fuori;
      await (update(transazioni)..where((t) => t.id.equals(id))).write(
        TransazioniCompanion(
          trasferimentoId: Value(trasferimentoId),
          categoriaId: tiene ? const Value.absent() : const Value(null),
          meseSuccessivo: tiene ? const Value.absent() : const Value(false),
        ),
      );
    }
  }

  /// Per le transazioni nuove della banca che non sono trasferimenti: se su
  /// un altro conto c'è una transazione uguale e opposta, entro
  /// [giorniTrasferimento] giorni, l'altra metà
  /// ([trovaSuggerimentiTrasferimento]). Chiave: id della transazione.
  Future<Map<String, Transazione>> suggerimentiTrasferimento(
    Iterable<String> idTransazioni,
  ) async {
    final ids = idTransazioni.toList();
    if (ids.isEmpty) return {};
    final chiusi = {
      for (final c in await select(conti).get())
        if (c.chiuso) c.id,
    };
    final nuove =
        await (select(transazioni)..where(
              (t) =>
                  t.id.isIn(ids) &
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false) &
                  _intera(t),
            ))
            .get();
    if (nuove.isEmpty) return {};
    final primo = nuove
        .map((t) => t.data)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final dal = DateTime(
      primo.year,
      primo.month,
      primo.day - giorniTrasferimento - 1,
    );
    final altre =
        await (select(transazioni)..where(
              (t) =>
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false) &
                  _intera(t) &
                  t.data.dalGiorno(dal),
            ))
            .get();
    TransazioneRegistro registro(Transazione t) => (
      id: t.id,
      contoId: t.contoId,
      data: t.data,
      importo: t.importo,
      idEsterno: t.idEsterno,
    );
    final perId = {for (final t in altre) t.id: t};
    final scelte = trovaSuggerimentiTrasferimento(
      nuove: [
        for (final t in nuove)
          if (!chiusi.contains(t.contoId)) registro(t),
      ],
      altre: [
        for (final t in altre)
          if (!chiusi.contains(t.contoId)) registro(t),
      ],
    );
    return {
      for (final MapEntry(:key, :value) in scelte.entries) key: ?perId[value],
    };
  }

  /// Conferma un suggerimento: le due transazioni diventano un trasferimento
  /// (uscita ed entrata si riconoscono dal segno). Falso se una non esiste
  /// più, è già un trasferimento o i segni non sono opposti.
  Future<bool> confermaTrasferimentoSuggerito(String idA, String idB) =>
      transaction(() async {
        final righe = await (select(
          transazioni,
        )..where((t) => t.id.isIn([idA, idB]))).get();
        if (righe.length != 2 ||
            righe.any((t) => t.trasferimentoId != null) ||
            righe[0].importo != -righe[1].importo ||
            righe[0].importo == 0) {
          return false;
        }
        final fuori = (await _regoleBudget()).contiFuori;
        final uscita = righe.firstWhere((t) => t.importo < 0);
        final entrata = righe.firstWhere((t) => t.importo > 0);
        await _fondiInTrasferimento(
          uscita: uscita.id,
          entrata: entrata.id,
          fuoriUscita: fuori.contains(uscita.contoId),
          fuoriEntrata: fuori.contains(entrata.contoId),
        );
        return true;
      });

  /// Regole e ultime categorie dei beneficiari, per i movimenti nuovi del
  /// conto [contoId]. Su un conto fuori budget le transazioni non hanno
  /// categoria: nessuna regola.
  Future<
    ({
      List<RegolaBeneficiario> regole,
      Map<String, String> ultime,
      bool fuoriBudget,
    })
  >
  _categorieBanca(String contoId) async {
    final conto = await (select(
      conti,
    )..where((c) => c.id.equals(contoId))).getSingleOrNull();
    if (conto?.fuoriBudget ?? false) {
      return (
        regole: const <RegolaBeneficiario>[],
        ultime: const <String, String>{},
        fuoriBudget: true,
      );
    }
    final regole = [
      for (final r in await select(regoleBeneficiario).get())
        (testo: r.testo, categoriaId: r.categoriaId),
    ];
    final ultime = <String, String>{};
    for (final b in await beneficiariPerModulo()) {
      if (b.categoriaId case final c?) ultime[chiaveTesto(b.nome)] = c;
    }
    return (regole: regole, ultime: ultime, fuoriBudget: false);
  }

  /// Aggiunge un movimento della banca come transazione nuova. Restituisce
  /// l'id e se ha una categoria (falso per un'uscita rimasta senza).
  Future<({String id, bool categorizzata})> _inserisciDaBanca(
    String contoId,
    MovimentoBanca movimento,
    ({
      List<RegolaBeneficiario> regole,
      Map<String, String> ultime,
      bool fuoriBudget,
    })
    categorie,
  ) async {
    final categoria = movimento.importo < 0
        ? categoriaPer(
            movimento,
            regole: categorie.regole,
            ultime: categorie.ultime,
          )
        : null;
    final id = await _idBanca(transazioni, contoId, movimento.idEsterno);
    await into(transazioni).insert(
      TransazioniCompanion.insert(
        id: id,
        contoId: contoId,
        data: _soloGiorno(movimento.data),
        importo: movimento.importo,
        beneficiario: Value(movimento.beneficiario),
        categoriaId: Value(categoria),
        nota: Value(
          movimento.causale == movimento.beneficiario
              ? null
              : movimento.causale,
        ),
        idEsterno: Value(movimento.idEsterno),
        // Il movimento viene dalla banca: è già confermato.
        riconciliata: const Value(true),
      ),
    );
    return (
      id: id,
      categorizzata:
          movimento.importo >= 0 || categoria != null || categorie.fuoriBudget,
    );
  }

  /// Movimenti della banca in attesa di scelta ("Da abbinare"), ognuno con
  /// le transazioni candidate ancora libere (non legate alla banca), dalla
  /// più vicina per data.
  Future<List<({MovimentoDaAbbinare movimento, List<Transazione> candidate})>>
  daAbbinare() async {
    final righe = await (select(
      movimentiDaAbbinare,
    )..orderBy([(m) => OrderingTerm.desc(m.data)])).get();
    final ids = {for (final r in righe) ...r.candidati.split(',')};
    final trovate = {
      for (final t in await (select(
        transazioni,
      )..where((t) => t.id.isIn(ids) & t.idEsterno.isNull())).get())
        t.id: t,
    };
    return [
      for (final r in righe)
        (
          movimento: r,
          candidate: [for (final id in r.candidati.split(',')) ?trovate[id]],
        ),
    ];
  }

  /// Il movimento in attesa [id] è la transazione [transazioneId]: questa
  /// riceve l'id della banca (tiene categoria e note) e il movimento esce
  /// dalla lista.
  Future<void> abbinaMovimento(String id, String transazioneId) =>
      transaction(() async {
        final m = await (select(
          movimentiDaAbbinare,
        )..where((r) => r.id.equals(id))).getSingleOrNull();
        if (m == null) return;
        final t = await (select(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).getSingleOrNull();
        // Sparita nel frattempo, o già di un altro movimento: resta in lista.
        if (t == null || t.idEsterno != null) return;
        await (update(
          transazioni,
        )..where((t) => t.id.equals(transazioneId))).write(
          TransazioniCompanion(
            idEsterno: Value(m.idEsterno),
            riconciliata: const Value(true),
            nota: Value(
              notaConDicitura(
                t.nota,
                m.causale ?? m.beneficiario,
                beneficiario: t.beneficiario,
              ),
            ),
          ),
        );
        await _registraStoricoDa(
          m,
          t.ricorrenzaId == null
              ? EsitoBanca.abbinataManuale
              : EsitoBanca.abbinataRicorrente,
          transazioneId,
        );
        await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(id))).go();
      });

  /// Il movimento in attesa [id] non va nel registro (per esempio è già
  /// registrato in un altro modo): esce dalla lista, resta nello storico come
  /// ignorato e non torna con gli scarichi successivi.
  Future<void> ignoraMovimento(String id) => transaction(() async {
    final m = await (select(
      movimentiDaAbbinare,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (m == null) return;
    await _registraStoricoDa(m, EsitoBanca.ignorato, null);
    await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(id))).go();
  });

  /// Rimette in "Da abbinare" il movimento ignorato [storicoId], con le
  /// candidate di oggi; se non ce ne sono entra nel registro come nuovo.
  Future<void> ripristinaIgnorato(String storicoId) => transaction(() async {
    final s = await (select(
      storicoBanca,
    )..where((r) => r.id.equals(storicoId))).getSingleOrNull();
    if (s == null || s.esito != EsitoBanca.ignorato) return;
    final movimento = MovimentoBanca(
      idEsterno: s.idEsterno,
      data: s.data,
      importo: s.importo,
      beneficiario: s.beneficiario,
      causale: s.causale,
      contabilizzato: true,
    );
    final presenti = await (select(
      transazioni,
    )..where((t) => t.contoId.equals(s.contoId))).get();
    final esito = confrontaMovimenti(
      movimenti: [movimento],
      noti: const {},
      presenti: [
        for (final t in presenti)
          if (!t.saldoIniziale)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
      ],
    ).single;
    // Rimesso in lista anche con una sola candidata: la scelta è dell'utente.
    final candidati = switch (esito) {
      Dubbio(:final candidati) => candidati,
      Abbinato(:final transazioneId) => [transazioneId],
      _ => const <String>[],
    };
    if (candidati.isEmpty) {
      final (:id, categorizzata: _) = await _inserisciDaBanca(
        s.contoId,
        movimento,
        await _categorieBanca(s.contoId),
      );
      await (update(storicoBanca)..where((r) => r.id.equals(storicoId))).write(
        StoricoBancaCompanion(
          esito: const Value(EsitoBanca.nuova),
          transazioneId: Value(id),
        ),
      );
      return;
    }
    await into(movimentiDaAbbinare).insert(
      MovimentiDaAbbinareCompanion.insert(
        id: await _idBanca(movimentiDaAbbinare, s.contoId, s.idEsterno),
        contoId: s.contoId,
        idEsterno: s.idEsterno,
        data: s.data,
        importo: s.importo,
        beneficiario: Value(s.beneficiario),
        causale: Value(s.causale),
        candidati: candidati.join(','),
      ),
    );
    await (update(storicoBanca)..where((r) => r.id.equals(storicoId))).write(
      const StoricoBancaCompanion(esito: Value(EsitoBanca.daAbbinare)),
    );
  });

  /// Il movimento in attesa [id] è nuovo: diventa una transazione del conto,
  /// con la categoria delle regole, e esce dalla lista.
  Future<void> movimentoNuovo(String id) => transaction(() async {
    final m = await (select(
      movimentiDaAbbinare,
    )..where((r) => r.id.equals(id))).getSingleOrNull();
    if (m == null) return;
    final nuova = await _inserisciDaBanca(
      m.contoId,
      MovimentoBanca(
        idEsterno: m.idEsterno,
        data: m.data,
        importo: m.importo,
        beneficiario: m.beneficiario,
        causale: m.causale,
        contabilizzato: true,
      ),
      await _categorieBanca(m.contoId),
    );
    await _registraStoricoDa(m, EsitoBanca.nuova, nuova.id);
    await (delete(movimentiDaAbbinare)..where((r) => r.id.equals(m.id))).go();
  });

  /// Segna nello storico il movimento in attesa [m] con l'[esito].
  Future<void> _registraStoricoDa(
    MovimentoDaAbbinare m,
    EsitoBanca esito,
    String? transazioneId,
  ) async => _registraStorico(
    contoId: m.contoId,
    idEsterno: m.idEsterno,
    banca: await _bancaDelConto(m.contoId),
    data: m.data,
    importo: m.importo,
    beneficiario: m.beneficiario,
    causale: m.causale,
    esito: esito,
    transazioneId: transazioneId,
    scaricatoIl: null,
  );

  /// Scrive o aggiorna la riga dello storico del movimento [idEsterno] del
  /// conto [contoId]. Su una riga che c'è già restano banca e data dello
  /// scarico, se le nuove mancano.
  Future<void> _registraStorico({
    required String contoId,
    required String idEsterno,
    required String? banca,
    required DateTime data,
    required int importo,
    required String? beneficiario,
    required String? causale,
    required EsitoBanca esito,
    required String? transazioneId,
    required DateTime? scaricatoIl,
  }) async {
    final esistente =
        await (select(storicoBanca)..where(
              (s) => s.contoId.equals(contoId) & s.idEsterno.equals(idEsterno),
            ))
            .get();
    if (esistente.isEmpty) {
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(contoId, idEsterno),
          contoId: contoId,
          idEsterno: idEsterno,
          banca: Value(banca),
          data: data,
          importo: importo,
          beneficiario: Value(beneficiario),
          causale: Value(causale),
          esito: esito,
          transazioneId: Value(transazioneId),
          scaricatoIl: Value(scaricatoIl),
        ),
      );
      return;
    }
    await (update(
      storicoBanca,
    )..where((s) => s.id.equals(esistente.first.id))).write(
      StoricoBancaCompanion(
        esito: Value(esito),
        transazioneId: Value(transazioneId),
        banca: banca == null ? const Value.absent() : Value(banca),
        scaricatoIl: scaricatoIl == null
            ? const Value.absent()
            : Value(scaricatoIl),
      ),
    );
  }

  /// Banca collegata al conto [contoId], se c'è.
  Future<String?> _bancaDelConto(String contoId) async =>
      (await (select(collegamentiBanca)
                ..where((c) => c.contoId.equals(contoId))
                ..limit(1))
              .getSingleOrNull())
          ?.banca;

  /// Migrazione alla versione 13: lo storico parte dai movimenti già
  /// scaricati (nel registro o in "Da abbinare"). Per quelli nel registro
  /// si sa solo se vengono da una ricorrente.
  Future<void> _ricostruisciStorico() async {
    final banche = {
      for (final c in await select(collegamentiBanca).get()) c.contoId: c.banca,
    };
    // I movimenti già nello storico si saltano e l'id dipende solo da conto
    // e id della banca: rifare la migrazione (anche su due dispositivi che
    // poi si sincronizzano) non crea doppioni.
    final presenti = {
      for (final s in await select(storicoBanca).get())
        (s.contoId, s.idEsterno),
    };
    final scaricate = await (select(
      transazioni,
    )..where((t) => t.idEsterno.isNotNull())).get();
    for (final t in scaricate) {
      if (!presenti.add((t.contoId, t.idEsterno!))) continue;
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(t.contoId, t.idEsterno!),
          contoId: t.contoId,
          idEsterno: t.idEsterno!,
          banca: Value(banche[t.contoId]),
          data: t.data,
          importo: t.importo,
          beneficiario: Value(t.beneficiario),
          causale: Value(t.nota),
          esito: t.ricorrenzaId == null
              ? EsitoBanca.registrato
              : EsitoBanca.abbinataRicorrente,
          transazioneId: Value(t.id),
        ),
      );
    }
    for (final m in await select(movimentiDaAbbinare).get()) {
      if (!presenti.add((m.contoId, m.idEsterno))) continue;
      await into(storicoBanca).insert(
        StoricoBancaCompanion.insert(
          id: _idStorico(m.contoId, m.idEsterno),
          contoId: m.contoId,
          idEsterno: m.idEsterno,
          banca: Value(banche[m.contoId]),
          data: m.data,
          importo: m.importo,
          beneficiario: Value(m.beneficiario),
          causale: Value(m.causale),
          esito: EsitoBanca.daAbbinare,
        ),
      );
    }
  }

  /// Storico dei movimenti scaricati, dal più recente, ognuno con la
  /// transazione legata (se esiste ancora) e il nome della sua categoria.
  Future<
    List<
      ({
        MovimentoStorico movimento,
        Transazione? transazione,
        String? categoria,
      })
    >
  >
  storicoMovimentiBanca() async {
    final righe =
        await (select(storicoBanca)..orderBy([
              (s) => OrderingTerm.desc(s.data),
              (s) => OrderingTerm.desc(s.importo),
            ]))
            .get();
    final ids = {for (final r in righe) ?r.transazioneId};
    final trans = {
      for (final t in await (select(
        transazioni,
      )..where((t) => t.id.isIn(ids))).get())
        t.id: t,
    };
    final categorie = {
      for (final (g, c) in [
        ...await categorieOrdinate(),
        ...await categorieOrdinate(nascoste: true),
      ])
        c.id: '${g.nome}: ${c.nome}',
    };
    final divise = await nomiDivise();
    return [
      for (final r in righe)
        if (trans[r.transazioneId] case final t)
          (
            movimento: r,
            transazione: t,
            categoria: divise[t?.id] ?? categorie[t?.categoriaId],
          ),
    ];
  }

  /// Coppie di doppioni già nel registro: una transazione arrivata dalla
  /// banca e una inserita a mano sullo stesso conto, stesso importo, data
  /// vicina (vedi [trovaDoppioniImportati]). Dalla più recente.
  Future<List<({Transazione banca, Transazione manuale})>>
  doppioniImportati() async {
    // Una metà di trasferimento può essere la voce scritta a mano, mai la
    // copia della banca da eliminare: già confermata, resta fuori.
    final tutte =
        await (select(transazioni)..where(
              (t) =>
                  t.saldoIniziale.equals(false) &
                  (t.trasferimentoId.isNull() | t.idEsterno.isNull()),
            ))
            .get();
    final perId = {for (final t in tutte) t.id: t};
    final coppie = [
      for (final c in trovaDoppioniImportati([
        for (final t in tutte)
          (
            id: t.id,
            contoId: t.contoId,
            data: t.data,
            importo: t.importo,
            idEsterno: t.idEsterno,
          ),
      ]))
        (banca: perId[c.banca]!, manuale: perId[c.manuale]!),
    ]..sort((a, b) => b.banca.data.compareTo(a.banca.data));
    return coppie;
  }

  /// Migrazione alla versione 14: le transazioni legate alla banca sono
  /// riconciliate e quelle abbinate a mano ricevono in coda alla nota il
  /// testo della banca, se non c'è già.
  Future<void> _conciliaAbbinateBanca() async {
    await (update(
          transazioni,
        )..where((t) => t.idEsterno.isNotNull() & t.riconciliata.equals(false)))
        .write(const TransazioniCompanion(riconciliata: Value(true)));
    final abbinate =
        await (select(storicoBanca)..where(
              (s) =>
                  s.transazioneId.isNotNull() &
                  s.esito.isInValues([
                    EsitoBanca.abbinataManuale,
                    EsitoBanca.abbinataRicorrente,
                  ]),
            ))
            .get();
    for (final s in abbinate) {
      final t = await (select(
        transazioni,
      )..where((t) => t.id.equals(s.transazioneId!))).getSingleOrNull();
      if (t == null) continue;
      final nota = notaConDicitura(
        t.nota,
        s.causale ?? s.beneficiario,
        beneficiario: t.beneficiario,
      );
      if (nota == t.nota) continue;
      await (update(transazioni)..where((r) => r.id.equals(t.id))).write(
        TransazioniCompanion(nota: Value(nota)),
      );
    }
  }

  /// Unisce le coppie di doppioni ([doppioniImportati]): la transazione
  /// inserita a mano riceve l'id della banca e tiene data, categoria e note;
  /// prende dalla copia della banca solo i campi che le mancano (categoria,
  /// beneficiario, nota) e lo stato di riconciliata. La copia della banca si
  /// elimina. Si annulla come le altre modifiche. Restituisce quante coppie
  /// ha unito (al massimo [maxCoppieUnite]).
  Future<int> unisciDoppioni(
    List<({String banca, String manuale})> coppie,
  ) => transaction(() async {
    var unite = 0;
    for (final c in coppie.take(DatabaseDuckySaving.maxCoppieUnite)) {
      final b = await (select(
        transazioni,
      )..where((t) => t.id.equals(c.banca))).getSingleOrNull();
      final m = await (select(
        transazioni,
      )..where((t) => t.id.equals(c.manuale))).getSingleOrNull();
      if (b == null ||
          m == null ||
          b.idEsterno == null ||
          m.idEsterno != null ||
          b.importo != m.importo ||
          b.contoId != m.contoId) {
        continue;
      }
      // La divisione della copia della banca passa a quella scritta a
      // mano, se questa non ha già una categoria o delle parti sue.
      var divisa = (await partiDi(m.id)).isNotEmpty;
      if (!divisa &&
          m.categoriaId == null &&
          m.trasferimentoId == null &&
          (await partiDi(b.id)).isNotEmpty) {
        await (update(partiTransazione)
              ..where((p) => p.transazioneId.equals(b.id)))
            .write(PartiTransazioneCompanion(transazioneId: Value(m.id)));
        divisa = true;
      }
      await (delete(transazioni)..where((t) => t.id.equals(b.id))).go();
      await (update(storicoBanca)..where(
            (s) =>
                s.contoId.equals(b.contoId) & s.idEsterno.equals(b.idEsterno!),
          ))
          .write(
            StoricoBancaCompanion(
              transazioneId: Value(m.id),
              esito: Value(
                m.ricorrenzaId == null
                    ? EsitoBanca.abbinataManuale
                    : EsitoBanca.abbinataRicorrente,
              ),
            ),
          );
      await (update(transazioni)..where((t) => t.id.equals(m.id))).write(
        TransazioniCompanion(
          idEsterno: Value(b.idEsterno),
          // Un trasferimento resta senza categoria.
          categoriaId: Value(
            m.trasferimentoId == null && !divisa
                ? m.categoriaId ?? b.categoriaId
                : m.categoriaId,
          ),
          meseSuccessivo: divisa ? const Value(false) : const Value.absent(),
          beneficiario: Value(m.beneficiario ?? b.beneficiario),
          nota: Value(
            notaConDicitura(
              m.nota,
              b.nota ?? b.beneficiario,
              beneficiario: m.beneficiario ?? b.beneficiario,
            ),
          ),
          riconciliata: const Value(true),
        ),
      );
      unite++;
    }
    return unite;
  });
}

String _idStorico(String contoId, String idEsterno) =>
    _idDa('storico:$contoId:$idEsterno');
