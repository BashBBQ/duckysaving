// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Letture per le schermate.
extension LettureDatabase on DatabaseDuckySaving {
  /// Avvisa a ogni modifica del database, per aggiornare le schermate.
  Stream<void> modifiche() => tableUpdates();

  /// Vero se non c'è ancora nessun conto: è il primo avvio.
  Future<bool> vuoto() async {
    final quanti = conti.id.count();
    final riga = await (selectOnly(conti)..addColumns([quanti])).getSingle();
    return riga.read(quanti) == 0;
  }

  /// Transazioni di un conto, dalla più recente. Con [contoId] `null`
  /// restituisce quelle di tutti i conti.
  ///
  /// Con [perInserimento], a parità di data viene prima la transazione
  /// inserita per ultima (invece di quella con l'importo maggiore).
  ///
  /// Con [senzaChiusi], il registro di tutti i conti salta quelli chiusi.
  /// Con [mese] solo quelle di quel mese, o da [mese] a [finoA] compresi.
  Future<List<RigaRegistro>> registroConto(
    String? contoId, {
    bool perInserimento = false,
    bool senzaChiusi = false,
    Mese? mese,
    Mese? finoA,
    String? categoriaId,
    bool soloDivise = false,
  }) async {
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    (soloDivise ? _intera(t).not() : const Constant(true)) &
                    (contoId != null
                        ? t.contoId.equals(contoId)
                        : senzaChiusi
                        ? t.contoId.isNotInQuery(
                            selectOnly(conti)
                              ..addColumns([conti.id])
                              ..where(conti.chiuso),
                          )
                        : const Constant(true)) &
                    // Il filtro per mese e categoria è in SQL: legge solo le
                    // righe che servono (e usa gli indici).
                    (mese != null
                        ? t.data.dalGiorno(DateTime(mese.anno, mese.numero)) &
                              t.data.primaDelGiorno((finoA ?? mese).fine)
                        : const Constant(true)) &
                    (categoriaId != null
                        ? t.categoriaId.equals(categoriaId) |
                              _conParteIn(t, [categoriaId])
                        : const Constant(true)),
              )
              ..orderBy([
                (t) => OrderingTerm.desc(t.data),
                (t) => perInserimento
                    ? OrderingTerm.desc(const CustomExpression<int>('rowid'))
                    : OrderingTerm.desc(t.importo),
              ]))
            .get();

    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    final nomiConti = {for (final c in await select(conti).get()) c.id: c.nome};

    // L'altra metà di ogni trasferimento, per sapere da o verso quale conto.
    final idTrasferimenti = {
      for (final t in righe)
        if (t.trasferimentoId != null) t.trasferimentoId!,
    };
    // Per ogni trasferimento, i conti delle sue due metà.
    final contiTrasferimento = <String, List<String>>{};
    if (idTrasferimenti.isNotEmpty) {
      final meta = await (select(
        transazioni,
      )..where((t) => t.trasferimentoId.isIn(idTrasferimenti))).get();
      for (final m in meta) {
        contiTrasferimento
            .putIfAbsent(m.trasferimentoId!, () => [])
            .add(m.contoId);
      }
    }
    String? altroConto(Transazione t) {
      final conti = contiTrasferimento[t.trasferimentoId];
      if (conti == null) return null;
      final altro = conti.where((c) => c != t.contoId);
      return altro.isEmpty ? null : nomiConti[altro.first];
    }

    final parti = await _tutteLeParti();
    RigaRegistro riga(Transazione t) {
      final sue = _partiValide(t, parti);
      return RigaRegistro(
        transazione: t,
        conto: nomiConti[t.contoId] ?? '',
        categoria: sue.isNotEmpty
            ? _nomeDivisa(sue, nomiCategorie)
            : nomiCategorie[t.categoriaId],
        contoCollegato: altroConto(t),
        parti: sue,
        nomiParti: {
          for (final id in sue.map((p) => p.categoriaId).nonNulls)
            id: nomiCategorie[id] ?? lCorrente.senzaCategoria,
        },
      );
    }

    // La riga come compare nell'elenco di [categoriaId], o `null` se non ne fa
    // parte. Di una transazione divisa conta solo quanto va in quella
    // categoria.
    RigaRegistro? nellElenco(RigaRegistro r) {
      if (categoriaId == null) return r;
      if (!r.divisa) {
        return r.transazione.categoriaId == categoriaId ? r : null;
      }
      final sue = r.voci.where((v) => v.categoriaId == categoriaId);
      if (sue.isEmpty) return null;
      return r.conQuota(sue.fold<int>(0, (s, v) => s + v.importo));
    }

    return [for (final t in righe) ?nellElenco(riga(t))];
  }

  /// Transazioni divise le cui parti non tornano: somma diversa dal totale
  /// (per esempio divise su due dispositivi, con le parti doppie), meno di
  /// due parti, segni discordi, categoria mancante o rimasta anche sulla
  /// transazione, conto fuori budget. Si sistemano riaprendole: nulla si
  /// cancella da solo.
  Future<List<RigaRegistro>> divisioniDaControllare() async {
    final fuori = (await _regoleBudget()).contiFuori;
    return [
      for (final r in await registroConto(null, soloDivise: true))
        if (r.divisa &&
            (r.transazione.categoriaId != null ||
                fuori.contains(r.transazione.contoId) ||
                r.parti.any((p) => p.categoriaId == null) ||
                erroreParti(r.transazione.importo, [
                      for (final p in r.parti)
                        NuovaParte(
                          categoriaId: p.categoriaId ?? '',
                          importo: p.importo,
                        ),
                    ]) !=
                    null))
          r,
    ];
  }

  /// Saldi dei conti aperti (con [chiusi] vero, solo di quelli chiusi),
  /// nell'ordine scelto dall'utente. I chiusi vanno dal più recente: quelli
  /// senza data di chiusura sono in fondo, nell'ordine dei conti.
  Future<List<SaldoConto>> saldiConti({bool chiusi = false}) async {
    final elenco =
        await (select(conti)
              ..where((c) => chiusi ? c.chiuso : c.chiuso.not())
              ..orderBy([
                if (chiusi)
                  (c) => OrderingTerm(
                    expression: c.chiusoIl,
                    mode: OrderingMode.desc,
                  ),
                (c) => OrderingTerm(expression: c.ordine),
              ]))
            .get();

    final somma = transazioni.importo.sum();
    final righe =
        await (selectOnly(transazioni)
              ..addColumns([
                transazioni.contoId,
                transazioni.riconciliata,
                somma,
              ])
              ..groupBy([transazioni.contoId, transazioni.riconciliata]))
            .get();

    final riconciliato = <String, int>{};
    final daRiconciliare = <String, int>{};
    for (final r in righe) {
      final mappa = r.read(transazioni.riconciliata)!
          ? riconciliato
          : daRiconciliare;
      mappa[r.read(transazioni.contoId)!] = r.read(somma) ?? 0;
    }

    return [
      for (final c in elenco)
        SaldoConto(
          conto: c,
          riconciliato: riconciliato[c.id] ?? 0,
          daRiconciliare: daRiconciliare[c.id] ?? 0,
        ),
    ];
  }

  /// Categorie visibili, ordinate per gruppo e poi per posizione nel gruppo.
  Future<List<(GruppoCategorie, Categoria)>> categorieOrdinate({
    bool nascoste = false,
  }) async {
    final query =
        select(categorie).join([
            innerJoin(
              gruppiCategorie,
              gruppiCategorie.id.equalsExp(categorie.gruppoId),
            ),
          ])
          ..where(nascoste ? categorie.nascosta : categorie.nascosta.not())
          ..orderBy([
            OrderingTerm(expression: gruppiCategorie.ordine),
            OrderingTerm(expression: categorie.ordine),
          ]);
    final righe = await query.get();
    return [
      for (final r in righe)
        (r.readTable(gruppiCategorie), r.readTable(categorie)),
    ];
  }

  /// Budget di [mese] per le categorie visibili, o con [nascoste] per quelle
  /// nascoste (di cui interessano le voci, non il "Da assegnare").
  Future<RiepilogoBudget> budgetDelMese(
    Mese mese, {
    bool nascoste = false,
  }) async {
    final elenco = await categorieOrdinate(nascoste: nascoste);
    final mesi = await budgetDeiMesi(mese, 1, [
      [for (final (_, c) in elenco) c.id],
    ]);
    return mesi.single.single;
  }

  /// Budget di [quanti] mesi consecutivi da [primo] con una sola lettura dei
  /// dati e una sola passata di calcolo (vedi [calcolaBudgetMesi]). Per ogni
  /// mese c'è un riepilogo per ciascun elenco di categorie in [viste].
  Future<List<List<RiepilogoBudget>>> budgetDeiMesi(
    Mese primo,
    int quanti,
    List<List<String>> viste,
  ) async {
    var ultimo = primo;
    for (var i = 1; i < quanti; i++) {
      ultimo = ultimo.successivo;
    }
    // Servono anche le categorie nascoste: i loro sforamenti contano.
    final tutteLeCategorie = await select(categorie).get();
    final tutteLeAssegnazioni = await (select(
      assegnazioni,
    )..where((a) => a.mese.isSmallerOrEqualValue(ultimo.chiave))).get();
    // Quasi tutte le righe sono spese con una categoria: le somma SQL, per
    // mese. Si leggono una per una solo quelle che hanno altre regole
    // (entrate e uscite senza categoria, trasferimenti, divise).
    final movimenti = await importiPerCategoria(
      await (select(transazioni)..where(
            (t) =>
                t.data.primaDelGiorno(ultimo.fine) &
                (t.categoriaId.isNull() |
                    t.trasferimentoId.isNotNull() |
                    _intera(t).not()),
          ))
          .get(),
    );
    final somme = await customSelect(
      'SELECT categoria_id, substr(data, 1, 7) AS mese, '
      'sum(importo) AS importo FROM transazioni '
      'WHERE data < ? AND categoria_id IS NOT NULL '
      'AND trasferimento_id IS NULL '
      'AND conto_id NOT IN (SELECT id FROM conti WHERE fuori_budget) '
      'AND id NOT IN (SELECT transazione_id FROM parti_transazione) '
      'GROUP BY 1, 2',
      variables: [Variable.withString(testoGiorno(ultimo.fine))],
    ).get();
    final regole = await _regoleBudget();

    return calcolaBudgetMesi(
      primo: primo,
      quanti: quanti,
      viste: viste,
      assegnazioni: [
        for (final a in tutteLeAssegnazioni)
          Assegnazione(
            categoriaId: a.categoriaId,
            mese: Mese.daChiave(a.mese),
            importo: a.importo,
          ),
      ],
      movimenti: [
        for (final t in movimenti) ?regole.movimento(t),
        for (final r in somme)
          MovimentoBudget(
            data: DateTime.parse('${r.read<String>('mese')}-01'),
            importo: r.read<int>('importo'),
            categoriaId: r.read<String>('categoria_id'),
          ),
      ],
      obiettivi: {
        for (final c in tutteLeCategorie)
          if (c.obiettivoImporto != null)
            c.id: Obiettivo(
              importo: c.obiettivoImporto!,
              scadenza: c.obiettivoScadenza == null
                  ? null
                  : Mese.daChiave(c.obiettivoScadenza!),
            ),
      },
      sforamento: {
        for (final c in tutteLeCategorie)
          if (c.sforamento != GestioneSforamento.daAssegnare)
            c.id: c.sforamento,
      },
    );
  }

  /// Report dei mesi da [inizio] a [fine] compresi. I saldi iniziali dei
  /// conti non sono entrate e restano fuori.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano; l'assegnato
  /// si limita alle categorie scelte.
  Future<DatiReport> reportPeriodo(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final movimenti = await _movimentiReport(inizio, fine, filtro);
    return _report(inizio, fine, filtro, movimenti);
  }

  /// [reportPeriodo] con i [movimenti] del periodo già letti.
  Future<DatiReport> _report(
    Mese inizio,
    Mese fine,
    FiltroReport filtro,
    List<Transazione> movimenti,
  ) async {
    final elenco = await categorieOrdinate();
    final elencoGruppi = await (select(
      gruppiCategorie,
    )..orderBy([(g) => OrderingTerm(expression: g.ordine)])).get();
    final tutte = await (select(
      categorie,
    )..orderBy([(c) => OrderingTerm(expression: c.ordine)])).get();
    final sommaAssegnato = assegnazioni.importo.sum();
    final righeAssegnato =
        await (selectOnly(assegnazioni)
              ..addColumns([assegnazioni.categoriaId, sommaAssegnato])
              ..where(
                assegnazioni.mese.isBetweenValues(inizio.chiave, fine.chiave),
              )
              ..groupBy([assegnazioni.categoriaId]))
            .get();
    final regole = await _regoleBudget();
    final senzaFiltri =
        filtro.conti == null &&
        filtro.categorie == null &&
        filtro.beneficiari == null;
    return DatiReport(
      daAssegnare: senzaFiltri ? (await budgetDelMese(fine)).daAssegnare : null,
      report: calcolaReport(
        inizio: inizio,
        fine: fine,
        categorie: [for (final (_, c) in elenco) c.id],
        movimenti: [for (final t in movimenti) ?regole.movimento(t)],
      ),
      nomiCategorie: {for (final c in tutte) c.id: c.nome},
      nomiGruppi: {for (final g in elencoGruppi) g.id: g.nome},
      gruppi: [
        for (final g in elencoGruppi)
          (
            gruppoId: g.id,
            categorie: [
              for (final c in tutte)
                if (c.gruppoId == g.id) c.id,
            ],
          ),
      ],
      assegnato: {
        for (final r in righeAssegnato)
          if (filtro.accettaCategoria(r.read(assegnazioni.categoriaId)!))
            r.read(assegnazioni.categoriaId)!: r.read(sommaAssegnato) ?? 0,
      },
      uscitePerConto: _uscitePerConto(movimenti, regole),
      nomiConti: {for (final c in await select(conti).get()) c.id: c.nome},
    );
  }

  /// Report mese per mese da [inizio] a [fine]: entrate e uscite per gruppo
  /// e categoria (con le stesse regole di [reportPeriodo]) e il patrimonio a
  /// fine mese su tutti i conti, anche fuori budget, saldi iniziali compresi.
  ///
  /// Il periodo comincia dal mese della prima transazione, se è dopo
  /// [inizio]: i mesi in cui l'app non era ancora usata non abbassano le
  /// medie.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano; il
  /// patrimonio dipende solo dal filtro sui conti.
  Future<DatiAndamento> andamentoMesi(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final primaData = transazioni.data.min();
    final prima = (await (selectOnly(
      transazioni,
    )..addColumns([primaData])).getSingle()).read(primaData);
    if (prima != null) {
      final primoMese = Mese.di(const ConvertitoreGiorno().fromSql(prima));
      if (primoMese > inizio) inizio = primoMese > fine ? fine : primoMese;
    }
    final movimenti = await _movimentiReport(inizio, fine, filtro);
    final dati = await _report(inizio, fine, filtro, movimenti);
    final regole = await _regoleBudget();
    final tutti = await (select(
      transazioni,
    )..where((t) => t.data.primaDelGiorno(fine.fine))).get();
    return DatiAndamento(
      tabella: tabellaMensile(
        mesi: reportMensili(
          inizio: inizio,
          fine: fine,
          categorie: [for (final g in dati.gruppi) ...g.categorie],
          movimenti: [for (final t in movimenti) ?regole.movimento(t)],
        ),
        gruppi: dati.gruppi,
      ),
      patrimonio: calcolaPatrimonio(
        inizio: inizio,
        fine: fine,
        movimenti: [
          for (final t in tutti)
            if (filtro.accettaConto(t.contoId))
              (
                contoId: t.contoId,
                data: t.data,
                importo: t.importo,
                saldoIniziale: t.saldoIniziale,
              ),
        ],
      ),
      nomiCategorie: dati.nomiCategorie,
      nomiGruppi: dati.nomiGruppi,
    );
  }

  /// Spesa per beneficiario da [inizio] a [fine]: le uscite (meno i
  /// rimborsi) dei conti nel budget, comprese quelle verso un conto fuori
  /// budget ("Trasferimento a …"). Restano fuori i trasferimenti tra conti del
  /// budget, i saldi iniziali, le entrate senza categoria e i promemoria
  /// senza importo.
  ///
  /// Con un [filtro] contano solo le transazioni che lo passano.
  Future<DatiBeneficiari> beneficiariPeriodo(
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final regole = await _regoleBudget();
    final righe = <String, List<RigaRegistro>>{};
    final movimenti = <({String nome, int importo})>[];
    for (final r in await registroConto(null, mese: inizio, finoA: fine)) {
      final t = r.transazione;
      final m = regole.movimento(t);
      if (m == null || m.trasferimento || t.saldoIniziale || t.importo == 0) {
        continue;
      }
      final contata = rigaDelBeneficiario(r, filtro);
      if (contata == null) continue;
      final importo = contata.importo;
      final nome = r.trasferimento
          ? lCorrente.ricTrasferimentoA(
              r.contoCollegato ?? lCorrente.contoEliminato,
            )
          : t.beneficiario ?? '';
      movimenti.add((nome: nome, importo: importo));
      righe.putIfAbsent(chiaveBeneficiario(nome), () => []).add(contata);
    }
    final voci = spesaPerBeneficiario(movimenti);
    return DatiBeneficiari(
      voci: voci,
      righe: {for (final v in voci) v.chiave: righe[v.chiave]!},
    );
  }

  /// Transazioni che contano nel Report dei mesi da [inizio] a [fine],
  /// saldi iniziali esclusi, secondo il mese del budget: un'entrata per il
  /// mese prossimo con la data nel mese prima di [inizio] c'è, una con la
  /// data in [fine] no.
  Future<List<Transazione>> _movimentiReport(
    Mese inizio,
    Mese fine,
    FiltroReport filtro,
  ) async {
    final elenco =
        await (select(transazioni)..where(
              (t) =>
                  t.data.dalGiorno(inizio.precedente.inizio) &
                  t.data.primaDelGiorno(fine.fine) &
                  t.saldoIniziale.not(),
            ))
            .get();
    bool nelPeriodo(Transazione t) {
      final mese = DatabaseDuckySaving.meseDelBudget(t);
      return inizio <= mese && mese <= fine;
    }

    final voci = await importiPerCategoria(elenco);
    return _filtra(voci.where(nelPeriodo).toList(), filtro);
  }

  /// [r] come conta tra le spese per beneficiario con [filtro]: di una divisa
  /// solo le parti che passano (le entrate senza categoria restano fuori).
  /// `null` se non ne conta nulla.
  RigaRegistro? rigaDelBeneficiario(RigaRegistro r, FiltroReport filtro) {
    final contate = [
      for (final v in _espandi(r.transazione, r.parti))
        if (!(v.categoriaId == null && v.importo > 0) && _accetta(v, filtro))
          v.importo,
    ];
    if (contate.isEmpty) return null;
    final importo = contate.fold<int>(0, (s, v) => s + v);
    return r.conQuota(importo == r.transazione.importo ? null : importo);
  }

  /// Beneficiari delle transazioni, per i filtri del Report: uno per chiave
  /// (vedi [chiaveBeneficiario]), con il nome più usato, in ordine
  /// alfabetico. Restano fuori i trasferimenti e i saldi iniziali.
  Future<List<({String chiave, String nome})>> beneficiariNoti() async {
    // Conta in SQL i beneficiari uguali alla lettera; chiave e nome più usato
    // si ricavano da pochi gruppi invece che da tutte le transazioni.
    final volte = transazioni.id.count();
    final righe =
        await (selectOnly(transazioni)
              ..addColumns([transazioni.beneficiario, volte])
              ..where(
                transazioni.trasferimentoId.isNull() &
                    transazioni.saldoIniziale.not(),
              )
              ..groupBy([transazioni.beneficiario]))
            .get();
    final conteggi = <String, Map<String, int>>{};
    for (final r in righe) {
      final nome = (r.read(transazioni.beneficiario) ?? '').trim();
      final nomi = conteggi.putIfAbsent(chiaveBeneficiario(nome), () => {});
      nomi[nome] = (nomi[nome] ?? 0) + r.read(volte)!;
    }
    final elenco = [
      for (final MapEntry(key: chiave, value: nomi) in conteggi.entries)
        (
          chiave: chiave,
          nome: () {
            final piuUsato = nomi.entries
                .reduce((a, b) => b.value > a.value ? b : a)
                .key;
            return piuUsato.isEmpty ? senzaBeneficiario : piuUsato;
          }(),
        ),
    ]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return elenco;
  }

  /// Beneficiari già usati, per l'autocompletamento del modulo: uno per
  /// chiave (vedi [chiaveBeneficiario]) con il nome più usato e la categoria
  /// della transazione più recente che ne ha una. Dal più usato. Restano
  /// fuori trasferimenti, saldi iniziali e transazioni senza beneficiario.
  Future<List<BeneficiarioNoto>> beneficiariPerModulo() async {
    final righe =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.not() &
                    t.beneficiario.isNotNull(),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    final nomi = <String, Map<String, int>>{};
    final categorie = <String, String>{};
    for (final t in righe) {
      final nome = t.beneficiario!.trim();
      if (nome.isEmpty) continue;
      final chiave = chiaveBeneficiario(nome);
      final conteggi = nomi.putIfAbsent(chiave, () => {});
      conteggi[nome] = (conteggi[nome] ?? 0) + 1;
      // Le righe vanno dalla più recente: vince la prima categoria trovata.
      if (t.categoriaId case final c?) categorie.putIfAbsent(chiave, () => c);
    }
    final elenco = [
      for (final MapEntry(key: chiave, value: conteggi) in nomi.entries)
        BeneficiarioNoto(
          nome: conteggi.entries
              .reduce((a, b) => b.value > a.value ? b : a)
              .key,
          categoriaId: categorie[chiave],
          volte: conteggi.values.fold(0, (s, v) => s + v),
        ),
    ]..sort((a, b) => b.volte.compareTo(a.volte));
    return elenco;
  }

  /// Quante transazioni hanno il beneficiario [nome] (senza badare a
  /// maiuscole e spazi ai lati), trasferimenti e saldi iniziali esclusi.
  Future<int> contaBeneficiario(String nome) async {
    final filtro = await _conBeneficiario(nome);
    return transazioni.count(where: filtro).getSingle();
  }

  /// Il filtro delle transazioni con il beneficiario [nome].
  Future<Expression<bool> Function($TransazioniTable)> _conBeneficiario(
    String nome,
  ) async {
    final chiave = chiaveBeneficiario(nome);
    // Prima i nomi distinti (pochi) con la stessa chiave, poi le sole
    // transazioni che li hanno.
    final distinti =
        await (selectOnly(transazioni, distinct: true)
              ..addColumns([transazioni.beneficiario])
              ..where(
                transazioni.trasferimentoId.isNull() &
                    transazioni.saldoIniziale.not() &
                    transazioni.beneficiario.isNotNull(),
              ))
            .get();
    final nomi = [
      for (final r in distinti)
        if (r.read(transazioni.beneficiario)!.trim().isNotEmpty &&
            chiaveBeneficiario(r.read(transazioni.beneficiario)!) == chiave)
          r.read(transazioni.beneficiario)!,
    ];
    return ($TransazioniTable t) =>
        t.trasferimentoId.isNull() &
        t.saldoIniziale.not() &
        t.beneficiario.isIn(nomi);
  }

  /// Rinomina il beneficiario [vecchio] in [nuovo] in tutte le transazioni e
  /// nelle ricorrenti. Restituisce quante transazioni ha cambiato.
  Future<int> rinominaBeneficiario(String vecchio, String nuovo) =>
      transaction(() async {
        final chiave = chiaveBeneficiario(vecchio);
        final righe = await (select(
          transazioni,
        )..where(await _conBeneficiario(vecchio))).get();
        for (final t in righe) {
          await (update(transazioni)..where((x) => x.id.equals(t.id))).write(
            TransazioniCompanion(beneficiario: Value(nuovo)),
          );
        }
        for (final r in await select(ricorrenze).get()) {
          final b = r.beneficiario;
          if (b == null || b.trim().isEmpty) continue;
          if (chiaveBeneficiario(b) != chiave) continue;
          await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
            RicorrenzeCompanion(beneficiario: Value(nuovo)),
          );
        }
        return righe.length;
      });

  /// Assegnato e speso nelle categorie per ogni mese di [anno], per il
  /// semaforo del calendario dei mesi. Lo speso è la spesa netta per
  /// categoria (i rimborsi oltre la spesa non contano).
  Future<Map<Mese, ({int assegnato, int speso})>> spesaPerMese(int anno) async {
    final da = Mese(anno, 1);
    final a = Mese(anno, 12);
    final somma = assegnazioni.importo.sum();
    final righe =
        await (selectOnly(assegnazioni)
              ..addColumns([assegnazioni.mese, somma])
              ..where(assegnazioni.mese.isBetweenValues(da.chiave, a.chiave))
              ..groupBy([assegnazioni.mese]))
            .get();
    final assegnato = {
      for (final r in righe)
        Mese.daChiave(r.read(assegnazioni.mese)!): r.read(somma) ?? 0,
    };
    final movimenti =
        await (select(transazioni)..where(
              (t) =>
                  t.data.dalGiorno(da.inizio) &
                  t.data.primaDelGiorno(a.fine) &
                  (t.categoriaId.isNotNull() | _intera(t).not()),
            ))
            .get();
    final regole = await _regoleBudget();
    // Attività netta per mese e categoria.
    final attivita = <Mese, Map<String, int>>{};
    for (final t in await importiPerCategoria(movimenti)) {
      if (t.categoriaId == null) continue;
      if (regole.movimento(t)?.trasferimento ?? true) continue;
      final perCategoria = attivita.putIfAbsent(Mese.di(t.data), () => {});
      perCategoria[t.categoriaId!] =
          (perCategoria[t.categoriaId!] ?? 0) + t.importo;
    }
    return {
      for (var n = 1; n <= 12; n++)
        Mese(anno, n): (
          assegnato: assegnato[Mese(anno, n)] ?? 0,
          speso: (attivita[Mese(anno, n)] ?? const {}).values
              .where((v) => v < 0)
              .fold(0, (s, v) => s - v),
        ),
    };
  }

  /// Transazioni che formano lo speso di una categoria in [mese], dalla più
  /// recente: le stesse che il Budget conta (niente conti fuori budget né
  /// trasferimenti tra conti del budget). Possono esserci anche entrate, come
  /// i rimborsi, che riducono lo speso.
  Future<List<RigaRegistro>> movimentiCategoria(
    String categoriaId,
    Mese mese,
  ) async {
    final regole = await _regoleBudget();
    return [
      for (final r in await registroConto(
        null,
        perInserimento: true,
        mese: mese,
        categoriaId: categoriaId,
      ))
        if (!(regole.movimento(r.transazione)?.trasferimento ?? true)) r,
    ];
  }

  /// Le transazioni che nel Report formano le uscite di [categoriaId] (`null`:
  /// senza categoria) nei mesi da [inizio] a [fine], dalla più recente. Di una
  /// transazione divisa conta la parte della categoria; valgono le stesse
  /// regole e gli stessi filtri di [reportPeriodo].
  Future<List<RigaRegistro>> movimentiReportCategoria(
    String? categoriaId,
    Mese inizio,
    Mese fine, {
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final regole = await _regoleBudget();
    final righe = <RigaRegistro>[];
    // Dal mese prima: un'entrata per il mese prossimo conta nel mese dopo.
    for (final r in await registroConto(
      null,
      perInserimento: true,
      mese: inizio.precedente,
      finoA: fine,
      categoriaId: categoriaId,
    )) {
      final t = r.transazione;
      if (t.saldoIniziale) continue;
      final mese = DatabaseDuckySaving.meseDelBudget(t);
      if (mese < inizio || mese > fine) continue;
      if (regole.movimento(t)?.trasferimento ?? true) continue;
      final passano = [
        for (final v in _espandi(t, r.parti))
          if (v.categoriaId == categoriaId &&
              (categoriaId != null || v.importo < 0) &&
              _accetta(v, filtro))
            v.importo,
      ];
      if (passano.isEmpty) continue;
      final importo = passano.fold<int>(0, (s, v) => s + v);
      righe.add(r.conQuota(importo == t.importo ? null : importo));
    }
    return righe;
  }

  /// Calendario della spesa di [mese] e le sue transazioni (dalla più
  /// recente), per la vista giorno per giorno del Report.
  Future<({CalendarioSpesa calendario, List<RigaRegistro> movimenti})>
  calendarioDelMese(
    Mese mese, {
    DateTime? oggi,
    FiltroReport filtro = const FiltroReport(),
  }) async {
    final fisse = {
      for (final c in await (select(
        categorie,
      )..where((c) => c.spesaFissa)).get())
        c.id,
    };
    final regole = await _regoleBudget();
    // I conti fuori budget restano fuori anche dal calendario. Di una
    // transazione divisa contano le parti che passano il filtro.
    final righe = <RigaRegistro>[];
    final voci = <Transazione>[];
    for (final r in await registroConto(null, mese: mese)) {
      if (regole.movimento(r.transazione) == null) continue;
      final passano = [
        for (final v in _espandi(r.transazione, r.parti))
          if (_accetta(v, filtro)) v,
      ];
      if (passano.isEmpty) continue;
      final importo = passano.fold<int>(0, (s, v) => s + v.importo);
      righe.add(importo == r.transazione.importo ? r : r.conQuota(importo));
      voci.addAll(passano);
    }
    final calendario = calcolaCalendario(
      mese: mese,
      oggi: oggi ?? DateTime.now(),
      movimenti: [
        for (final t in voci)
          // Le entrate senza categoria non sono spesa.
          if (t.categoriaId != null || t.importo < 0)
            MovimentoGiorno(
              data: t.data,
              importo: t.importo,
              fissa: fisse.contains(t.categoriaId),
              trasferimento: regole.movimento(t)!.trasferimento,
              saldoIniziale: t.saldoIniziale,
            ),
      ],
    );
    return (calendario: calendario, movimenti: righe);
  }

  /// Regole per i conti fuori budget: quali movimenti contano e quali
  /// trasferimenti escono dal budget.
  Future<_RegoleBudget> _regoleBudget() async {
    final fuori = {
      for (final c in await (select(conti)..where((c) => c.fuoriBudget)).get())
        c.id,
    };
    if (fuori.isEmpty) return const _RegoleBudget({}, {});
    final meta =
        await (select(transazioni)..where(
              (t) => t.trasferimentoId.isNotNull() & t.contoId.isIn(fuori),
            ))
            .get();
    return _RegoleBudget(fuori, {for (final m in meta) m.trasferimentoId!});
  }
}

