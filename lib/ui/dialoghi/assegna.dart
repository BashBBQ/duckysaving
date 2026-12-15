part of '../dialoghi.dart';

/// Sposta denaro da "Da assegnare" a una categoria.
Future<void> mostraAssegna(
  BuildContext context,
  RiepilogoBudget riepilogo,
  List<Categoria> categorie,
) {
  final db = StatoApp.leggi(context).db;
  var categoriaId = categorie.first.id;
  final importo = TextEditingController(
    text: riepilogo.daAssegnare > 0
        ? formattaImporto(riepilogo.daAssegnare)
        : '',
  );
  return _dialogo(
    context,
    titolo: 'Assegna',
    azione: 'Assegna',
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Da assegnare: ${formattaImporto(riepilogo.daAssegnare, conValuta: true)}',
          style: stile(colore: Colori.testoTenue),
        ),
        _spazio,
        DropdownButtonFormField<String>(
          initialValue: categoriaId,
          decoration: const InputDecoration(labelText: 'Categoria'),
          items: [
            for (final c in categorie)
              DropdownMenuItem(value: c.id, child: Text(c.nome)),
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
            decoration: const InputDecoration(
              labelText: 'Importo da aggiungere',
              suffixText: '€',
            ),
            validator: (t) => validaImporto(t, ammettiZero: false),
          ),
        ),
      ],
    ),
    conferma: () {
      final attuale = riepilogo.voce(categoriaId)?.assegnato ?? 0;
      return db.assegna(
        categoriaId,
        riepilogo.mese,
        attuale + calcolaImporto(importo.text),
      );
    },
  );
}

