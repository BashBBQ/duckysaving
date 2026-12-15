part of 'schermata_banche.dart';

class _DaCategorizzare extends StatelessWidget {
  const _DaCategorizzare();

  @override
  Widget build(BuildContext context) {
    return Osserva<List<Transazione>>(
      carica: (db) => db.daCategorizzare(),
      builder: (context, righe) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Da categorizzare',
            style: stile(dimensione: 18, peso: 700, titolo: true),
          ),
          const SizedBox(height: 8),
          if (righe.isEmpty)
            const Text('Nessuna uscita dalla banca senza categoria.'),
          for (final t in righe.take(50))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.beneficiario ?? t.nota ?? 'Senza beneficiario'),
              subtitle: Text(
                '${dataCompleta(t.data)}${t.nota != null && t.beneficiario != null ? ' · ${t.nota}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Text(
                formattaImporto(t.importo, conValuta: true),
                style: stile(cifre: true),
              ),
              onTap: () => _mostraCategorizza(context, t),
            ),
        ],
      ),
    );
  }
}

Future<void> _mostraCategorizza(BuildContext context, Transazione t) async {
  final db = StatoApp.leggi(context).db;
  final categorie = await db.categorieOrdinate();
  if (!context.mounted) return;
  final regola = TextEditingController(text: t.beneficiario ?? '');
  String? scelta;
  var conRegola = (t.beneficiario ?? '').isNotEmpty;
  final esito = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, aggiorna) => AlertDialog(
        title: Text(t.beneficiario ?? 'Categoria'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: scelta,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoria'),
                items: [
                  for (final (g, c) in categorie)
                    DropdownMenuItem(
                      value: c.id,
                      child: Text('${g.nome}: ${c.nome}'),
                    ),
                ],
                onChanged: (v) => aggiorna(() => scelta = v),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: conRegola,
                onChanged: (v) => aggiorna(() => conRegola = v ?? false),
                title: const Text('Usala sempre quando il testo contiene:'),
              ),
              TextField(controller: regola, enabled: conRegola),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: scelta == null
                ? null
                : () => Navigator.pop(context, true),
            child: const Text('Salva'),
          ),
        ],
      ),
    ),
  );
  final testo = regola.text;
  regola.dispose();
  if (esito != true || scelta == null) return;
  await db.categorizza(t.id, scelta!, regola: conRegola ? testo : null);
}

class _Regole extends StatelessWidget {
  const _Regole();

  @override
  Widget build(BuildContext context) {
    return Osserva<(List<RegolaCategoria>, Map<String, String>)>(
      carica: (db) async => (
        await db.elencoRegoleBeneficiario(),
        {
          for (final (g, c) in [
            ...await db.categorieOrdinate(),
            ...await db.categorieOrdinate(nascoste: true),
          ])
            c.id: '${g.nome}: ${c.nome}',
        },
      ),
      builder: (context, dati) {
        final (regole, nomi) = dati;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Regole beneficiario → categoria',
              style: stile(dimensione: 18, peso: 700, titolo: true),
            ),
            const SizedBox(height: 4),
            Text(
              'Senza regola si usa l\'ultima categoria data allo stesso '
              'beneficiario.',
              style: stile(dimensione: 13, colore: Colori.testoTenue),
            ),
            const SizedBox(height: 8),
            if (regole.isEmpty) const Text('Nessuna regola.'),
            for (final r in regole)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('«${r.testo}» → ${nomi[r.categoriaId] ?? '?'}'),
                trailing: IconButton(
                  tooltip: 'Elimina la regola',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () =>
                      StatoApp.leggi(context).db
                          .eliminaRegolaBeneficiario(r.id),
                ),
              ),
          ],
        );
      },
    );
  }
}