bool _accetta(Transazione t, FiltroReport filtro) => filtro.accetta(
  contoId: t.contoId,
  categoriaId: t.categoriaId,
  beneficiario: t.beneficiario,
);

List<Transazione> _filtra(List<Transazione> elenco, FiltroReport filtro) =>
    filtro.vuoto
    ? elenco
    : [
        for (final t in elenco)
          if (_accetta(t, filtro)) t,
      ];

/// Uscite nette per conto e categoria, per il flusso delle uscite. Restano
/// fuori trasferimenti, conti fuori budget ed entrate senza categoria.
Map<String, Map<String?, int>> _uscitePerConto(
  List<Transazione> movimenti,
  _RegoleBudget regole,
) {
  final perConto = <String, Map<String?, int>>{};
  for (final t in movimenti) {
    final m = regole.movimento(t);
    if (m == null || m.trasferimento) continue;
    if (m.categoriaId == null && m.importo >= 0) continue;
    final categorie = perConto.putIfAbsent(t.contoId, () => {});
    categorie[m.categoriaId] = (categorie[m.categoriaId] ?? 0) - m.importo;
  }
  return perConto;
}

DateTime _soloGiorno(DateTime d) => DateTime(d.year, d.month, d.day);

/// Come contano per il budget i movimenti quando ci sono conti fuori budget.
class _RegoleBudget {
  const _RegoleBudget(this.contiFuori, this.trasferimentiVersoFuori);

  final Set<String> contiFuori;

  /// Trasferimenti con una metà su un conto fuori budget.
  final Set<String> trasferimentiVersoFuori;

  /// Il movimento visto dal budget, oppure `null` se la transazione è su un
  /// conto fuori budget. Un trasferimento verso un conto fuori budget conta,
  /// sul lato nel budget, come un'uscita (o un'entrata) normale.
  MovimentoBudget? movimento(Transazione t) {
    if (contiFuori.contains(t.contoId)) return null;
    final id = t.trasferimentoId;
    return MovimentoBudget(
      data: t.data,
      importo: t.importo,
      categoriaId: t.categoriaId,
      trasferimento: id != null && !trasferimentiVersoFuori.contains(id),
      meseSuccessivo: t.meseSuccessivo,
      saldoIniziale: t.saldoIniziale,
    );
  }
}
