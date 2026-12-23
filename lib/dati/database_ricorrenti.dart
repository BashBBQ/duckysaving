// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Transazioni ricorrenti.
extension RicorrentiDatabase on DatabaseDuckySaving {
  /// Crea una ricorrenza, o la modifica se [id] è indicato, e ne restituisce
  /// l'id. [prossima] è la prima scadenza ancora da inserire.
  ///
  /// Modificando una ricorrenza senza cambiare frequenza né prossima
  /// scadenza, la serie resta agganciata alla data di inizio originale (una
  /// mensile del 31 torna al 31 dopo febbraio); altrimenti riparte da
  /// [prossima]. Le transazioni già inserite non cambiano.
  Future<String> salvaRicorrenza({
    String? id,
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required Frequenza frequenza,
    required DateTime prossima,
    DateTime? fine,
    bool automatica = true,
    bool meseSuccessivo = false,
    bool importoDaBanca = false,
  }) async {
    if (importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final trasferimento = tipo == TipoMovimento.trasferimento;
    if (trasferimento && (versoContoId == null || versoContoId == contoId)) {
      throw ArgumentError('Un trasferimento richiede due conti diversi');
    }
    prossima = _soloGiorno(prossima);
    return transaction(() async {
      var inizio = prossima;
      var generate = 0;
      if (id != null) {
        final attuale = await (select(
          ricorrenze,
        )..where((r) => r.id.equals(id))).getSingle();
        final prossimaAttuale = scadenza(
          attuale.inizio,
          attuale.frequenza,
          attuale.generate,
        );
        if (attuale.frequenza == frequenza && prossimaAttuale == prossima) {
          inizio = attuale.inizio;
          generate = attuale.generate;
        }
      }
      final riga = RicorrenzeCompanion.insert(
        id: id ?? _uuid.v4(),
        tipo: tipo,
        importo: importo,
        contoId: contoId,
        versoContoId: Value(trasferimento ? versoContoId : null),
        beneficiario: Value(trasferimento ? null : beneficiario),
        // Per un trasferimento la categoria conta solo verso un conto fuori
        // budget (vedi aggiungiTrasferimento).
        categoriaId: Value(categoriaId),
        nota: Value(nota),
        frequenza: frequenza,
        inizio: inizio,
        fine: Value(fine == null ? null : _soloGiorno(fine)),
        generate: Value(generate),
        automatica: Value(automatica),
        meseSuccessivo: Value(
          meseSuccessivo && categoriaId == null && tipo != TipoMovimento.uscita,
        ),
        // Solo per entrate e uscite senza importo fisso.
        importoDaBanca: Value(importoDaBanca && importo == 0 && !trasferimento),
      );
      await into(ricorrenze).insertOnConflictUpdate(riga);
      return riga.id.value;
    });
  }

  /// Elimina una ricorrenza con le sue scadenze da confermare. Le
  /// transazioni già confermate restano nel registro come transazioni normali.
  Future<void> eliminaRicorrenza(String id) => transaction(() async {
    await (delete(
      scadenzeInAttesa,
    )..where((s) => s.ricorrenzaId.equals(id))).go();
    await (update(transazioni)..where((t) => t.ricorrenzaId.equals(id))).write(
      const TransazioniCompanion(ricorrenzaId: Value(null)),
    );
    await (delete(ricorrenze)..where((r) => r.id.equals(id))).go();
  });

  /// Per ogni volta arrivata fino a [oggi] compreso, anche nei giorni in cui
  /// l'app è rimasta chiusa, inserisce la transazione nel registro (ricorrenti
  /// automatiche) o prepara una scadenza da confermare, ognuna con la sua
  /// data. Restituisce quante volte ha trattato.
  ///
  /// Si chiama all'apertura dell'app, al ritorno in primo piano e dopo aver
  /// salvato una ricorrenza; chiamarla più volte non crea doppioni.
  Future<int> generaRicorrenti({DateTime? oggi}) => transaction(() async {
    final adesso = oggi ?? DateTime.now();
    var preparate = 0;
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa) continue;
      final dovute = scadenzeDovute(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: adesso,
        fine: r.fine,
      );
      if (dovute.isEmpty) continue;
      for (final s in dovute) {
        // Automatica senza importo: entra come promemoria a zero.
        final seme = await _semeScadenza(r, s.numero, s.data);
        // La riga di quel giorno c'è già.
        if (seme == null) continue;
        if (_entraDaSola(r)) {
          await _inserisciDaRicorrenza(r, s.data, seme: seme);
          continue;
        }
        // Importo dalla banca: se lo scarico l'ha già portato, la voce si
        // lega a quel movimento e non resta niente da confermare.
        if (r.importoDaBanca && await _legaScaricataVariabile(r, s.data)) {
          continue;
        }
        await into(scadenzeInAttesa).insert(
          ScadenzeInAttesaCompanion.insert(
            id: _idDa(seme),
            ricorrenzaId: r.id,
            data: s.data,
          ),
        );
      }
      preparate += dovute.length;
      await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
        RicorrenzeCompanion(generate: Value(dovute.last.numero + 1)),
      );
    }
    return preparate;
  });

  /// [generaRicorrenti] all'apertura e al ritorno nell'app, fuori da
  /// «Annulla». Se aggiunge qualcosa il registro di «Annulla» si svuota:
  /// ricorda le righe per `rowid`, che le righe nuove possono riusare.
  Future<void> generaRicorrentiFuoriAnnulla({DateTime? oggi}) async {
    final fatte = await annulla.senzaRegistrare(
      () => generaRicorrenti(oggi: oggi),
    );
    if (fatte > 0) await annulla.dimentica();
  }

  /// Lega alla ricorrente [r] (importo dalla banca) il movimento già scaricato
  /// dello stesso conto e segno più vicino a [data], entro
  /// [giorniAbbinamento] giorni: la transazione tiene il suo importo e, se
  /// non ne ha, prende la categoria della ricorrente. Vero se l'ha legato.
  Future<bool> _legaScaricataVariabile(Ricorrenza r, DateTime data) async {
    final scaricate =
        await (select(transazioni)..where(
              (t) =>
                  t.contoId.equals(r.contoId) &
                  t.idEsterno.isNotNull() &
                  t.ricorrenzaId.isNull() &
                  t.trasferimentoId.isNull() &
                  t.saldoIniziale.equals(false),
            ))
            .get();
    final id = scaricataPerRicorrenzaVariabile(
      data: data,
      entrata: r.tipo == TipoMovimento.entrata,
      scaricate: [
        for (final t in scaricate)
          (id: t.id, data: t.data, importo: t.importo, idEsterno: t.idEsterno),
      ],
    );
    if (id == null) return false;
    final t = scaricate.firstWhere((x) => x.id == id);
    final divisa = (await partiDi(t.id)).isNotEmpty;
    await (update(transazioni)..where((x) => x.id.equals(id))).write(
      TransazioniCompanion(
        ricorrenzaId: Value(r.id),
        categoriaId: t.categoriaId == null && !divisa
            ? Value(r.categoriaId)
            : const Value.absent(),
      ),
    );
    return true;
  }

  /// La scadenza di una ricorrente con importo dalla banca a cui lega il
  /// [movimento] (stesso conto e segno, data entro [giorniAbbinamento]
  /// giorni dalla scadenza, la più vicina), o `null`. Guarda le scadenze da
  /// confermare e la prossima non ancora preparata, che in quel caso si
  /// prepara ora.
  Future<ScadenzaInAttesa?> _scadenzaPerMovimento(
    String contoId,
    MovimentoBanca movimento,
  ) async {
    final entrata = movimento.importo > 0;
    final candidate =
        await (select(ricorrenze)..where(
              (r) =>
                  r.contoId.equals(contoId) &
                  r.importoDaBanca.equals(true) &
                  r.inPausa.equals(false) &
                  r.tipo.equalsValue(
                    entrata ? TipoMovimento.entrata : TipoMovimento.uscita,
                  ),
            ))
            .get();
    ScadenzaInAttesa? migliore;
    ({Ricorrenza r, int numero, DateTime data})? daPreparare;
    var distanza = giorniAbbinamento + 1;
    for (final r in candidate) {
      for (final s in await (select(
        scadenzeInAttesa,
      )..where((x) => x.ricorrenzaId.equals(r.id))).get()) {
        final d = giorniDiDistanza(s.data, movimento.data);
        if (d < distanza) {
          distanza = d;
          migliore = s;
          daPreparare = null;
        }
      }
      final prossime = scadenzeDovute(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        // Per giorni di calendario: con Duration, alla fine dell'ora legale
        // si arriva alle 23 del giorno prima.
        oggi: DateTime(
          movimento.data.year,
          movimento.data.month,
          movimento.data.day + giorniAbbinamento,
        ),
        fine: r.fine,
      );
      if (prossime.isEmpty) continue;
      final p = prossime.first;
      final d = giorniDiDistanza(p.data, movimento.data);
      if (d < distanza) {
        distanza = d;
        migliore = null;
        daPreparare = (r: r, numero: p.numero, data: p.data);
      }
    }
    if (daPreparare == null) return migliore;
    final (:r, :numero, :data) = daPreparare;
    final seme = await _semeScadenza(r, numero, data);
    if (seme == null) return null;
    final riga = ScadenzeInAttesaCompanion.insert(
      id: _idDa(seme),
      ricorrenzaId: r.id,
      data: data,
    );
    await into(scadenzeInAttesa).insert(riga);
    await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
      RicorrenzeCompanion(generate: Value(numero + 1)),
    );
    return (select(
      scadenzeInAttesa,
    )..where((x) => x.id.equals(riga.id.value))).getSingle();
  }

  /// Fa della scadenza [s] la transazione del [movimento] della banca, con
  /// il suo importo reale e la sua data; la scadenza esce dall'elenco da
  /// confermare. Restituisce l'id della transazione.
  Future<String> _confermaConMovimento(
    ScadenzaInAttesa s,
    MovimentoBanca movimento,
  ) async {
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(s.ricorrenzaId))).getSingle();
    final beneficiario = r.beneficiario ?? movimento.beneficiario;
    final id = await aggiungiTransazione(
      contoId: r.contoId,
      data: movimento.data,
      importo: movimento.importo,
      categoriaId: r.categoriaId,
      beneficiario: beneficiario,
      nota: notaConDicitura(
        r.nota,
        movimento.causale ?? movimento.beneficiario,
        beneficiario: beneficiario,
      ),
      riconciliata: true,
      ricorrenzaId: r.id,
      meseSuccessivo: r.meseSuccessivo,
      seme: await _semeConferma(r, s),
    );
    await (update(transazioni)..where((x) => x.id.equals(id))).write(
      TransazioniCompanion(idEsterno: Value(movimento.idEsterno)),
    );
    await (delete(scadenzeInAttesa)..where((x) => x.id.equals(s.id))).go();
    return id;
  }

  /// Il seme dell'id per la scadenza [numero] di [r], o `null` se la sua
  /// riga (di quel giorno) c'è già.
  ///
  /// Dipende dalla ricorrenza e dal numero della scadenza: se due
  /// dispositivi sincronizzati la preparano entrambi, è la stessa riga e non
  /// un doppione. Cambiando data o frequenza il conto riparte da zero: se
  /// quell'id è di un altro giorno, o di una riga eliminata, nel seme entra
  /// anche la data.
  Future<String?> _semeScadenza(Ricorrenza r, int numero, DateTime data) async {
    final base = '${r.id}/$numero';
    for (final seme in [base, '$base/${testoGiorno(data)}']) {
      final DateTime? presente;
      final String tabella, id;
      if (_entraDaSola(r)) {
        tabella = transazioni.actualTableName;
        id = _idDa(r.tipo == TipoMovimento.trasferimento ? '$seme/-1' : seme);
        presente = (await (select(
          transazioni,
        )..where((t) => t.id.equals(id))).getSingleOrNull())?.data;
      } else {
        tabella = scadenzeInAttesa.actualTableName;
        id = _idDa(seme);
        presente = (await (select(
          scadenzeInAttesa,
        )..where((x) => x.id.equals(id))).getSingleOrNull())?.data;
      }
      if (presente == data) return null;
      if (presente == null && !await _eliminata(tabella, id)) return seme;
    }
    return _uuid.v4();
  }

  /// Il seme per la transazione che conferma [s]: lo stesso su ogni
  /// dispositivo, così due conferme della stessa scadenza si uniscono.
  /// `null` (id casuale) se quell'id è già stato usato.
  Future<String?> _semeConferma(Ricorrenza r, ScadenzaInAttesa s) async {
    final seme = '${s.id}/${testoGiorno(s.data)}';
    final id = _idDa(r.tipo == TipoMovimento.trasferimento ? '$seme/-1' : seme);
    final presente = await (select(
      transazioni,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return presente == null &&
            !await _eliminata(transazioni.actualTableName, id)
        ? seme
        : null;
  }

  /// Vero se il registro della sincronizzazione dice che la riga [id] è stata
  /// eliminata: riusare quell'id non la farebbe comparire sugli altri
  /// dispositivi.
  Future<bool> _eliminata(String tabella, String id) async {
    final registro = await customSelect(
      "SELECT 1 FROM sqlite_master WHERE name = 'sinc_registro'",
    ).get();
    if (registro.isEmpty) return false;
    final righe = await customSelect(
      'SELECT 1 FROM sinc_registro WHERE tabella = ? '
      "AND chiave = json_object('id', ?) "
      'AND colonna IS NULL AND valore IS NULL LIMIT 1',
      variables: [Variable.withString(tabella), Variable.withString(id)],
    ).get();
    return righe.isNotEmpty;
  }

  /// Inserisce nel registro la transazione di [r] alla [data], legata alla
  /// ricorrenza. [importo] (positivo) sostituisce quello della ricorrenza.
  Future<void> _inserisciDaRicorrenza(
    Ricorrenza r,
    DateTime data, {
    int? importo,
    String? seme,
  }) async {
    final valore = importo ?? r.importo;
    if (r.tipo == TipoMovimento.trasferimento) {
      await aggiungiTrasferimento(
        daContoId: r.contoId,
        aContoId: r.versoContoId!,
        data: data,
        importo: valore,
        nota: r.nota,
        ricorrenzaId: r.id,
        categoriaId: r.categoriaId,
        meseSuccessivo: r.meseSuccessivo,
        seme: seme,
      );
    } else {
      final firmato = r.tipo == TipoMovimento.uscita ? -valore : valore;
      // Se la banca ha già scaricato questo movimento, la voce della
      // ricorrenza si lega a quella transazione invece di crearne un doppione.
      final scaricate =
          await (select(transazioni)..where(
                (t) =>
                    t.contoId.equals(r.contoId) &
                    t.idEsterno.isNotNull() &
                    t.ricorrenzaId.isNull() &
                    t.trasferimentoId.isNull() &
                    t.saldoIniziale.equals(false) &
                    t.importo.equals(firmato),
              ))
              .get();
      final giaScaricata = scaricataPerRicorrenza(
        data: data,
        importo: firmato,
        scaricate: [
          for (final t in scaricate)
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              idEsterno: t.idEsterno,
            ),
        ],
      );
      if (giaScaricata != null) {
        final t = scaricate.firstWhere((x) => x.id == giaScaricata);
        final divisa = (await partiDi(t.id)).isNotEmpty;
        await (update(transazioni)..where((x) => x.id.equals(t.id))).write(
          TransazioniCompanion(
            ricorrenzaId: Value(r.id),
            categoriaId: t.categoriaId == null && !divisa
                ? Value(r.categoriaId)
                : const Value.absent(),
          ),
        );
        return;
      }
      await aggiungiTransazione(
        contoId: r.contoId,
        data: data,
        importo: firmato,
        categoriaId: r.categoriaId,
        beneficiario: r.beneficiario,
        nota: r.nota,
        ricorrenzaId: r.id,
        meseSuccessivo: r.meseSuccessivo,
        seme: seme,
      );
    }
  }

  /// Id di ciò che nasce da un movimento della banca: lo stesso su ogni
  /// dispositivo che lo scarica, così non restano doppioni. Casuale se quello
  /// stabile è già occupato o di una riga eliminata qui.
  Future<String> _idBanca(
    TableInfo tabella,
    String contoId,
    String idEsterno,
  ) async {
    final nome = tabella.actualTableName;
    final stabile = _idDa('banca/$nome/$contoId/$idEsterno');
    final occupato = await customSelect(
      'SELECT 1 FROM $nome WHERE id = ?',
      variables: [Variable.withString(stabile)],
    ).get();
    return occupato.isNotEmpty || await _eliminata(nome, stabile)
        ? _uuid.v4()
        : stabile;
  }

  /// Conferma una scadenza: diventa una transazione del registro, con i dati
  /// attuali della ricorrenza. [importo] (positivo, o zero per confermarla
  /// come promemoria senza importo) e [data] correggono quelli previsti.
  Future<void> confermaScadenza(
    String scadenzaId, {
    int? importo,
    DateTime? data,
  }) => transaction(() async {
    if (importo != null && importo < 0) {
      throw ArgumentError.value(importo, 'importo', 'non può essere negativo');
    }
    final s = await (select(
      scadenzeInAttesa,
    )..where((x) => x.id.equals(scadenzaId))).getSingleOrNull();
    if (s == null) return;
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(s.ricorrenzaId))).getSingle();
    if (r.importo == 0 && importo == null) {
      throw ArgumentError('Questa ricorrente non ha un importo: va indicato');
    }
    await _inserisciDaRicorrenza(
      r,
      data ?? s.data,
      importo: importo,
      seme: await _semeConferma(r, s),
    );
    await (delete(scadenzeInAttesa)..where((x) => x.id.equals(s.id))).go();
  });

  /// Conferma tutte le scadenze in attesa, con importi e date previsti.
  /// Quelle delle ricorrenti senza importo restano: l'importo va scritto.
  Future<void> confermaTutteLeScadenze() => transaction(() async {
    final senzaImporto = {
      for (final r in await (select(
        ricorrenze,
      )..where((r) => r.importo.equals(0))).get())
        r.id,
    };
    for (final s in await select(scadenzeInAttesa).get()) {
      if (senzaImporto.contains(s.ricorrenzaId)) continue;
      await confermaScadenza(s.id);
    }
  });

  /// Scarta una scadenza: quella volta la transazione non avviene.
  Future<void> scartaScadenza(String scadenzaId) =>
      (delete(scadenzeInAttesa)..where((x) => x.id.equals(scadenzaId))).go();

  /// Numero di scadenze da confermare, per i contatori dei menu.
  Future<int> quanteDaConfermare() async {
    final quante = scadenzeInAttesa.id.count();
    final riga = await (selectOnly(
      scadenzeInAttesa,
    )..addColumns([quante])).getSingle();
    return riga.read(quante) ?? 0;
  }

  /// Scadenze da confermare, dalla più vecchia.
  Future<List<RigaDaConfermare>> elencoDaConfermare() async {
    final ricorrenze = {
      for (final r in await elencoRicorrenze()) r.ricorrenza.id: r,
    };
    final scadenze = await (select(
      scadenzeInAttesa,
    )..orderBy([(s) => OrderingTerm(expression: s.data)])).get();
    return [
      for (final s in scadenze)
        if (ricorrenze[s.ricorrenzaId] case final r?)
          RigaDaConfermare(scadenza: s, ricorrenza: r),
    ];
  }

  /// Uscite ricorrenti che cadono dopo [oggi] ed entro la fine del suo mese:
  /// il totale in centesimi (positivo) di quelle con importo e quante sono
  /// a importo variabile (non si sa quanto costeranno). Contano le uscite dei
  /// conti nel budget e i trasferimenti verso un conto fuori budget con una
  /// categoria (per il Budget sono spese); le entrate e gli altri
  /// trasferimenti no.
  Future<({int totale, int variabili})> spesePreviste({DateTime? oggi}) async {
    final adesso = oggi ?? DateTime.now();
    final fineMese = DateTime(adesso.year, adesso.month + 1, 0);
    final fuori = {
      for (final c in await select(conti).get())
        if (c.fuoriBudget) c.id,
    };
    var totale = 0;
    var variabili = 0;
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa) continue;
      final spesa = switch (r.tipo) {
        TipoMovimento.uscita => !fuori.contains(r.contoId),
        TipoMovimento.trasferimento =>
          !fuori.contains(r.contoId) &&
              fuori.contains(r.versoContoId) &&
              r.categoriaId != null,
        TipoMovimento.entrata => false,
      };
      if (!spesa) continue;
      final quante = scadenzePreviste(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: adesso,
        finoA: fineMese,
        fine: r.fine,
      ).length;
      if (r.importo <= 0) {
        variabili += quante;
      } else {
        totale += quante * r.importo;
      }
    }
    return (totale: totale, variabili: variabili);
  }

  /// Crea una transazione e, dalla stessa, una ricorrenza che la ripete:
  /// la transazione è la prima volta della serie. Restituisce l'id della
  /// ricorrenza.
  Future<String> ripetiTransazione({
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    String? versoContoId,
    String? beneficiario,
    String? categoriaId,
    String? nota,
    required DateTime data,
    required Frequenza frequenza,
    bool automatica = true,
    bool meseSuccessivo = false,
  }) => transaction(() async {
    final id = await salvaRicorrenza(
      tipo: tipo,
      importo: importo,
      contoId: contoId,
      versoContoId: versoContoId,
      beneficiario: beneficiario,
      categoriaId: categoriaId,
      nota: nota,
      frequenza: frequenza,
      prossima: data,
      automatica: automatica,
      meseSuccessivo: meseSuccessivo,
    );
    final r = await (select(
      ricorrenze,
    )..where((x) => x.id.equals(id))).getSingle();
    await _inserisciDaRicorrenza(r, r.inizio);
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      const RicorrenzeCompanion(generate: Value(1)),
    );
    return id;
  });

  /// Trasforma la transazione [transazioneId], già nel registro, nella prima
  /// volta di una nuova ricorrente: ne copia conto, importo, beneficiario,
  /// categoria e nota. Le prossime volte partono dalla scadenza dopo la sua
  /// data. Restituisce l'id della ricorrente.
  Future<String> ripetiTransazioneEsistente(
    String transazioneId, {
    required Frequenza frequenza,
    bool automatica = true,
  }) => transaction(() async {
    final t = await (select(
      transazioni,
    )..where((x) => x.id.equals(transazioneId))).getSingle();
    final id = await salvaRicorrenza(
      tipo: t.importo < 0 ? TipoMovimento.uscita : TipoMovimento.entrata,
      importo: t.importo.abs(),
      contoId: t.contoId,
      beneficiario: t.beneficiario,
      categoriaId: t.categoriaId,
      nota: t.nota,
      frequenza: frequenza,
      prossima: t.data,
      automatica: automatica,
      meseSuccessivo: t.meseSuccessivo,
    );
    // La transazione è la volta numero 0: il conto riparte dalla 1.
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      const RicorrenzeCompanion(generate: Value(1)),
    );
    await (update(transazioni)..where((x) => x.id.equals(transazioneId))).write(
      TransazioniCompanion(ricorrenzaId: Value(id)),
    );
    return id;
  });

  /// Mette in pausa la ricorrenza [id] o la fa ripartire. Alla ripresa le
  /// scadenze cadute prima di [oggi] si saltano: non entrano nel registro.
  Future<void> impostaPausa(String id, bool pausa, {DateTime? oggi}) =>
      transaction(() async {
        final r = await (select(
          ricorrenze,
        )..where((x) => x.id.equals(id))).getSingle();
        var generate = r.generate;
        if (!pausa && r.inPausa) {
          final adesso = oggi ?? DateTime.now();
          final ieri = DateTime(adesso.year, adesso.month, adesso.day - 1);
          while (true) {
            final saltate = scadenzeDovute(
              inizio: r.inizio,
              frequenza: r.frequenza,
              generate: generate,
              oggi: ieri,
              fine: r.fine,
            );
            if (saltate.isEmpty) break;
            generate = saltate.last.numero + 1;
          }
        }
        await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
          RicorrenzeCompanion(inPausa: Value(pausa), generate: Value(generate)),
        );
      });

  /// Sposta la ricorrenza [id] nella categoria [categoriaId]. Le transazioni
  /// già nel registro restano dove sono.
  Future<void> spostaRicorrenza(String id, String categoriaId) async {
    await (update(ricorrenze)..where((x) => x.id.equals(id))).write(
      RicorrenzeCompanion(categoriaId: Value(categoriaId)),
    );
  }

  /// Tutte le ricorrenze, dalla prossima scadenza più vicina; quelle finite
  /// vanno in fondo.
  Future<List<RigaRicorrenza>> elencoRicorrenze() async {
    final nomiConti = {for (final c in await select(conti).get()) c.id: c.nome};
    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    final righe = [
      for (final r in await select(ricorrenze).get())
        RigaRicorrenza(
          ricorrenza: r,
          conto: nomiConti[r.contoId] ?? '',
          versoConto: nomiConti[r.versoContoId],
          categoria: nomiCategorie[r.categoriaId],
          prossima: prossimaScadenza(
            inizio: r.inizio,
            frequenza: r.frequenza,
            generate: r.generate,
            fine: r.fine,
          ),
        ),
    ];
    righe.sort((a, b) {
      final pa = a.prossima, pb = b.prossima;
      if (pa == null || pb == null) {
        if (pa == pb) return 0;
        return pa == null ? 1 : -1;
      }
      final c = pa.compareTo(pb);
      if (c != 0) return c;
      return (a.ricorrenza.beneficiario ?? '').compareTo(
        b.ricorrenza.beneficiario ?? '',
      );
    });
    return righe;
  }
}

/// Vero se alla scadenza la transazione di [r] entra da sola nel registro:
/// automatica e con importo proprio (con l'importo dalla banca si aspetta
/// il movimento, o la conferma).
bool _entraDaSola(Ricorrenza r) => r.automatica && !r.importoDaBanca;

/// Id stabile ricavato da [seme] (UUID versione 5): lo stesso seme dà lo
/// stesso id su ogni dispositivo.
String _idDa(String seme) => _uuid.v5(Namespace.url.value, 'duckysaving:$seme');