String nomeRiferimento(RiferimentoAssegnazione r) => switch (r) {
  RiferimentoAssegnazione.mesePrecedente => 'Come il mese scorso',
  RiferimentoAssegnazione.mediaTreMesi => 'Media degli ultimi 3 mesi',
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
    this.colore = Colori.testoTenue,
    this.mesi,
  });

  final List<Categoria> categorie;

  /// Descrizione per la conferma: "il gruppo Spese fisse", "tutte le categorie".
  final String ambito;
  final Color colore;

  /// Mesi a cui si può assegnare; `null` per il solo mese mostrato.
  final List<Mese>? mesi;

  @override
  Widget build(BuildContext context) {
    final elenco = mesi;
    return PopupMenuButton<(Mese?, RiferimentoAssegnazione)>(
      tooltip: 'Assegna come in passato a $ambito',
      icon: Icon(Icons.history, color: colore, size: 20),
      itemBuilder: (_) => [
        if (elenco == null || elenco.length < 2)
          for (final r in RiferimentoAssegnazione.values)
            PopupMenuItem(
              value: (elenco?.firstOrNull, r),
              child: Text(nomeRiferimento(r)),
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
              PopupMenuItem(value: (m, r), child: Text(nomeRiferimento(r))),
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
  final totale = proposte.values.fold(0, (s, v) => s + v);
  final spiegazione = switch (riferimento) {
    RiferimentoAssegnazione.mesePrecedente =>
      "l'importo assegnato a ${mese.precedente.nome}",
    RiferimentoAssegnazione.mediaTreMesi =>
      "la media di quanto assegnato nei tre mesi prima di ${mese.nome}",
  };
  await _dialogo(
    context,
    titolo: nomeRiferimento(riferimento),
    azione: 'Assegna',
    contenuto: (context, aggiorna) => Text(
      'A ogni categoria (${categorie.length}, $ambito) viene assegnato a '
      '${mese.nome} $spiegazione, per un totale di '
      '${formattaImporto(totale, conValuta: true)}.\n\n'
      'Gli importi già assegnati a ${mese.nome} vengono sostituiti.',
    ),
    conferma: () => stato.db.assegnaDaStorico(ids, mese, riferimento),
  );
}

String nomeRiempimento(RiempimentoBudget r) => switch (r) {
  RiempimentoBudget.assegnatoMesePrecedente => 'Come il mese scorso',
  RiempimentoBudget.spesaMesePrecedente => 'Pari alle spese del mese scorso',
  RiempimentoBudget.mediaSpesaTreMesi =>
    'Media delle spese degli ultimi 3 mesi',
  RiempimentoBudget.mediaSpesaAnno => "Media delle spese dell'ultimo anno",
  RiempimentoBudget.ricorrenti => 'Spese ricorrenti programmate nel mese',
  RiempimentoBudget.disponibileZero => 'Disponibile a zero',
  RiempimentoBudget.azzera => "Azzera tutto l'assegnato",
};

String _spiegaRiempimento(RiempimentoBudget r, Mese mese) => switch (r) {
  RiempimentoBudget.assegnatoMesePrecedente =>
    "l'importo assegnato a ${mese.precedente.nome}",
  RiempimentoBudget.spesaMesePrecedente =>
    'la spesa di ${mese.precedente.nome} (i trasferimenti non contano)',
  RiempimentoBudget.mediaSpesaTreMesi =>
    'la media della spesa dei tre mesi prima di ${mese.nome}',
  RiempimentoBudget.mediaSpesaAnno =>
    'la media della spesa dei dodici mesi prima di ${mese.nome}',
  RiempimentoBudget.ricorrenti =>
    'il totale delle uscite ricorrenti programmate a ${mese.nome}',
  RiempimentoBudget.disponibileZero =>
    "l'importo che porta a zero il disponibile",
  RiempimentoBudget.azzera => 'zero',
};

/// Menu "Riempi il budget": riempie l'assegnato del mese di [riepilogo] per
/// le [categorie], dopo un'anteprima. Si può annullare con "Annulla".
class MenuRiempi extends StatelessWidget {
  const MenuRiempi({
    super.key,
    required this.categorie,
    required this.riepilogo,
    this.colore = Colori.testoTenue,
  });

  final List<Categoria> categorie;
  final RiepilogoBudget riepilogo;
  final Color colore;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<RiempimentoBudget>(
      tooltip: 'Riempi il budget',
      icon: Icon(Icons.auto_fix_high, color: colore, size: 20),
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text(
            'Riempi il budget di ${riepilogo.mese.nome}',
            style: stile(peso: 600),
          ),
        ),
        for (final r in RiempimentoBudget.values) ...[
          if (r == RiempimentoBudget.disponibileZero) const PopupMenuDivider(),
          PopupMenuItem(value: r, child: Text(nomeRiempimento(r))),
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
  final mese = riepilogo.mese;
  final ids = [for (final c in categorie) c.id];
  final nomi = {for (final c in categorie) c.id: c.nome};
  final cambi = await stato.db.anteprimaRiempimento(ids, mese, tipo);
  if (!context.mounted) return;
  if (cambi.isEmpty) {
    _avviso(context, 'Niente da cambiare: è già così.');
    return;
  }
  final delta = cambi.fold(0, (s, c) => s + c.nuovo - c.attuale);
  final totale = riepilogo.assegnatoMese + delta;
  await _dialogo(
    context,
    titolo: nomeRiempimento(tipo),
    azione: 'Applica',
    contenuto: (context, aggiorna) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A ${mese.nome} viene assegnato a ogni categoria '
          '${_spiegaRiempimento(tipo, mese)}. Cambiano ${cambi.length} '
          'categorie su ${categorie.length}; gli importi già assegnati a '
          '${mese.nome} vengono sostituiti.',
        ),
        _spazio,
        Text(
          'Assegnato del mese: ${formattaImporto(riepilogo.assegnatoMese, conValuta: true)} '
          '→ ${formattaImporto(totale, conValuta: true)}\n'
          'Da assegnare: ${formattaImporto(riepilogo.daAssegnare, conValuta: true)} '
          '→ ${formattaImporto(riepilogo.daAssegnare - delta, conValuta: true)}',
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
    final scelta = await showMenu<_SceltaAssegnato>(
      context: context,
      position: RelativeRect.fromRect(
        punto & Size.zero,
        Offset.zero & schermo.size,
      ),
      items: [
        for (final s in _SceltaAssegnato.values)
          if (s != _SceltaAssegnato.speso || speso.values.any((v) => v > 0))
            PopupMenuItem(value: s, child: Text(s.nome)),
      ],
    );
    if (scelta == null || !context.mounted) return;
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
    };
    if (!context.mounted) return;
    if (ambito == null) {
      await db.assegnaImporti(importi, mese);
      return;
    }
    final totale = importi.values.fold(0, (s, v) => s + v);
    await _dialogo(
      context,
      titolo: scelta.nome,
      azione: 'Assegna',
      contenuto: (context, aggiorna) => Text(
        'A ogni categoria (${categorie.length}, $ambito) viene assegnato a '
        '${mese.nome} ${scelta.spiegazione}, per un totale di '
        '${formattaImporto(totale, conValuta: true)}.\n\n'
        'Gli importi già assegnati a ${mese.nome} vengono sostituiti.',
      ),
      conferma: () => db.assegnaImporti(importi, mese),
    );
  }
}

enum _SceltaAssegnato {
  speso('Come lo speso', "quanto speso nel mese"),
  mesePrecedente('Come il mese scorso', "l'importo del mese precedente"),
  media('Media degli ultimi 3 mesi', 'la media dei tre mesi precedenti'),
  azzera('Azzera', 'zero');

  const _SceltaAssegnato(this.nome, this.spiegazione);
  final String nome;
  final String spiegazione;
}
