part of 'schermata_transazioni.dart';

class _Intestazione extends StatelessWidget {
  const _Intestazione({required this.dati});

  final _DatiRegistro dati;

  @override
  Widget build(BuildContext context) {
    final conto = dati.conto;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 16,
      runSpacing: 16,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dati.titolo,
              style: stile(dimensione: 26, peso: 700, titolo: true),
            ),
            const SizedBox(height: 8),
            _Saldi(dati: dati),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (conto != null) ...[
              OutlinedButton.icon(
                onPressed: () => mostraModificaConto(context, conto.conto),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modifica conto'),
              ),
              if (conto.conto.chiuso)
                FilledButton.tonal(
                  key: const Key('riapri-conto'),
                  onPressed: () => _riapri(context, conto.conto),
                  child: const Text('Riapri conto'),
                ),
              OutlinedButton(
                onPressed: () => mostraRiconcilia(context, conto),
                child: const Text('Riconcilia'),
              ),
            ],
            FilledButton(
              onPressed: () =>
                  apriNuovaTransazione(context, contoId: conto?.conto.id),
              child: const Text('Aggiungi transazione'),
            ),
            if (conto != null)
              OutlinedButton.icon(
                onPressed: () =>
                    apriRicorrentiDelConto(context, conto.conto.nome),
                icon: const Icon(Icons.autorenew, size: 18),
                label: const Text('Transazioni ricorrenti'),
              ),
          ],
        ),
      ],
    );
  }
}

class _Saldi extends StatelessWidget {
  const _Saldi({required this.dati});

  final _DatiRegistro dati;

  @override
  Widget build(BuildContext context) {
    final tenue = stile(colore: Colori.testoTenue, cifre: true);
    final forte = stile(peso: 600, cifre: true);
    String euro(int c) => formattaImporto(c, conValuta: true);
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            style: tenue,
            children: [
              const TextSpan(text: 'Riconciliato '),
              TextSpan(text: euro(dati.riconciliato), style: forte),
            ],
          ),
        ),
        Text('+', style: tenue),
        Text.rich(
          TextSpan(
            style: tenue,
            children: [
              const TextSpan(text: 'Da riconciliare '),
              TextSpan(text: euro(dati.daRiconciliare), style: forte),
            ],
          ),
        ),
        Text('=', style: tenue),
        Text.rich(
          TextSpan(
            style: tenue,
            children: [
              TextSpan(text: dati.conto == null ? 'Totale ' : 'Saldo '),
              TextSpan(
                text: euro(dati.riconciliato + dati.daRiconciliare),
                style: forte.copyWith(fontSize: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tasto che mostra solo le uscite senza categoria (del mese, se si arriva
/// dal Budget).
class _FiltroSenzaCategoria extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final mese = stato.meseSenzaCategoria;
    final testo = mese == null
        ? 'Solo senza categoria'
        : 'Senza categoria · ${mese.nome}';
    return FilterChip(
      key: const Key('filtro-senza-categoria'),
      label: Text(testo),
      selected: stato.soloSenzaCategoria,
      onSelected: stato.filtraSenzaCategoria,
      tooltip: stato.soloSenzaCategoria
          ? 'Mostra tutte le transazioni'
          : 'Mostra solo le uscite senza categoria',
    );
  }
}

class _CampoRicerca extends StatelessWidget {
  const _CampoRicerca({required this.controllo, required this.onChanged});

  final TextEditingController controllo;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: TextField(
          controller: controllo,
          onChanged: onChanged,
          decoration: const InputDecoration(
            labelText: 'Cerca tra le transazioni, anche per importo',
            hintText: 'Beneficiario, categoria o nota',
            prefixIcon: Icon(Icons.search),
          ),
        ),
      ),
    );
  }
}

/// Icona di stato che si tocca per segnare la transazione come riconciliata.
class _Stato extends StatelessWidget {
  const _Stato({required this.transazione});

  final Transazione transazione;

  @override
  Widget build(BuildContext context) {
    final ok = transazione.riconciliata;
    return IconButton(
      tooltip: ok ? 'Riconciliata' : 'Da riconciliare',
      onPressed: () =>
          StatoApp.leggi(context).db
              .segnaRiconciliata(transazione.id, valore: !ok),
      icon: Icon(
        ok ? Icons.check_circle_outline : Icons.radio_button_unchecked,
        color: ok ? Colori.accento : const Color(0xFF7A8494),
        size: 20,
      ),
    );
  }
}

/// Filtri del registro: conto (menu) e mese (frecce, o tutti i mesi).
class _BarraFiltri extends StatelessWidget {
  const _BarraFiltri({required this.dati});

  final _DatiRegistro dati;

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final conto = dati.conto?.conto;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PopupMenuButton<String?>(
          key: const Key('filtro-conto'),
          tooltip: 'Filtra per conto',
          onSelected: (id) => StatoApp.leggi(context).filtraConto(id),
          itemBuilder: (_) => [
            CheckedPopupMenuItem<String?>(
              value: null,
              checked: conto == null,
              child: const Text('Tutti i conti'),
            ),
            for (final s in dati.conti)
              CheckedPopupMenuItem<String?>(
                value: s.conto.id,
                checked: conto?.id == s.conto.id,
                child: Text(s.conto.nome),
              ),
          ],
          child: Chip(
            avatar: const Icon(Icons.account_balance_outlined, size: 18),
            label: Text('Conto: ${conto?.nome ?? 'tutti'}'),
          ),
        ),
        if (stato.registroPerMese)
          SelettoreMese(mese: stato.mese, dimensione: 22),
        FilterChip(
          key: const Key('filtro-per-mese'),
          label: Text(
            stato.registroPerMese ? 'Tutti i mesi' : 'Solo il mese scelto',
          ),
          selected: false,
          onSelected: (_) =>
              StatoApp.leggi(context).registroPerMese = !stato.registroPerMese,
        ),
      ],
    );
  }
}
