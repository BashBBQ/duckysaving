// SPDX-License-Identifier: GPL-3.0-or-later
part of 'modulo_transazione.dart';

extension _CampiModulo on _ModuloTransazioneState {
  List<Widget> _campi(_DatiModulo dati, DatabaseDuckySaving db) {
    const spazio = SizedBox(height: 16);
    final altriConti = [
      for (final s in dati.conti)
        if (s.conto.id != _contoId) s.conto,
    ];
    if (_versoContoId == _contoId) _versoContoId = null;

    return [
      SegmentedButton<TipoTransazione>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: TipoTransazione.uscita,
            label: Text(context.l.tipoUscita),
          ),
          ButtonSegment(
            value: TipoTransazione.entrata,
            label: Text(context.l.tipoEntrata),
          ),
          ButtonSegment(
            value: TipoTransazione.trasferimento,
            label: Text(context.l.tipoTrasferimento),
          ),
        ],
        selected: {_tipo},
        onSelectionChanged: (s) => _aggiorna(() {
          _tipo = s.first;
          _categoriaId = null;
          _meseSuccessivo = false;
        }),
      ),
      spazio,
      CampoConOperatori(
        controller: _importo,
        builder: (tastiera) => TextFormField(
          key: const Key('importo'),
          controller: _importo,
          autofocus: _t == null,
          // A destra, come una calcolatrice: il cursore sta subito dopo il
          // valore (o il suggerimento 0,00) e non a metà del campo.
          textAlign: TextAlign.end,
          keyboardType: tastiera,
          style: stile(dimensione: 48, peso: 700, titolo: true, cifre: true),
          decoration: InputDecoration(
            labelText: context.l.importoInEuro,
            hintText: formattaImporto(0),
            helperText: context.l.vuotoPerPromemoria,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            floatingLabelAlignment: FloatingLabelAlignment.center,
          ),
          validator: (t) => validaImporto(context, t, facoltativo: true),
          onChanged: (_) => _aggiorna(() {}),
          // Primo Invio: calcola; Invio senza calcoli in sospeso: salva.
          onEditingComplete: () {},
          onFieldSubmitted: (_) => _aggiorna(
            () => invioImporto(context, _importo, salva: () => _salva(db)),
          ),
        ),
      ),
      spazio,
      if (_tipo != TipoTransazione.trasferimento) ...[
        _campoBeneficiario(dati, db),
        spazio,
        if (_parti == null) ...[
          // Accanto al menu, per non allungare il modulo.
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: ValueKey('categoria-$_tipo-$_versioneCategoria'),
                  initialValue: valoreCategoria(_categoriaId, _meseSuccessivo),
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.l.categoria),
                  items: [
                    if (_tipo == TipoTransazione.entrata)
                      ...vociDaAssegnare(context.l),
                    for (final (g, c) in dati.categorie)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text('${g.nome}: ${c.nome}'),
                      ),
                  ],
                  // Un promemoria senza importo può restare senza categoria.
                  validator: (v) =>
                      _tipo == TipoTransazione.uscita &&
                          v == null &&
                          _centesimi != 0
                      ? context.l.sceltaCategoria
                      : null,
                  onChanged: (v) => _aggiorna(() {
                    final scelta = daValoreCategoria(v);
                    _categoriaId = scelta.categoriaId;
                    _meseSuccessivo = scelta.meseSuccessivo;
                  }),
                ),
              ),
              if (_divisibile(dati))
                IconButton(
                  key: const Key('dividi'),
                  tooltip: context.l.dividiTraCategorie,
                  icon: const Icon(Icons.call_split),
                  onPressed: () => _aggiorna(_dividi),
                ),
            ],
          ),
          if (_categoriaId != null)
            _disponibile(
              dati.budget.voce(_categoriaId!),
              dati.categorie.firstWhere((r) => r.$2.id == _categoriaId).$2.nome,
            ),
          if (_tipo == TipoTransazione.entrata && _categoriaId == null)
            avvisoMeseBudget(context.l, _data, _meseSuccessivo),
        ] else
          ..._editorParti(dati, db),
        spazio,
      ],
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _contoId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _tipo == TipoTransazione.trasferimento
                    ? context.l.dalConto
                    : context.l.conto,
              ),
              items: [
                for (final s in dati.conti)
                  DropdownMenuItem(
                    value: s.conto.id,
                    child: Text(s.conto.nome, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => _aggiorna(() => _contoId = v),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: _scegliData,
              child: InputDecorator(
                decoration: InputDecoration(labelText: context.l.data),
                child: Text(dataCompleta(_data)),
              ),
            ),
          ),
        ],
      ),
      if (_tipo == TipoTransazione.trasferimento) ...[
        spazio,
        DropdownButtonFormField<String>(
          key: ValueKey('verso-$_contoId'),
          initialValue: _versoContoId,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.l.versoIlConto),
          items: [
            for (final c in altriConti)
              DropdownMenuItem(value: c.id, child: Text(c.nome)),
          ],
          validator: (v) => v == null ? context.l.scegliContoArrivo : null,
          onChanged: (v) => _aggiorna(() => _versoContoId = v),
        ),
      ],
      if (_puoRipetere) ...[
        spazio,
        DropdownButtonFormField<Frequenza?>(
          key: const Key('ripeti'),
          initialValue: _ripeti,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.l.ripeti),
          items: [
            DropdownMenuItem(value: null, child: Text(context.l.nonSiRipete)),
            // "Una volta sola" qui sarebbe la transazione stessa.
            for (final f in Frequenza.values)
              if (f != Frequenza.unaVolta)
                DropdownMenuItem(
                  value: f,
                  child: Text(nomeFrequenza(context.l, f)),
                ),
          ],
          onChanged: (v) => _aggiorna(() => _ripeti = v),
        ),
        if (_ripeti != null) ...[
          const SizedBox(height: 8),
          InterruttoreAutomatica(
            valore: _automatica,
            onChanged: (v) => _aggiorna(() => _automatica = v),
          ),
          Text(
            _automatica
                ? context.l.prossimeVolteAutomatiche
                : context.l.prossimeVolteDaConfermare,
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          ),
        ],
      ],
      spazio,
      TextFormField(
        controller: _nota,
        // Il primo Invio conferma la nota (il fuoco resta), il secondo salva.
        onEditingComplete: () {},
        onFieldSubmitted: (_) => _invioTesto(_nota, () => _salva(db)),
        decoration: InputDecoration(labelText: context.l.notaFacoltativa),
      ),
      const SizedBox(height: 24),
      SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: _salvataggio ? null : () => _salva(db),
          child: Text(
            _t == null ? context.l.salvaTransazione : context.l.salvaModifiche,
          ),
        ),
      ),
    ];
  }

  bool _fuoriBudget(_DatiModulo dati) =>
      dati.conti.any((s) => s.conto.id == _contoId && s.conto.fuoriBudget);

  /// Non si dividono i saldi iniziali e le transazioni dei conti fuori budget.
  bool _divisibile(_DatiModulo dati) =>
      !(_t?.saldoIniziale ?? false) && !_fuoriBudget(dati);
}
