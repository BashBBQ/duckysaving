// SPDX-License-Identifier: GPL-3.0-or-later
part of 'database.dart';

/// Su quante delle ultime volte si fa la media per stimare un importo
/// variabile.
const volteDaMediare = 3;

/// Se la ricorrenza [r] è una spesa per il Budget: un'uscita da un conto nel
/// budget, o un trasferimento verso un conto fuori budget con una categoria.
/// [fuori] sono gli id dei conti fuori budget.
bool ricorrenzaContaComeSpesa(Ricorrenza r, Set<String> fuori) =>
    switch (r.tipo) {
      TipoMovimento.uscita => !fuori.contains(r.contoId),
      TipoMovimento.trasferimento =>
        !fuori.contains(r.contoId) &&
            fuori.contains(r.versoContoId) &&
            r.categoriaId != null,
      TipoMovimento.entrata => false,
    };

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
  /// data. Le volte che la banca ha già portato si legano a quei movimenti
  /// ([legaRicorrentiArrivate]). Restituisce quante volte ha trattato.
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
    return preparate + await legaRicorrentiArrivate(oggi: adesso);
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

  /// Lega alla ricorrente [r] il movimento già scaricato dalla banca che le
  /// corrisponde: stesso conto e [importo] (positivo), entro
  /// [giorniAbbinamento] giorni da [data], il più vicino
  /// ([scaricataPerRicorrenza]). Per un trasferimento servono le due metà già
  /// unite, sugli stessi due conti: un'uscita sola potrebbe essere una spesa
  /// qualunque. La categoria della ricorrente va solo a chi non ne ha. Vero se
  /// l'ha legato.
  Future<bool> _legaScaricata(Ricorrenza r, DateTime data, int importo) async {
    if (importo == 0) return false;
    final trasferimento = r.tipo == TipoMovimento.trasferimento;
    final firmato = r.tipo == TipoMovimento.entrata ? importo : -importo;
    final libere =
        await (select(transazioni)..where(
              (t) =>
                  t.contoId.equals(r.contoId) &
                  t.ricorrenzaId.isNull() &
                  t.saldoIniziale.equals(false) &
                  t.importo.equals(firmato) &
                  (trasferimento
                      ? t.trasferimentoId.isNotNull()
                      : t.trasferimentoId.isNull() & t.idEsterno.isNotNull()),
            ))
            .get();
    if (libere.isEmpty) return false;
    final arrivi = <String, Transazione>{
      if (trasferimento)
        for (final t
            in await (select(transazioni)..where(
                  (t) =>
                      t.contoId.equals(r.versoContoId!) &
                      t.ricorrenzaId.isNull() &
                      t.trasferimentoId.isIn([
                        for (final l in libere) l.trasferimentoId!,
                      ]),
                ))
                .get())
          t.trasferimentoId!: t,
    };
    final id = scaricataPerRicorrenza(
      data: data,
      importo: firmato,
      scaricate: [
        for (final t in libere)
          if (!trasferimento || arrivi.containsKey(t.trasferimentoId))
            (
              id: t.id,
              data: t.data,
              importo: t.importo,
              // Basta che la banca abbia portato una delle due metà.
              idEsterno: t.idEsterno ?? arrivi[t.trasferimentoId]?.idEsterno,
            ),
      ],
    );
    if (id == null) return false;
    final trovata = libere.firstWhere((t) => t.id == id);
    final categoriaPer = trasferimento
        ? (await _metaTrasferimento(
            r.contoId,
            r.versoContoId!,
            r.categoriaId,
            false,
          )).categoriaPer
        : (String _) => r.categoriaId;
    for (final t in [trovata, ?arrivi[trovata.trasferimentoId]]) {
      final divisa = (await partiDi(t.id)).isNotEmpty;
      await (update(transazioni)..where((x) => x.id.equals(t.id))).write(
        TransazioniCompanion(
          ricorrenzaId: Value(r.id),
          categoriaId: t.categoriaId == null && !divisa
              ? Value(categoriaPer(t.contoId))
              : const Value.absent(),
        ),
      );
      await (update(
        storicoBanca,
      )..where((s) => s.transazioneId.equals(t.id))).write(
        const StoricoBancaCompanion(
          esito: Value(EsitoBanca.abbinataRicorrente),
        ),
      );
    }
    return true;
  }

  /// Lega alle ricorrenti con importo i movimenti che la banca ha già
  /// portato, anche qualche giorno prima della scadenza: la volta è fatta,
  /// quindi esce da quelle da confermare o la serie passa alla successiva.
  /// Senza, fino alla scadenza la previsione la conterebbe due volte.
  /// Restituisce quante volte ha legato.
  ///
  /// Si chiama dopo lo scarico, a trasferimenti già uniti, e da
  /// [generaRicorrenti].
  Future<int> legaRicorrentiArrivate({DateTime? oggi}) => transaction(() async {
    final adesso = oggi ?? DateTime.now();
    final attese = <String, List<ScadenzaInAttesa>>{};
    for (final s in await (select(
      scadenzeInAttesa,
    )..orderBy([(s) => OrderingTerm(expression: s.data)])).get()) {
      (attese[s.ricorrenzaId] ??= []).add(s);
    }
    var legate = 0;
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa || r.importo == 0) continue;
      for (final s in attese[r.id] ?? const <ScadenzaInAttesa>[]) {
        if (!await _legaScaricata(r, s.data, r.importo)) continue;
        await (delete(scadenzeInAttesa)..where((x) => x.id.equals(s.id))).go();
        legate++;
      }
      var generate = r.generate;
      for (final s in scadenzeDovute(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: DateTime(
          adesso.year,
          adesso.month,
          adesso.day + giorniAbbinamento,
        ),
        fine: r.fine,
      )) {
        if (!await _legaScaricata(r, s.data, r.importo)) break;
        generate = s.numero + 1;
        legate++;
      }
      if (generate == r.generate) continue;
      await (update(ricorrenze)..where((x) => x.id.equals(r.id))).write(
        RicorrenzeCompanion(generate: Value(generate)),
      );
    }
    return legate;
  });

  /// Inserisce nel registro la transazione di [r] alla [data], legata alla
  /// ricorrenza. [importo] (positivo) sostituisce quello della ricorrenza.
  Future<void> _inserisciDaRicorrenza(
    Ricorrenza r,
    DateTime data, {
    int? importo,
    String? seme,
  }) async {
    final valore = importo ?? r.importo;
    // Se la banca ha già scaricato questo movimento, la voce della ricorrenza
    // si lega a quello invece di crearne un doppione.
    if (await _legaScaricata(r, data, valore)) return;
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
  /// a importo variabile (non si sa quanto costeranno). Vedi
  /// [elencoSpesePreviste] per quali contano.
  Future<({int totale, int variabili})> spesePreviste({DateTime? oggi}) async {
    var totale = 0;
    var variabili = 0;
    for (final s in await elencoSpesePreviste(oggi: oggi)) {
      if (s.importo <= 0) {
        variabili++;
      } else {
        totale += s.importo;
      }
    }
    return (totale: totale, variabili: variabili);
  }

  /// Le singole spese dietro [spesePreviste], dalla più vicina. Contano le
  /// uscite dei conti nel budget e i trasferimenti verso un conto fuori
  /// budget con una categoria (per il Budget sono spese); le entrate e gli
  /// altri trasferimenti no.
  Future<List<SpesaPrevista>> elencoSpesePreviste({DateTime? oggi}) async {
    final adesso = oggi ?? DateTime.now();
    final fineMese = DateTime(adesso.year, adesso.month + 1, 0);
    final tuttiConti = await select(conti).get();
    final fuori = {
      for (final c in tuttiConti)
        if (c.fuoriBudget) c.id,
    };
    final nomiConti = {for (final c in tuttiConti) c.id: c.nome};
    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    final spese = <SpesaPrevista>[];
    for (final r in await select(ricorrenze).get()) {
      if (r.inPausa) continue;
      if (!ricorrenzaContaComeSpesa(r, fuori)) continue;
      final date = scadenzePreviste(
        inizio: r.inizio,
        frequenza: r.frequenza,
        generate: r.generate,
        oggi: adesso,
        finoA: fineMese,
        fine: r.fine,
      );
      for (final data in date) {
        spese.add(
          SpesaPrevista(
            data: data,
            importo: r.importo,
            conto: nomiConti[r.contoId] ?? '',
            beneficiario: r.beneficiario,
            categoria: nomiCategorie[r.categoriaId],
          ),
        );
      }
    }
    spese.sort((a, b) {
      final perData = a.data.compareTo(b.data);
      return perData != 0 ? perData : a.conto.compareTo(b.conto);
    });
    return spese;
  }

  /// Il saldo previsto dei conti aperti nel budget per [quantiMesi] mesi, da
  /// quello di [oggi]: saldo di oggi, transazioni già nel registro con una
  /// data futura, scadenze da confermare e volte future delle ricorrenti non
  /// in pausa. Un importo variabile vale la media delle ultime
  /// [volteDaMediare] volte della ricorrente; senza precedenti non conta.
  Future<PrevisioneSaldo> previsioneSaldo({
    required int quantiMesi,
    DateTime? oggi,
  }) => transaction(() async {
    final adesso = _soloGiorno(oggi ?? DateTime.now());
    final domani = DateTime(adesso.year, adesso.month, adesso.day + 1);
    final fine = DateTime(adesso.year, adesso.month + quantiMesi, 0);
    final previsti = {
      for (final s in await saldiConti())
        if (!s.conto.fuoriBudget) s.conto.id: s,
    };

    final movimenti = <MovimentoPrevisto>[];
    final futuri = <String, int>{};
    final registrate = await (select(
      transazioni,
    )..where((t) => t.data.dalGiorno(domani))).get();
    final nomiConti = {for (final c in await select(conti).get()) c.id: c.nome};
    final nomiCategorie = {
      for (final c in await select(categorie).get()) c.id: c.nome,
    };
    // I due conti di ogni trasferimento, per scrivere l'altro.
    final contiTrasferimento = <String, Set<String>>{};
    // Un trasferimento è interno se anche l'altra metà è su un conto previsto.
    final metaPreviste = <String, int>{};
    for (final t in registrate) {
      if (t.trasferimentoId case final id?) {
        (contiTrasferimento[id] ??= {}).add(t.contoId);
      }
      final id = t.trasferimentoId;
      if (id == null || !previsti.containsKey(t.contoId)) continue;
      metaPreviste[id] = (metaPreviste[id] ?? 0) + 1;
    }
    for (final t in registrate) {
      futuri[t.contoId] = (futuri[t.contoId] ?? 0) + t.importo;
      movimenti.add(
        MovimentoPrevisto(
          data: t.data,
          contoId: t.contoId,
          importo: t.importo,
          interno: (metaPreviste[t.trasferimentoId] ?? 0) > 1,
          nome: t.beneficiario ?? nomiCategorie[t.categoriaId],
          trasferimento: t.trasferimentoId != null,
          altroConto:
              nomiConti[contiTrasferimento[t.trasferimentoId]
                  ?.where((c) => c != t.contoId)
                  .firstOrNull],
        ),
      );
    }

    final attese = <String, List<DateTime>>{};
    for (final s in await select(scadenzeInAttesa).get()) {
      (attese[s.ricorrenzaId] ??= []).add(s.data);
    }
    final stimate = <String>[];
    final senzaImporto = <String>[];
    for (final riga in await elencoRicorrenze()) {
      final r = riga.ricorrenza;
      final da = previsti.containsKey(r.contoId);
      final a = previsti.containsKey(r.versoContoId);
      if (!da && !a) continue;
      final volte = [
        for (final data in attese[r.id] ?? const <DateTime>[])
          (data, OriginePrevista.daConfermare),
        if (!r.inPausa)
          for (final s in scadenzeDovute(
            inizio: r.inizio,
            frequenza: r.frequenza,
            generate: r.generate,
            oggi: fine,
            fine: r.fine,
          ))
            (s.data, OriginePrevista.ricorrente),
      ];
      if (volte.isEmpty) continue;
      var importo = r.importo;
      if (importo == 0) {
        final nome = [
          r.beneficiario,
          riga.categoria,
          riga.versoConto,
          riga.conto,
        ].firstWhere((n) => n != null && n.isNotEmpty, orElse: () => '')!;
        importo = await _importoStimato(r, adesso);
        (importo == 0 ? senzaImporto : stimate).add(nome);
        if (importo == 0) continue;
      }
      final trasferimento = r.tipo == TipoMovimento.trasferimento;
      final nome = r.beneficiario ?? riga.categoria;
      final stimato = r.importo == 0;
      for (final (data, origine) in volte) {
        if (da) {
          movimenti.add(
            MovimentoPrevisto(
              data: data,
              contoId: r.contoId,
              importo: r.tipo == TipoMovimento.entrata ? importo : -importo,
              interno: trasferimento && a,
              nome: nome,
              trasferimento: trasferimento,
              altroConto: riga.versoConto,
              origine: origine,
              stimato: stimato,
            ),
          );
        }
        if (trasferimento && a) {
          movimenti.add(
            MovimentoPrevisto(
              data: data,
              contoId: r.versoContoId!,
              importo: importo,
              interno: da,
              nome: nome,
              trasferimento: true,
              altroConto: riga.conto,
              origine: origine,
              stimato: stimato,
            ),
          );
        }
      }
    }
    return calcolaPrevisione(
      oggi: adesso,
      quantiMesi: quantiMesi,
      conti: [
        for (final s in previsti.values)
          ContoDaPrevedere(
            id: s.conto.id,
            nome: s.conto.nome,
            saldo: s.saldo - (futuri[s.conto.id] ?? 0),
            avvisa: s.conto.tipo != TipoConto.cartaDiCredito,
          ),
      ],
      movimenti: movimenti,
      stimate: stimate,
      senzaImporto: senzaImporto,
    );
  });

  /// Le volte che chiederanno una conferma, da quelle già in attesa a quelle
  /// dei prossimi [giorni] giorni. Con l'importo dalla banca si aspetta che la
  /// banca lo porti: conta il giorno in cui non lo si aspetta più
  /// ([giorniAbbinamento] dopo la scadenza).
  Future<List<({DateTime giorno, String nome})>> volteDaConfermare({
    required DateTime oggi,
    required int giorni,
  }) => transaction(() async {
    final attese = await select(scadenzeInAttesa).get();
    final volte = <({DateTime giorno, String nome})>[];
    for (final riga in await elencoRicorrenze()) {
      final r = riga.ricorrenza;
      final ritardo = r.importoDaBanca ? giorniAbbinamento : 0;
      final date = [
        for (final s in attese)
          if (s.ricorrenzaId == r.id) s.data,
        if (!r.inPausa && !_entraDaSola(r))
          for (final s in scadenzeDovute(
            inizio: r.inizio,
            frequenza: r.frequenza,
            generate: r.generate,
            oggi: DateTime(oggi.year, oggi.month, oggi.day + giorni),
            fine: r.fine,
          ))
            s.data,
      ];
      final nome =
          r.beneficiario ?? riga.categoria ?? riga.versoConto ?? riga.conto;
      for (final d in date) {
        volte.add((
          giorno: DateTime(d.year, d.month, d.day + ritardo),
          nome: nome,
        ));
      }
    }
    return volte;
  });

  /// Quanto vale di solito la ricorrente a importo variabile [r]: la media
  /// delle sue ultime [volteDaMediare] transazioni con un importo, fino a
  /// [oggi]; zero se non ce ne sono (o se il segno è l'opposto).
  Future<int> _importoStimato(Ricorrenza r, DateTime oggi) async {
    final uscita = r.tipo != TipoMovimento.entrata;
    final ultime =
        await (select(transazioni)
              ..where(
                (t) =>
                    t.ricorrenzaId.equals(r.id) &
                    t.data.primaDelGiorno(
                      DateTime(oggi.year, oggi.month, oggi.day + 1),
                    ) &
                    (uscita
                        ? t.importo.isSmallerThanValue(0)
                        : t.importo.isBiggerThanValue(0)),
              )
              ..orderBy([
                (t) =>
                    OrderingTerm(expression: t.data, mode: OrderingMode.desc),
                (t) => OrderingTerm(expression: t.id),
              ])
              ..limit(volteDaMediare))
            .get();
    if (ultime.isEmpty) return 0;
    return mediaImporti([for (final t in ultime) t.importo.abs()]);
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
