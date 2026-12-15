part of '../dialoghi.dart';

String nomeTipoConto(TipoConto t) => switch (t) {
  TipoConto.corrente => 'Conto corrente',
  TipoConto.deposito => 'Conto deposito',
  TipoConto.contanti => 'Contanti',
  TipoConto.cartaDiCredito => 'Carta di credito',
};

const _spiegazioneSaldoIniziale =
    'Il saldo iniziale va in "Da assegnare" del mese della data. '
    'Per una carta di credito con debito scrivilo col meno: riduce '
    '"Da assegnare".';

/// Campi comuni a "Nuovo conto" e "Modifica conto".
List<Widget> _campiConto({
  required BuildContext context,
  required StateSetter aggiorna,
  required TextEditingController nome,
  required TipoConto tipo,
  required ValueChanged<TipoConto> cambiaTipo,
  required TextEditingController saldo,
  required DateTime data,
  required ValueChanged<DateTime> cambiaData,
}) {
  return [
    TextFormField(
      key: const Key('nome-conto'),
      controller: nome,
      autofocus: true,
      decoration: const InputDecoration(labelText: 'Nome'),
      validator: (t) => (t ?? '').trim().isEmpty ? 'Scrivi un nome' : null,
    ),
    _spazio,
    DropdownButtonFormField<TipoConto>(
      initialValue: tipo,
      decoration: const InputDecoration(labelText: 'Tipo'),
      items: [
        for (final t in TipoConto.values)
          DropdownMenuItem(value: t, child: Text(nomeTipoConto(t))),
      ],
      onChanged: (v) => cambiaTipo(v!),
    ),
    _spazio,
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CampoConOperatori(
            controller: saldo,
            builder: (tastiera) => TextFormField(
              key: const Key('saldo-iniziale'),
              controller: saldo,
              keyboardType: tastiera,
              decoration: const InputDecoration(
                labelText: 'Saldo iniziale',
                suffixText: '€',
              ),
              validator: validaImporto,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            onTap: () async {
              final scelta = await showDatePicker(
                context: context,
                initialDate: data,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (scelta != null) aggiorna(() => cambiaData(scelta));
            },
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Alla data'),
              child: Text(dataCompleta(data)),
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    Text(
      _spiegazioneSaldoIniziale,
      style: stile(dimensione: 12, colore: Colori.testoTenue),
    ),
  ];
}

/// Nuovo conto con il suo saldo iniziale, che va in "Da assegnare".
Future<void> mostraNuovoConto(BuildContext context) {
  final db = StatoApp.leggi(context).db;
  final nome = TextEditingController();
  final saldo = TextEditingController(text: '0,00');
  var tipo = TipoConto.corrente;
  var fuoriBudget = false;
  var data = DateTime.now();
  return _dialogo(
    context,
    titolo: 'Nuovo conto',
    azione: 'Crea',
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._campiConto(
          context: context,
          aggiorna: aggiorna,
          nome: nome,
          tipo: tipo,
          cambiaTipo: (t) => tipo = t,
          saldo: saldo,
          data: data,
          cambiaData: (d) => data = d,
        ),
        _interruttoreFuoriBudget(
          fuoriBudget,
          (v) => aggiorna(() => fuoriBudget = v),
        ),
      ],
    ),
    conferma: () async {
      final saldi = await db.saldiConti();
      await db.transaction(() async {
        final id = await db.creaConto(
          nome.text.trim(),
          tipo,
          ordine: saldi.length,
          fuoriBudget: fuoriBudget,
        );
        await db.impostaSaldoIniziale(id, calcolaImporto(saldo.text), data);
      });
    },
  );
}

/// Nome, tipo e saldo iniziale di un conto esistente.
Future<void> mostraModificaConto(BuildContext context, Conto conto) async {
  final db = StatoApp.leggi(context).db;
  final iniziale = await db.saldoInizialeConto(conto.id);
  if (!context.mounted) return;
  final nome = TextEditingController(text: conto.nome);
  final saldo = TextEditingController(
    text: formattaImporto(iniziale?.importo ?? 0),
  );
  var tipo = conto.tipo;
  var fuoriBudget = conto.fuoriBudget;
  var data = iniziale?.data ?? DateTime.now();
  return _dialogo(
    context,
    titolo: 'Modifica conto',
    azione: 'Salva',
    altraAzione: TextButton(
      key: const Key('chiudi-conto'),
      onPressed: () async {
        final navigatore = Navigator.of(context);
        if (conto.chiuso) {
          await db.riapriConto(conto.id);
          navigatore.pop();
        } else {
          navigatore.pop();
          if (context.mounted) await mostraChiudiConto(context, conto);
        }
      },
      child: Text(conto.chiuso ? 'Riapri conto' : 'Chiudi conto'),
    ),
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._campiConto(
          context: context,
          aggiorna: aggiorna,
          nome: nome,
          tipo: tipo,
          cambiaTipo: (t) => tipo = t,
          saldo: saldo,
          data: data,
          cambiaData: (d) => data = d,
        ),
        _interruttoreFuoriBudget(
          fuoriBudget,
          (v) => aggiorna(() => fuoriBudget = v),
        ),
      ],
    ),
    conferma: () => db.transaction(() async {
      await db.aggiornaConto(
        conto.id,
        nome.text.trim(),
        tipo,
        fuoriBudget: fuoriBudget,
      );
      await db.impostaSaldoIniziale(conto.id, calcolaImporto(saldo.text), data);
    }),
  );
}

