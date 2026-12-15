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
  final assegnato = TextEditingController(
    text: formattaImporto(voce.assegnato),
  );
  final nomeCategoria = TextEditingController(text: categoria.nome);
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
    azione: 'Salva',
    // Le transazioni che formano lo speso del mese; sul telefono è l'unico
    // modo per vederle dal Budget.
    altraAzione: TextButton(
      onPressed: () => mostraSpeseCategoria(context, categoria, mese),
      child: Text('Spese (${formattaImporto(voce.speso, conValuta: true)})'),
    ),
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const Key('nome-categoria'),
          controller: nomeCategoria,
          decoration: const InputDecoration(labelText: 'Nome'),
          validator: (t) =>
              t == null || t.trim().isEmpty ? 'Scrivi un nome' : null,
        ),
        const SizedBox(height: 8),
        CampoConOperatori(
          controller: assegnato,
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
              labelText: 'Assegnato a ${mese.nome}',
              suffixText: '€',
            ),
            validator: (t) => validaImporto(t, base: voce.assegnato),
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
                  '${nomeRiferimento(r)}: ${formattaImporto(importo, conValuta: true)}',
                ),
                onPressed: () => assegnato.text = formattaImporto(importo),
              ),
            if (voce.speso > 0)
              ActionChip(
                label: Text(
                  'Come lo speso: ${formattaImporto(voce.speso, conValuta: true)}',
                ),
                onPressed: () => assegnato.text = formattaImporto(voce.speso),
              ),
          ],
        ),
        _spazio,
        Text(
          'Se la categoria chiude il mese in negativo',
          style: stile(peso: 600),
        ),
        RadioGroup<GestioneSforamento>(
          groupValue: sforamento,
          onChanged: (v) => aggiorna(() => sforamento = v!),
          child: const Column(
            children: [
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: GestioneSforamento.daAssegnare,
                title: Text('Sottrai da "Da assegnare" del mese successivo'),
                subtitle: Text('La categoria riparte da zero'),
              ),
              RadioListTile(
                contentPadding: EdgeInsets.zero,
                value: GestioneSforamento.categoria,
                title: Text(
                  'Sottrai dal disponibile della categoria del mese successivo',
                ),
                subtitle: Text('La categoria parte in negativo'),
              ),
            ],
          ),
        ),
        SwitchListTile(
          key: const Key('spesa-fissa'),
          contentPadding: EdgeInsets.zero,
          title: Text('Spesa fissa', style: stile(peso: 600)),
          subtitle: const Text(
            'Affitto, rate, bollette: restano fuori dai colori del '
            'calendario dei giorni nel Report',
          ),
          value: spesaFissa,
          onChanged: (v) => aggiorna(() => spesaFissa = v),
        ),
        _spazio,
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Obiettivo di risparmio', style: stile(peso: 600)),
          subtitle: const Text('Una somma da accumulare nella categoria'),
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
              decoration: const InputDecoration(
                labelText: 'Totale da raggiungere',
                suffixText: '€',
              ),
              validator: (t) {
                final errore = validaImporto(t, ammettiZero: false);
                if (errore != null) return errore;
                return calcolaImporto(t!) < 0
                    ? 'Il totale deve essere positivo'
                    : null;
              },
              onChanged: (_) => aggiorna(() {}),
            ),
          ),
          _spazio,
          DropdownButtonFormField<int?>(
            key: const Key('scadenza'),
            initialValue: scadenza,
            decoration: const InputDecoration(labelText: 'Entro (facoltativo)'),
            menuMaxHeight: 320,
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Nessuna scadenza'),
              ),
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
                disponibile: voce.disponibile,
              );
              final testo = s.raggiunto
                  ? 'Obiettivo già raggiunto.'
                  : o.scadenza == null
                  ? 'Mancano ${formattaImporto(s.mancante, conValuta: true)}.'
                  : 'Servono ${formattaImporto(s.quotaMensile!, conValuta: true)} '
                        'al mese da ${mese.nome} a ${o.scadenza!.nome}.';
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
            label: const Text('Nascondi categoria'),
            onPressed: () async {
              if (voce.disponibile != 0) {
                _avviso(
                  context,
                  'Nella categoria ci sono '
                  '${formattaImporto(voce.disponibile, conValuta: true)}: '
                  'portali a zero (spostali in un\'altra categoria) prima di '
                  'nasconderla.',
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
                    content: Text(
                      'Prima di nascondere ${categoria.nome} metti in pausa, '
                      'sposta in un\'altra categoria o elimina le ricorrenti '
                      'attive. Quelle in pausa o concluse non contano.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Chiudi'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Vedi ricorrenti'),
                      ),
                    ],
                  ),
                );
                if (vedi == true && context.mounted) {
                  await mostraRicorrentiCategoria(context, categoria);
                }
              } on OperazioneNonConsentita catch (e) {
                if (context.mounted) _avviso(context, e.messaggio);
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
      await stato.db.assegna(
        categoria.id,
        mese,
        calcolaImporto(assegnato.text, base: voce.assegnato),
      );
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
  const nuovoGruppo = '';
  var gruppoId = gruppi.isEmpty ? nuovoGruppo : gruppi.first.gruppo.id;
  final nome = TextEditingController();
  final nomeGruppo = TextEditingController();
  final categorieTotali = gruppi.fold(0, (s, g) => s + g.categorie.length);
  return _dialogo(
    context,
    titolo: 'Nuova categoria',
    azione: 'Crea',
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: nome,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nome'),
          validator: (t) => (t ?? '').trim().isEmpty ? 'Scrivi un nome' : null,
        ),
        _spazio,
        DropdownButtonFormField<String>(
          initialValue: gruppoId,
          decoration: const InputDecoration(labelText: 'Gruppo'),
          items: [
            for (final g in gruppi)
              DropdownMenuItem(value: g.gruppo.id, child: Text(g.gruppo.nome)),
            const DropdownMenuItem(
              value: nuovoGruppo,
              child: Text('Nuovo gruppo…'),
            ),
          ],
          onChanged: (v) => aggiorna(() => gruppoId = v!),
        ),
        if (gruppoId == nuovoGruppo) ...[
          _spazio,
          TextFormField(
            controller: nomeGruppo,
            decoration: const InputDecoration(
              labelText: 'Nome del nuovo gruppo',
            ),
            validator: (t) =>
                (t ?? '').trim().isEmpty ? 'Scrivi un nome' : null,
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
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        'Categorie nascoste',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      content: SizedBox(
        width: 400,
        child: Osserva<List<(GruppoCategorie, Categoria)>>(
          carica: (db) => db.categorieNascoste(),
          builder: (c, nascoste) => nascoste.isEmpty
              ? const Text('Nessuna categoria nascosta.')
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
                            child: const Text('Ripristina'),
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
          child: const Text('Chiudi'),
        ),
      ],
    ),
  );
}

