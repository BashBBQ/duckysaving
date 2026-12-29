// SPDX-License-Identifier: GPL-3.0-or-later
part of '../dialoghi.dart';

/// Assegnato di [voce] nel suo mese e gestione dello sforamento di una
/// categoria. Senza [meseScelto] il mese è quello mostrato.
Future<void> mostraAzioniCategoria(
  BuildContext context,
  Categoria categoria,
  VoceBudget voce, {
  Mese? meseScelto,
}) async {
  final stato = StatoApp.leggi(context);
  final mese = meseScelto ?? stato.mese;
  final proposte = {
    for (final r in RiferimentoAssegnazione.values)
      r: (await stato.db.proposteDaStorico(
        [categoria.id],
        mese,
        r,
      ))[categoria.id]!,
  };
  if (!context.mounted) return;
  final l = AppLocalizations.of(context);
  final assegnato = TextEditingController(
    text: formattaImporto(voce.assegnato),
  );
  final nomeCategoria = TextEditingController(text: categoria.nome);
  // "+10", "-10" e simili: si ricorda anche dopo che Invio ha scritto il risultato,
  // per rifare il conto sull'assegnato del momento del salvataggio.
  String? relativo;
  assegnato.addListener(() {
    final testo = assegnato.text.trim();
    if (parteDalValore(testo)) {
      relativo = testo;
    } else if (relativo != null) {
      try {
        if (calcolaImporto(testo) ==
            calcolaImporto(relativo!, base: voce.assegnato)) {
          return;
        }
      } on ImportoNonValido {
        // Si sta scrivendo altro.
      }
      relativo = null;
    }
  });
  var sforamento = categoria.sforamento;
  var spesaFissa = categoria.spesaFissa;
  var conObiettivo = categoria.obiettivoImporto != null;
  final importoObiettivo = TextEditingController(
    text: categoria.obiettivoImporto == null
        ? ''
        : formattaImporto(categoria.obiettivoImporto!),
  );
  int? scadenza = categoria.obiettivoScadenza;
  // Scadenze proposte: dal mese mostrato a cinque anni dopo, più quella già
  // salvata se è passata.
  final mesiScadenza = <Mese>[
    if (scadenza != null && Mese.daChiave(scadenza) < mese)
      Mese.daChiave(scadenza),
    for (var m = mese, i = 0; i < 60; m = m.successivo, i++) m,
  ];

  Obiettivo? obiettivoInserito() {
    if (!conObiettivo) return null;
    try {
      final importo = calcolaImporto(importoObiettivo.text);
      if (importo <= 0) return null;
      return Obiettivo(
        importo: importo,
        scadenza: scadenza == null ? null : Mese.daChiave(scadenza!),
      );
    } on ImportoNonValido {
      return null;
    }
  }

  return _dialogo(
    context,
    titolo: categoria.nome,
    azione: l.salva,
    // Le transazioni che formano lo speso del mese; sul telefono è l'unico
    // modo per vederle dal Budget.
    altraAzione: TextButton(
      onPressed: () => mostraSpeseCategoria(context, categoria, mese),
      child: Text(l.spese(formattaImporto(voce.speso, conValuta: true))),
    ),
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const Key('nome-categoria'),
          controller: nomeCategoria,
          decoration: InputDecoration(labelText: l.nome),
          validator: (t) => t == null || t.trim().isEmpty ? l.scriviNome : null,
        ),
        const SizedBox(height: 8),
        CampoConOperatori(
          controller: assegnato,
          parteDalValore: true,
          builder: (tastiera) => TextFormField(
            key: const Key('assegnato'),
            controller: assegnato,
            autofocus: true,
            // Primo Invio: calcola; Invio senza calcoli in sospeso: salva.
            onEditingComplete: () {},
            onFieldSubmitted: (_) =>
                invioImporto(context, assegnato, base: voce.assegnato),
            keyboardType: tastiera,
            decoration: InputDecoration(
              labelText: l.assegnatoA(mese.nome),
              suffixText: '€',
            ),
            validator: (t) => validaImporto(context, t, base: voce.assegnato),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: r, value: importo) in proposte.entries)
              ActionChip(
                label: Text(
                  l.rifChip(
                    nomeRiferimento(l, r),
                    formattaImporto(importo, conValuta: true),
                  ),
                ),
                onPressed: () => assegnato.text = formattaImporto(importo),
              ),
            if (voce.speso > 0)
              ActionChip(
                label: Text(
                  l.comeLoSpesoChip(
                    formattaImporto(voce.speso, conValuta: true),
                  ),
                ),
                onPressed: () => assegnato.text = formattaImporto(voce.speso),
              ),
          ],
        ),
        _spazio,
        Text(l.seCategoriaNegativo, style: stile(peso: 600)),
        RadioGroup<GestioneSforamento>(
          groupValue: sforamento,
          onChanged: (v) => aggiorna(() => sforamento = v!),
          child: Column(
            children: [
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: GestioneSforamento.daAssegnare,
                title: Text(l.sforamentoDaAssegnare),
                subtitle: Text(l.sforamentoDaAssegnareSub),
              ),
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: GestioneSforamento.categoria,
                title: Text(l.sforamentoCategoria),
                subtitle: Text(l.sforamentoCategoriaSub),
              ),
            ],
          ),
        ),
        SwitchListTile(
          key: const Key('spesa-fissa'),
          contentPadding: EdgeInsets.zero,
          title: Text(l.spesaFissa, style: stile(peso: 600)),
          subtitle: Text(l.spesaFissaSpiega),
          value: spesaFissa,
          onChanged: (v) => aggiorna(() => spesaFissa = v),
        ),
        _spazio,
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.obiettivoRisparmio, style: stile(peso: 600)),
          subtitle: Text(l.obiettivoRisparmioSub),
          value: conObiettivo,
          onChanged: (v) => aggiorna(() => conObiettivo = v),
        ),
        if (conObiettivo) ...[
          const SizedBox(height: 8),
          CampoConOperatori(
            controller: importoObiettivo,
            builder: (tastiera) => TextFormField(
              key: const Key('obiettivo'),
              controller: importoObiettivo,
              keyboardType: tastiera,
              decoration: InputDecoration(
                labelText: l.totaleDaRaggiungere,
                suffixText: '€',
              ),
              validator: (t) {
                final errore = validaImporto(context, t, ammettiZero: false);
                if (errore != null) return errore;
                return calcolaImporto(t!) < 0 ? l.totalePositivo : null;
              },
              onChanged: (_) => aggiorna(() {}),
            ),
          ),
          _spazio,
          DropdownButtonFormField<int?>(
            key: const Key('scadenza'),
            initialValue: scadenza,
            decoration: InputDecoration(labelText: l.entroFacoltativo),
            menuMaxHeight: 320,
            items: [
              DropdownMenuItem(value: null, child: Text(l.nessunaScadenza)),
              for (final m in mesiScadenza)
                DropdownMenuItem(value: m.chiave, child: Text(m.nome)),
            ],
            onChanged: (v) => aggiorna(() => scadenza = v),
          ),
          Builder(
            builder: (context) {
              final o = obiettivoInserito();
              if (o == null) return const SizedBox.shrink();
              final s = statoObiettivo(
                obiettivo: o,
                mese: mese,
                riportato: voce.riportato,
                attivita: voce.attivita,
                disponibile: voce.disponibile,
              );
              final testo = s.raggiunto
                  ? l.obiettivoRaggiunto
                  : o.scadenza == null
                  ? l.obiettivoMancano(
                      formattaImporto(s.mancante, conValuta: true),
                    )
                  : l.obiettivoServono(
                      formattaImporto(s.quotaMensile!, conValuta: true),
                      (s.quotaDalMeseSuccessivo ? mese.successivo : mese).nome,
                      o.scadenza!.nome,
                    );
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  testo,
                  style: stile(
                    dimensione: 13,
                    peso: 500,
                    colore: Colori.accentoScuro,
                  ),
                ),
              );
            },
          ),
        ],
        _spazio,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('nascondi-categoria'),
            icon: const Icon(Icons.visibility_off_outlined, size: 18),
            label: Text(l.nascondiCategoria),
            onPressed: () async {
              if (voce.disponibile != 0) {
                _avviso(
                  context,
                  l.nascondiDisponibile(
                    formattaImporto(voce.disponibile, conValuta: true),
                  ),
                );
                return;
              }
              final navigatore = Navigator.of(context);
              try {
                await stato.db.impostaNascosta(categoria.id, true);
                navigatore.pop();
              } on CategoriaConRicorrenti catch (e) {
                if (!context.mounted) return;
                final vedi = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text('${e.messaggio}.'),
                    content: Text(l.nascondiConRicorrenti(categoria.nome)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: Text(l.chiudi),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: Text(l.vediRicorrenti),
                      ),
                    ],
                  ),
                );
                if (vedi == true && context.mounted) {
                  await mostraRicorrentiCategoria(context, categoria);
                }
              } on OperazioneNonConsentita catch (e) {
                if (context.mounted) {
                  _avviso(context, e.testo(AppLocalizations.of(context)));
                }
              }
            },
          ),
        ),
      ],
    ),
    conferma: () async {
      final nuovoNome = nomeCategoria.text.trim();
      if (nuovoNome != categoria.nome) {
        await stato.db.rinominaCategoria(categoria.id, nuovoNome);
      }
      final obiettivo = obiettivoInserito();
      if (obiettivo?.importo != categoria.obiettivoImporto ||
          obiettivo?.scadenza?.chiave != categoria.obiettivoScadenza) {
        await stato.db.impostaObiettivo(categoria.id, obiettivo);
      }
      // Solo se cambiato qui: un altro dispositivo può averlo aggiornato.
      final nuovo = calcolaImporto(assegnato.text, base: voce.assegnato);
      if (nuovo != voce.assegnato) {
        await stato.db.assegna(
          categoria.id,
          mese,
          relativo == null
              ? nuovo
              : calcolaImporto(
                  relativo!,
                  base: await stato.db.assegnatoDi(categoria.id, mese),
                ),
        );
      }
      if (sforamento != categoria.sforamento) {
        await stato.db.impostaSforamento(categoria.id, sforamento);
      }
      if (spesaFissa != categoria.spesaFissa) {
        await stato.db.impostaSpesaFissa(categoria.id, spesaFissa);
      }
    },
  );
}

