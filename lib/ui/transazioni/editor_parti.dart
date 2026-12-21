// SPDX-License-Identifier: GPL-3.0-or-later
part of 'modulo_transazione.dart';

extension _EditorParti on _ModuloTransazioneState {
  List<Widget> _editorParti(_DatiModulo dati, DatabaseDuckySaving db) {
    final parti = _parti!;
    final resto = _resto;
    String euro(int c) => formattaImporto(c, conValuta: true);
    return [
      Row(
        children: [
          Expanded(
            child: Text(context.l.divisaTraCategorie, style: stile(peso: 700)),
          ),
          TextButton(
            key: const Key('non-dividere'),
            onPressed: () =>
                _aggiorna(() => _riunisci(parti.firstOrNull?.categoriaId)),
            child: Text(context.l.nonDividere),
          ),
        ],
      ),
      for (final (i, p) in parti.indexed)
        Padding(
          key: p.chiave,
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: Key('parte-categoria-$i'),
                      initialValue:
                          dati.categorie.any((r) => r.$2.id == p.categoriaId)
                          ? p.categoriaId
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.l.categoriaParte(i + 1),
                      ),
                      items: [
                        for (final (g, c) in dati.categorie)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text('${g.nome}: ${c.nome}'),
                          ),
                      ],
                      validator: (v) =>
                          v == null ? context.l.sceltaCategoria : null,
                      onChanged: (v) => _aggiorna(() => p.categoriaId = v),
                    ),
                  ),
                  IconButton(
                    key: Key('togli-parte-$i'),
                    tooltip: context.l.togliParte(i + 1),
                    icon: const Icon(Icons.close),
                    onPressed: () => _togliParte(p),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              CampoConOperatori(
                controller: p.importo,
                builder: (tastiera) => TextFormField(
                  key: Key('parte-importo-$i'),
                  controller: p.importo,
                  textAlign: TextAlign.end,
                  keyboardType: tastiera,
                  style: stile(cifre: true, peso: 600),
                  decoration: InputDecoration(
                    labelText: context.l.importoParte(i + 1),
                    hintText: formattaImporto(0),
                    prefixIcon: resto > 0 && p.importo.text.trim().isEmpty
                        ? IconButton(
                            key: Key('parte-resto-$i'),
                            tooltip: context.l.mettiQuiResto,
                            icon: const Icon(Icons.keyboard_double_arrow_right),
                            onPressed: () =>
                                p.importo.text = formattaImporto(resto),
                          )
                        : null,
                  ),
                  validator: (t) {
                    final errore = validaImporto(
                      context,
                      t,
                      ammettiZero: false,
                    );
                    if (errore != null) return errore;
                    return calcolaImporto(t!) < 0
                        ? context.l.importoSenzaMeno
                        : null;
                  },
                  onEditingComplete: () {},
                  onFieldSubmitted: (_) => _aggiorna(
                    () => invioImporto(
                      context,
                      p.importo,
                      salva: () => _salva(db),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('aggiungi-parte'),
          onPressed: () => _aggiorna(
            () => parti.add(
              _nuovaParte(importo: resto > 0 ? formattaImporto(resto) : ''),
            ),
          ),
          icon: const Icon(Icons.add, size: 18),
          label: Text(context.l.aggiungiParte),
        ),
      ),
      FormField<void>(
        validator: (_) {
          if (_fuoriBudget(dati)) {
            return context.l.divisioneFuoriBudget;
          }
          if ((_centesimi ?? 0) == 0) {
            return context.l.divisioneServeTotale;
          }
          if (parti.length < 2) return context.l.servonoDueParti;
          return _resto == 0 ? null : context.l.sommaPartiDiversa;
        },
        builder: (campo) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              resto > 0
                  ? context.l.restoDaAssegnare(euro(resto))
                  : resto < 0
                  ? context.l.partiSuperanoTotale(euro(-resto))
                  : context.l.sommaPartiUguale,
              key: const Key('resto-parti'),
              style: stile(
                peso: 600,
                cifre: true,
                colore: resto == 0 ? Colori.testoTenue : null,
              ),
            ),
            if (campo.errorText case final errore?)
              Text(
                errore,
                style: stile(
                  dimensione: 12,
                  colore: Theme.of(campo.context).colorScheme.error,
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _disponibile(VoceBudget? voce, String nomeCategoria) {
    if (voce == null) return const SizedBox.shrink();
    final importo = _centesimi?.abs() ?? 0;
    // Modificando, il disponibile comprende già la transazione com'era.
    final t = _t;
    final stessoMese =
        t != null &&
        t.trasferimentoId == null &&
        Mese.di(t.data) == Mese.di(_data);
    final giaContata = !stessoMese
        ? 0
        : _eraDivisa
        ? _quoteOriginali[_categoriaId] ?? 0
        : t.categoriaId == _categoriaId
        ? t.importo
        : 0;
    final dopo =
        voce.disponibile -
        giaContata +
        (_tipo == TipoTransazione.uscita ? -importo : importo);
    final descrizione = t != null
        ? context.l.dopoLaModifica
        : _tipo == TipoTransazione.uscita
        ? context.l.dopoQuestaSpesa
        : context.l.dopoQuestaEntrata;
    final base = context.l.disponibileInCategoria(
      nomeCategoria,
      Mese.di(_data).nome,
      formattaImporto(voce.disponibile, conValuta: true),
    );
    // Il «dopo» si mostra solo se cambia qualcosa.
    final testo = dopo == voce.disponibile
        ? base
        : context.l.disponibileDopo(
            base,
            descrizione,
            formattaImporto(dopo, conValuta: true),
          );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        testo,
        style: stile(
          dimensione: 13,
          peso: 500,
          colore: coloriDisponibile(dopo).testo,
        ),
      ),
    );
  }
}