/// Menu del gruppo nel Budget: rinomina ed elimina.
class MenuGruppo extends StatelessWidget {
  const MenuGruppo({
    super.key,
    required this.gruppo,
    this.colore = Colori.testoTenue,
  });

  final GruppoCategorie gruppo;
  final Color colore;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Gruppo ${gruppo.nome}',
    icon: Icon(Icons.more_vert, color: colore, size: 20),
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'rinomina', child: Text('Rinomina gruppo')),
      PopupMenuItem(value: 'elimina', child: Text('Elimina gruppo')),
    ],
    onSelected: (v) => v == 'rinomina'
        ? mostraRinominaGruppo(context, gruppo)
        : mostraEliminaGruppo(context, gruppo),
  );
}

Future<void> mostraRinominaGruppo(
  BuildContext context,
  GruppoCategorie gruppo,
) {
  final db = StatoApp.leggi(context).db;
  final nome = TextEditingController(text: gruppo.nome);
  return _dialogo(
    context,
    titolo: 'Rinomina gruppo',
    azione: 'Salva',
    contenuto: (context, aggiorna) => TextFormField(
      controller: nome,
      autofocus: true,
      decoration: const InputDecoration(labelText: 'Nome'),
      validator: (t) => (t ?? '').trim().isEmpty ? 'Scrivi un nome' : null,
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
  if (movimenti > 0 && altre.isEmpty) {
    _avviso(
      context,
      'Non c\'è un\'altra categoria dove spostare i movimenti di ${gruppo.nome}.',
    );
    return;
  }
  String? destinazione = altre.firstOrNull?.$2.id;
  await _dialogo(
    context,
    titolo: 'Elimina gruppo',
    azione: 'Elimina',
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          movimenti == 0
              ? 'Il gruppo ${gruppo.nome} e le sue categorie vengono eliminati. '
                    'Non hanno movimenti.'
              : 'Il gruppo ${gruppo.nome} e le sue categorie vengono eliminati. '
                    'Transazioni, importi assegnati e ricorrenze delle sue '
                    'categorie passano alla categoria che scegli qui sotto.',
        ),
        if (movimenti > 0) ...[
          _spazio,
          DropdownButtonFormField<String>(
            initialValue: destinazione,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Sposta i movimenti in',
            ),
            items: [
              for (final (g, c) in altre)
                DropdownMenuItem(
                  value: c.id,
                  child: Text(
                    '${g.nome} › ${c.nome}',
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
        if (context.mounted) _avviso(context, e.messaggio);
      }
    },
  );
}