/// Nuova categoria in un gruppo esistente o in un gruppo nuovo.
Future<void> mostraNuovaCategoria(
  BuildContext context,
  List<({GruppoCategorie gruppo, List<Categoria> categorie})> gruppi,
) {
  final db = StatoApp.leggi(context).db;
  final l = AppLocalizations.of(context);
  const nuovoGruppo = '';
  var gruppoId = gruppi.isEmpty ? nuovoGruppo : gruppi.first.gruppo.id;
  final nome = TextEditingController();
  final nomeGruppo = TextEditingController();
  final categorieTotali = gruppi.fold(0, (s, g) => s + g.categorie.length);
  return _dialogo(
    context,
    titolo: l.nuovaCategoria,
    azione: l.crea,
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: nome,
          autofocus: true,
          decoration: InputDecoration(labelText: l.nome),
          validator: (t) => (t ?? '').trim().isEmpty ? l.scriviNome : null,
        ),
        _spazio,
        DropdownButtonFormField<String>(
          initialValue: gruppoId,
          decoration: InputDecoration(labelText: l.gruppo),
          items: [
            for (final g in gruppi)
              DropdownMenuItem(value: g.gruppo.id, child: Text(g.gruppo.nome)),
            DropdownMenuItem(
              value: nuovoGruppo,
              child: Text(l.nuovoGruppoPuntini),
            ),
          ],
          onChanged: (v) => aggiorna(() => gruppoId = v!),
        ),
        if (gruppoId == nuovoGruppo) ...[
          _spazio,
          TextFormField(
            controller: nomeGruppo,
            decoration: InputDecoration(labelText: l.nomeNuovoGruppo),
            validator: (t) => (t ?? '').trim().isEmpty ? l.scriviNome : null,
          ),
        ],
      ],
    ),
    conferma: () async {
      var id = gruppoId;
      if (id == nuovoGruppo) {
        id = await db.creaGruppo(nomeGruppo.text.trim(), ordine: gruppi.length);
      }
      await db.creaCategoria(id, nome.text.trim(), ordine: categorieTotali);
    },
  );
}