/// Chiude [conto]: con saldo zero basta confermare, altrimenti si sceglie il
/// conto che riceve il saldo.
Future<void> mostraChiudiConto(BuildContext context, Conto conto) async {
  final stato = StatoApp.leggi(context);
  final db = stato.db;
  final tutti = await db.saldiConti();
  final saldo = tutti.firstWhere((s) => s.conto.id == conto.id).saldo;
  final altri = [
    for (final s in tutti)
      if (s.conto.id != conto.id) s.conto,
  ];
  if (!context.mounted) return;
  String? destinazione = altri.isEmpty ? null : altri.first.id;
  var chiuso = false;
  await _dialogo(
    context,
    titolo: 'Chiudi ${conto.nome}',
    azione: 'Chiudi conto',
    contenuto: (context, aggiorna) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          saldo == 0
              ? 'Il conto sparisce dalla barra e dalle scelte; lo storico '
                    'resta visibile e puoi riaprirlo quando vuoi.'
              : 'Il saldo è ${formattaImporto(saldo, conValuta: true)}: '
                    'va trasferito a un altro conto prima di chiudere. Il '
                    'conto sparisce dalla barra e dalle scelte; lo storico '
                    'resta visibile e puoi riaprirlo quando vuoi.',
        ),
        if (saldo != 0) ...[
          _spazio,
          if (altri.isEmpty)
            const Text('Non c\'è un altro conto aperto che possa riceverlo.')
          else
            DropdownButtonFormField<String>(
              key: const Key('conto-destinazione'),
              initialValue: destinazione,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: saldo > 0
                    ? 'Trasferisci il saldo a'
                    : 'Copri il saldo con',
              ),
              items: [
                for (final c in altri)
                  DropdownMenuItem(value: c.id, child: Text(c.nome)),
              ],
              onChanged: (v) => aggiorna(() => destinazione = v),
            ),
        ],
      ],
    ),
    conferma: () async {
      // Schermata di caricamento finché il conto non è chiuso.
      final navigatore = Navigator.of(context, rootNavigator: true);
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Caricamento in corso',
              ),
            ),
          ),
        ),
      );
      try {
        await db.chiudiConto(conto.id, trasferisciA: destinazione);
        chiuso = true;
        if (stato.contoId == conto.id) stato.apriTuttiIConti();
      } on OperazioneNonConsentita catch (e) {
        if (context.mounted) _avviso(context, e.messaggio);
        rethrow;
      } finally {
        navigatore.pop();
      }
    },
  );
  // Sul telefono si torna alla lista dei conti, non al registro di tutti.
  if (chiuso && context.mounted) {
    Navigator.of(context).popUntil((r) => r.isFirst);
  }
}

/// Conti chiusi: se ne apre lo storico o si riaprono.
Future<void> mostraContiChiusi(BuildContext context) {
  final stato = StatoApp.leggi(context);
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        'Conti chiusi',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      content: SizedBox(
        width: 400,
        child: Osserva<List<SaldoConto>>(
          carica: (db) => db.saldiConti(chiusi: true),
          builder: (c, chiusi) => chiusi.isEmpty
              ? const Text('Nessun conto chiuso.')
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final s in chiusi)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.conto.nome),
                          onTap: () {
                            final navigatore = Navigator.of(contesto);
                            final telefono =
                                MediaQuery.sizeOf(contesto).width <
                                larghezzaDesktop;
                            stato.apriConto(s.conto.id);
                            navigatore.pop();
                            if (telefono) {
                              navigatore.push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SchermataTransazioni(),
                                ),
                              );
                            }
                          },
                          trailing: TextButton(
                            onPressed: () => stato.db.riapriConto(s.conto.id),
                            child: const Text('Riapri'),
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

/// Interruttore "Fuori budget" dei moduli dei conti.
Widget _interruttoreFuoriBudget(bool valore, ValueChanged<bool> cambia) =>
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: valore,
      onChanged: cambia,
      title: const Text('Fuori budget'),
      subtitle: Text(
        'Per investimenti, prestiti e crediti: il saldo si segue, ma i '
        'movimenti non toccano categorie e "Da assegnare".',
        style: stile(dimensione: 12, colore: Colori.testoTenue),
      ),
    );

/// Chiede conferma del saldo e segna come riconciliate tutte le transazioni.
Future<void> mostraRiconcilia(BuildContext context, SaldoConto saldo) {
  final db = StatoApp.leggi(context).db;
  return _dialogo(
    context,
    titolo: 'Riconcilia ${saldo.conto.nome}',
    azione: 'Sì, riconcilia',
    contenuto: (context, aggiorna) => Text(
      'Il saldo indicato dalla banca è '
      '${formattaImporto(saldo.saldo, conValuta: true)}?\n\n'
      'Se sì, tutte le transazioni del conto vengono segnate come '
      'riconciliate. Se no, controlla prima le transazioni da riconciliare.',
    ),
    conferma: () => db.riconciliaConto(saldo.conto.id),
  );
}
