// SPDX-License-Identifier: GPL-3.0-or-later
part of '../dialoghi.dart';

/// Sposta denaro da "Da assegnare" a una categoria.
Future<void> mostraAssegna(
  BuildContext context,
  RiepilogoBudget riepilogo,
  List<(GruppoCategorie, Categoria)> categorie,
) {
  final db = StatoApp.leggi(context).db;
  var categoriaId = categorie.first.$2.id;
  final importo = TextEditingController(
    text: riepilogo.daAssegnare > 0
        ? formattaImporto(riepilogo.daAssegnare)
        : '',
  );
  final l = AppLocalizations.of(context);
  return _dialogo(
    context,
    titolo: l.assegnaTitolo,
    azione: l.assegnaTitolo,
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.assegnaDaAssegnare(
            formattaImporto(riepilogo.daAssegnare, conValuta: true),
          ),
          style: stile(colore: Colori.testoTenue),
        ),
        _spazio,
        DropdownButtonFormField<String>(
          initialValue: categoriaId,
          isExpanded: true,
          decoration: InputDecoration(labelText: l.categoria),
          items: [
            for (final (g, c) in categorie)
              DropdownMenuItem(
                value: c.id,
                child: Text(
                  '${g.nome}: ${c.nome}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => categoriaId = v!,
        ),
        _spazio,
        CampoConOperatori(
          controller: importo,
          builder: (tastiera) => TextFormField(
            controller: importo,
            autofocus: true,
            keyboardType: tastiera,
            decoration: InputDecoration(
              labelText: l.assegnaImportoDaAggiungere,
              suffixText: '€',
            ),
            validator: (t) => validaImporto(context, t, ammettiZero: false),
          ),
        ),
      ],
    ),
    conferma: () async {
      final attuale = await db.assegnatoDi(categoriaId, riepilogo.mese);
      await db.assegna(
        categoriaId,
        riepilogo.mese,
        attuale + calcolaImporto(importo.text),
      );
    },
  );
}

String nomeRiferimento(AppLocalizations l, RiferimentoAssegnazione r) =>
    switch (r) {
      RiferimentoAssegnazione.mesePrecedente => l.rifMesePrecedente,
      RiferimentoAssegnazione.mediaTreMesi => l.rifMediaTreMesi,
    };

/// Menu "assegna come in passato" per un gruppo o per tutte le categorie.
///
/// Con più [mesi] (Budget a più mesi affiancati) il menu propone le due
/// scelte per ciascun mese.
class MenuStorico extends StatelessWidget {
  const MenuStorico({
    super.key,
    required this.categorie,
    required this.ambito,
    this.colore,
    this.mesi,
  });

  final List<Categoria> categorie;

  /// Descrizione per la conferma: "il gruppo Spese fisse", "tutte le categorie".
  final String ambito;
  final Color? colore;

  /// Mesi a cui si può assegnare; `null` per il solo mese mostrato.
  final List<Mese>? mesi;

  @override
  Widget build(BuildContext context) {
    final elenco = mesi;
    final l = AppLocalizations.of(context);
    return PopupMenuButton<(Mese?, RiferimentoAssegnazione)>(
      tooltip: l.storicoTooltip(ambito),
      icon: Icon(Icons.history, color: colore ?? Colori.testoTenue, size: 20),
      itemBuilder: (_) => [
        if (elenco == null || elenco.length < 2)
          for (final r in RiferimentoAssegnazione.values)
            PopupMenuItem(
              value: (elenco?.firstOrNull, r),
              child: Text(nomeRiferimento(l, r)),
            )
        else
          for (final (i, m) in elenco.indexed) ...[
            if (i > 0) const PopupMenuDivider(),
            PopupMenuItem(
              enabled: false,
              height: 32,
              child: Text(titoloMese(m), style: stile(peso: 600)),
            ),
            for (final r in RiferimentoAssegnazione.values)
              PopupMenuItem(value: (m, r), child: Text(nomeRiferimento(l, r))),
          ],
      ],
      onSelected: (scelta) =>
          _confermaStorico(context, categorie, ambito, scelta.$2, scelta.$1),
    );
  }
}