/// Categorie nascoste: si ripristinano da qui.
Future<void> mostraCategorieNascoste(BuildContext context) {
  final l = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        l.categorieNascoste,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      content: SizedBox(
        width: 400,
        child: Osserva<List<(GruppoCategorie, Categoria)>>(
          carica: (db) => db.categorieNascoste(),
          builder: (c, nascoste) => nascoste.isEmpty
              ? Text(l.nessunaCategoriaNascosta)
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (g, cat) in nascoste)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(cat.nome),
                          subtitle: Text(g.nome),
                          trailing: TextButton(
                            onPressed: () =>
                                StatoApp.leggi(c).db
                                    .impostaNascosta(cat.id, false),
                            child: Text(l.ripristina),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contesto).pop(),
          child: Text(l.chiudi),
        ),
      ],
    ),
  );
}

/// Menu del gruppo nel Budget: rinomina ed elimina.
class MenuGruppo extends StatelessWidget {
  const MenuGruppo({super.key, required this.gruppo, this.colore});

  final GruppoCategorie gruppo;
  final Color? colore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      tooltip: l.gruppoTooltip(gruppo.nome),
      icon: Icon(Icons.more_vert, color: colore ?? Colori.testoTenue, size: 20),
      itemBuilder: (_) => [
        PopupMenuItem(value: 'rinomina', child: Text(l.rinominaGruppo)),
        PopupMenuItem(value: 'elimina', child: Text(l.eliminaGruppo)),
      ],
      onSelected: (v) => v == 'rinomina'
          ? mostraRinominaGruppo(context, gruppo)
          : mostraEliminaGruppo(context, gruppo),
    );
  }
}

Future<void> mostraRinominaGruppo(
  BuildContext context,
  GruppoCategorie gruppo,
) {
  final db = StatoApp.leggi(context).db;
  final l = AppLocalizations.of(context);
  final nome = TextEditingController(text: gruppo.nome);
  return _dialogo(
    context,
    titolo: l.rinominaGruppo,
    azione: l.salva,
    contenuto: (context, aggiorna) => TextFormField(
      controller: nome,
      autofocus: true,
      decoration: InputDecoration(labelText: l.nome),
      validator: (t) => (t ?? '').trim().isEmpty ? l.scriviNome : null,
    ),
    conferma: () async {
      final nuovo = nome.text.trim();
      if (nuovo != gruppo.nome) await db.rinominaGruppo(gruppo.id, nuovo);
    },
  );
}

Future<void> mostraEliminaGruppo(
  BuildContext context,
  GruppoCategorie gruppo,
) async {
  final db = StatoApp.leggi(context).db;
  final movimenti = await db.movimentiDelGruppo(gruppo.id);
  final altre = [
    for (final (g, c) in await db.categorieOrdinate())
      if (g.id != gruppo.id) (g, c),
  ];
  if (!context.mounted) return;
  final l = AppLocalizations.of(context);
  if (movimenti > 0 && altre.isEmpty) {
    _avviso(context, l.nessunaAltraCategoria(gruppo.nome));
    return;
  }
  String? destinazione = altre.firstOrNull?.$2.id;
  await _dialogo(
    context,
    titolo: l.eliminaGruppo,
    azione: l.elimina,
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          movimenti == 0
              ? l.eliminaGruppoSenzaMovimenti(gruppo.nome)
              : l.eliminaGruppoConMovimenti(gruppo.nome),
        ),
        if (movimenti > 0) ...[
          _spazio,
          DropdownButtonFormField<String>(
            initialValue: destinazione,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.spostaMovimentiIn),
            items: [
              for (final (g, c) in altre)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    '${g.nome}: ${c.nome}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => aggiorna(() => destinazione = v),
          ),
        ],
      ],
    ),
    conferma: () async {
      try {
        await db.eliminaGruppo(
          gruppo.id,
          destinazioneId: movimenti > 0 ? destinazione : null,
        );
      } on OperazioneNonConsentita catch (e) {
        if (context.mounted) {
          _avviso(context, e.testo(AppLocalizations.of(context)));
        }
      }
    },
  );
}