Future<void> _confermaStorico(
  BuildContext context,
  List<Categoria> categorie,
  String ambito,
  RiferimentoAssegnazione riferimento,
  Mese? meseScelto,
) async {
  final stato = StatoApp.leggi(context);
  final mese = meseScelto ?? stato.mese;
  final ids = [for (final c in categorie) c.id];
  final proposte = await stato.db.proposteDaStorico(ids, mese, riferimento);
  if (!context.mounted) return;
  final l = AppLocalizations.of(context);
  final totale = proposte.values.fold(0, (s, v) => s + v);
  final spiegazione = switch (riferimento) {
    RiferimentoAssegnazione.mesePrecedente => l.storicoSpiegaMesePrecedente(
      mese.precedente.nome,
    ),
    RiferimentoAssegnazione.mediaTreMesi => l.storicoSpiegaMedia(mese.nome),
  };
  await _dialogo(
    context,
    titolo: nomeRiferimento(l, riferimento),
    azione: l.assegnaTitolo,
    contenuto: (context, aggiorna) => Text(
      l.storicoConferma(
        categorie.length,
        ambito,
        mese.nome,
        spiegazione,
        formattaImporto(totale, conValuta: true),
      ),
    ),
    conferma: () => stato.db.assegnaDaStorico(ids, mese, riferimento),
  );
}

String nomeRiempimento(AppLocalizations l, RiempimentoBudget r) => switch (r) {
  RiempimentoBudget.assegnatoMesePrecedente => l.riempiAssegnatoMesePrecedente,
  RiempimentoBudget.spesaMesePrecedente => l.riempiSpesaMesePrecedente,
  RiempimentoBudget.mediaSpesaTreMesi => l.riempiMediaSpesaTreMesi,
  RiempimentoBudget.mediaSpesaAnno => l.riempiMediaSpesaAnno,
  RiempimentoBudget.ricorrenti => l.riempiRicorrenti,
  RiempimentoBudget.disponibileZero => l.riempiDisponibileZero,
  RiempimentoBudget.azzera => l.riempiAzzera,
};

String _spiegaRiempimento(AppLocalizations l, RiempimentoBudget r, Mese mese) =>
    switch (r) {
      RiempimentoBudget.assegnatoMesePrecedente =>
        l.storicoSpiegaMesePrecedente(mese.precedente.nome),
      RiempimentoBudget.spesaMesePrecedente =>
        l.riempiSpiegaSpesaMesePrecedente(mese.precedente.nome),
      RiempimentoBudget.mediaSpesaTreMesi => l.riempiSpiegaMediaTreMesi(
        mese.nome,
      ),
      RiempimentoBudget.mediaSpesaAnno => l.riempiSpiegaMediaAnno(mese.nome),
      RiempimentoBudget.ricorrenti => l.riempiSpiegaRicorrenti(mese.nome),
      RiempimentoBudget.disponibileZero => l.riempiSpiegaDisponibileZero,
      RiempimentoBudget.azzera => l.zero,
    };

/// Menu "Riempi il budget": riempie l'assegnato del mese di [riepilogo] per
/// le [categorie], dopo un'anteprima. Si può annullare con "Annulla".
class MenuRiempi extends StatelessWidget {
  const MenuRiempi({
    super.key,
    required this.categorie,
    required this.riepilogo,
    this.colore,
  });

  final List<Categoria> categorie;
  final RiepilogoBudget riepilogo;
  final Color? colore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<RiempimentoBudget>(
      tooltip: l.riempiTooltip,
      icon: Icon(
        Icons.auto_fix_high,
        color: colore ?? Colori.testoTenue,
        size: 20,
      ),
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(
            l.riempiTitoloMenu(riepilogo.mese.nome),
            style: stile(peso: 600),
          ),
        ),
        for (final r in RiempimentoBudget.values) ...[
          if (r == RiempimentoBudget.disponibileZero) const PopupMenuDivider(),
          PopupMenuItem(value: r, child: Text(nomeRiempimento(l, r))),
        ],
      ],
      onSelected: (r) => _confermaRiempimento(context, categorie, riepilogo, r),
    );
  }
}

Future<void> _confermaRiempimento(
  BuildContext context,
  List<Categoria> categorie,
  RiepilogoBudget riepilogo,
  RiempimentoBudget tipo,
) async {
  final stato = StatoApp.leggi(context);
  final l = AppLocalizations.of(context);
  final mese = riepilogo.mese;
  final ids = [for (final c in categorie) c.id];
  final nomi = {for (final c in categorie) c.id: c.nome};
  final cambi = await stato.db.anteprimaRiempimento(ids, mese, tipo);
  if (!context.mounted) return;
  if (cambi.isEmpty) {
    _avviso(context, l.riempiNiente);
    return;
  }
  final delta = cambi.fold(0, (s, c) => s + c.nuovo - c.attuale);
  final totale = riepilogo.assegnatoMese + delta;
  await _dialogo(
    context,
    titolo: nomeRiempimento(l, tipo),
    azione: l.riempiApplica,
    contenuto: (context, aggiorna) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.riempiConferma(
            mese.nome,
            _spiegaRiempimento(l, tipo, mese),
            cambi.length,
            categorie.length.toString(),
          ),
        ),
        _spazio,
        Text(
          l.riempiRiepilogo(
            formattaImporto(riepilogo.assegnatoMese, conValuta: true),
            formattaImporto(totale, conValuta: true),
            formattaImporto(riepilogo.daAssegnare, conValuta: true),
            formattaImporto(riepilogo.daAssegnare - delta, conValuta: true),
          ),
          style: stile(peso: 600),
        ),
        _spazio,
        for (final c in cambi)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: Text(nomi[c.categoriaId] ?? '')),
                Text(
                  '${formattaImporto(c.attuale)} → ${formattaImporto(c.nuovo)}',
                  style: stile(cifre: true),
                ),
              ],
            ),
          ),
      ],
    ),
    conferma: () => stato.db.riempiBudget(ids, mese, tipo),
  );
}

/// Menu sull'assegnato di una categoria, o di un gruppo se c'è [ambito]:
/// si apre col tasto destro o con una pressione lunga. Per una categoria la
/// scelta si applica subito, per un gruppo dopo una conferma.
class MenuAssegnato extends StatelessWidget {
  const MenuAssegnato({
    super.key,
    required this.categorie,
    required this.riepilogo,
    required this.child,
    this.ambito,
  });

  final List<Categoria> categorie;
  final RiepilogoBudget riepilogo;
  final String? ambito;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapUp: (d) => _apri(context, d.globalPosition),
      onLongPressStart: (d) => _apri(context, d.globalPosition),
      child: child,
    );
  }

  Future<void> _apri(BuildContext context, Offset punto) async {
    final schermo =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final speso = {
      for (final c in categorie)
        c.id: comeLoSpeso(riepilogo.voce(c.id)?.speso ?? 0),
    };
    final l = AppLocalizations.of(context);
    final sforata =
        ambito == null &&
        categorie.length == 1 &&
        (riepilogo.voce(categorie.single.id)?.disponibile ?? 0) < 0;
    final scelta = await showMenu<_SceltaAssegnato>(
      context: context,
      position: RelativeRect.fromRect(
        punto & Size.zero,
        Offset.zero & schermo.size,
      ),
      items: [
        for (final s in _SceltaAssegnato.values)
          if (s == _SceltaAssegnato.copri
              ? sforata
              : s != _SceltaAssegnato.speso || speso.values.any((v) => v > 0))
            PopupMenuItem(value: s, child: Text(s.nome(l))),
      ],
    );
    if (scelta == null || !context.mounted) return;
    if (scelta == _SceltaAssegnato.copri) {
      await mostraCopriEccesso(
        context,
        riepilogo,
        categoriaId: categorie.single.id,
      );
      return;
    }
    final db = StatoApp.leggi(context).db;
    final mese = riepilogo.mese;
    final ids = [for (final c in categorie) c.id];
    final importi = switch (scelta) {
      _SceltaAssegnato.speso => speso,
      _SceltaAssegnato.mesePrecedente => await db.proposteDaStorico(
        ids,
        mese,
        RiferimentoAssegnazione.mesePrecedente,
      ),
      _SceltaAssegnato.media => await db.proposteDaStorico(
        ids,
        mese,
        RiferimentoAssegnazione.mediaTreMesi,
      ),
      _SceltaAssegnato.azzera => {for (final id in ids) id: 0},
      _SceltaAssegnato.copri => const <String, int>{},
    };
    if (!context.mounted) return;
    if (ambito == null) {
      await db.assegnaImporti(importi, mese);
      return;
    }
    final totale = importi.values.fold(0, (s, v) => s + v);
    await _dialogo(
      context,
      titolo: scelta.nome(l),
      azione: l.assegnaTitolo,
      contenuto: (context, aggiorna) => Text(
        l.storicoConferma(
          categorie.length,
          ambito!,
          mese.nome,
          scelta.spiegazione(l),
          formattaImporto(totale, conValuta: true),
        ),
      ),
      conferma: () => db.assegnaImporti(importi, mese),
    );
  }
}

enum _SceltaAssegnato {
  speso,
  mesePrecedente,
  media,
  azzera,
  copri;

  String nome(AppLocalizations l) => switch (this) {
    speso => l.sceltaSpeso,
    mesePrecedente => l.rifMesePrecedente,
    media => l.rifMediaTreMesi,
    azzera => l.sceltaAzzera,
    copri => l.copriSforamento,
  };

  String spiegazione(AppLocalizations l) => switch (this) {
    speso => l.sceltaSpesoSpiega,
    mesePrecedente => l.sceltaMesePrecedenteSpiega,
    media => l.sceltaMediaSpiega,
    azzera => l.zero,
    copri => '',
  };
}

/// «Copri eccesso»: toglie denaro dall'assegnato di categorie con disponibile
/// positivo per coprire un assegnato in eccesso («Da assegnare» negativo) o,
/// con [categoriaId], lo sforamento di quella categoria. Le somme sono
/// suggerite (dalle categorie con più disponibile) e si correggono a mano.
Future<void> mostraCopriEccesso(
  BuildContext context,
  RiepilogoBudget riepilogo, {
  String? categoriaId,
}) async {
  final db = StatoApp.leggi(context).db;
  final l = AppLocalizations.of(context);
  final elenco = await db.categorieOrdinate();
  if (!context.mounted) return;
  final destinazione = categoriaId == null
      ? null
      : elenco.where((r) => r.$2.id == categoriaId).firstOrNull?.$2;
  final daCoprire = categoriaId == null
      ? -riepilogo.daAssegnare
      : -(riepilogo.voce(categoriaId)?.disponibile ?? 0);
  if (daCoprire <= 0 || (categoriaId != null && destinazione == null)) return;
  final fonti = [
    for (final (g, c) in elenco)
      if (c.id != categoriaId && (riepilogo.voce(c.id)?.disponibile ?? 0) > 0)
        (nome: '${g.nome}: ${c.nome}', id: c.id),
  ];
  if (fonti.isEmpty) {
    _avviso(context, l.copriNessunaFonte);
    return;
  }
  int disponibileDi(String id) => riepilogo.voce(id)!.disponibile;
  final suggeriti = suggerisciCopertura(daCoprire, {
    for (final f in fonti) f.id: disponibileDi(f.id),
  });
  final campi = {
    for (final f in fonti)
      f.id: TextEditingController(
        text: suggeriti.containsKey(f.id)
            ? formattaImporto(suggeriti[f.id]!)
            : '',
      ),
  };
  int? leggi(String id) {
    final testo = campi[id]!.text.trim();
    if (testo.isEmpty) return 0;
    try {
      return calcolaImporto(testo);
    } on ImportoNonValido {
      return null;
    } on FormatException {
      return null;
    }
  }

  Map<String, int> prelievi() => {
    for (final f in fonti)
      if ((leggi(f.id) ?? 0) > 0) f.id: leggi(f.id)!,
  };

  return _dialogo(
    context,
    titolo: destinazione == null
        ? l.copriEccesso
        : '${l.copriSforamento}: ${destinazione.nome}',
    azione: l.copriEccesso,
    contenuto: (context, aggiorna) {
      final preso = prelievi().values.fold(0, (s, v) => s + v);
      final mancano = daCoprire - preso;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.copriDaCoprire(formattaImporto(daCoprire, conValuta: true)),
            style: stile(peso: 700),
          ),
          Text(
            l.copriPreso(
              formattaImporto(preso, conValuta: true),
              formattaImporto(mancano < 0 ? 0 : mancano, conValuta: true),
            ),
            style: stile(
              colore: mancano == 0 ? Colori.accentoScuro : Colori.testoTenue,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            destinazione == null
                ? l.copriSpiegaDaAssegnare
                : l.copriSpiegaCategoria(destinazione.nome),
            style: stile(dimensione: 12, colore: Colori.testoTenue),
          ),
          _spazio,
          for (final f in fonti)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CampoConOperatori(
                controller: campi[f.id]!,
                builder: (tastiera) => TextFormField(
                  controller: campi[f.id],
                  keyboardType: tastiera,
                  onChanged: (_) => aggiorna(() {}),
                  decoration: InputDecoration(
                    labelText: f.nome,
                    helperText: l.copriDisponibile(
                      formattaImporto(disponibileDi(f.id), conValuta: true),
                    ),
                    suffixText: '€',
                  ),
                  validator: (t) {
                    final err = validaImporto(context, t, facoltativo: true);
                    if (err != null) return err;
                    if ((leggi(f.id) ?? 0) > disponibileDi(f.id)) {
                      return l.copriOltreDisponibile;
                    }
                    if (f.id == fonti.first.id && prelievi().isEmpty) {
                      return l.copriScegliAlmeno;
                    }
                    return null;
                  },
                ),
              ),
            ),
        ],
      );
    },
    conferma: () async {
      final scelti = prelievi();
      await db.copriEccesso(riepilogo.mese, scelti, destinazione: categoriaId);
    },
  );
}
