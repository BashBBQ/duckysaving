/// Le transazioni che formano lo speso di una categoria in un mese, aperte
/// toccando la cifra "Speso" nel Budget.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../dialoghi.dart' show apriNuovaTransazione;
import '../formati.dart';
import '../ordine_spese.dart';
import '../stato_app.dart';
import '../tema.dart';
import '../transazioni/schermata_transazioni.dart' show testiRiga;

Future<void> mostraSpeseCategoria(
  BuildContext context,
  Categoria categoria,
  Mese mese,
) {
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        '${categoria.nome} · ${titoloMese(mese)}',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 520,
        child: Osserva<List<RigaRegistro>>(
          chiave: (categoria.id, mese),
          carica: (db) => db.movimentiCategoria(categoria.id, mese),
          caricamento: const SizedBox(
            height: 120,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Caricamento in corso',
              ),
            ),
          ),
          builder: (context, righe) => _ElencoSpese(righe: righe, mese: mese),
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

class _ElencoSpese extends StatefulWidget {
  const _ElencoSpese({required this.righe, required this.mese});

  final List<RigaRegistro> righe;
  final Mese mese;

  @override
  State<_ElencoSpese> createState() => _ElencoSpeseState();
}

class _ElencoSpeseState extends State<_ElencoSpese> {
  var _ordine = const OrdineSpese();

  @override
  Widget build(BuildContext context) {
    final righe = widget.righe;
    final mese = widget.mese;
    if (righe.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
        child: Text(
          'Nessuna spesa in questa categoria a ${mese.nome}.',
          style: stile(colore: Colori.testoTenue),
        ),
      );
    }
    final speso = -righe.fold(0, (s, r) => s + r.importo);
    final conEntrate = righe.any((r) => r.importo > 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntestazioneOrdineSpese(
          ordine: _ordine,
          onCambia: (o) => setState(() => _ordine = o),
        ),
        Flexible(
          child: Builder(
            builder: (_) {
              final ordinate = _ordine.ordina(righe);
              return ListView.builder(
                shrinkWrap: true,
                itemCount: ordinate.length,
                itemBuilder: (_, i) {
                  final r = ordinate[i];
                  // Toccando una spesa si apre il suo dettaglio, modificabile;
                  // l'elenco si aggiorna da solo.
                  return RigaSpesa(
                    riga: r,
                    onTap: r.transazione.saldoIniziale
                        ? null
                        : () => apriNuovaTransazione(
                            context,
                            esistente: r.transazione,
                          ),
                  );
                },
              );
            },
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Colori.bordo)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  righe.length == 1
                      ? '1 transazione'
                      : '${righe.length} transazioni',
                  style: stile(colore: Colori.testoTenue),
                ),
              ),
              Text(
                'Speso ${formattaImporto(speso, conValuta: true)}',
                style: stile(peso: 600, cifre: true),
              ),
            ],
          ),
        ),
        if (conEntrate)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(
              'Le entrate nella categoria, come i rimborsi, riducono lo speso.',
              style: stile(dimensione: 12, colore: Colori.testoTenue),
            ),
          ),
      ],
    );
  }
}

/// Una transazione in un elenco breve: data, beneficiario, conto (e, con
/// [conCategoria], la categoria), nota e importo.
class RigaSpesa extends StatelessWidget {
  const RigaSpesa({
    super.key,
    required this.riga,
    this.conCategoria = false,
    this.onTap,
  });

  final RigaRegistro riga;
  final bool conCategoria;

  /// Se c'è, la riga si tocca (per aprire la transazione).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = riga.transazione;
    final testi = testiRiga(riga);
    final dettagli = [
      riga.conto,
      if (riga.divisa && riga.quota != null)
        'parte di ${formattaImporto(t.importo, conValuta: true)}',
      if (conCategoria) testi.categoria,
      if (t.nota?.isNotEmpty ?? false) t.nota!,
    ];
    final entrata = riga.importo > 0;
    final contenuto = Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Colori.bordoLeggero)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              dataBreve(t.data),
              style: stile(colore: Colori.testoTenue, cifre: true),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  testi.beneficiario.isEmpty ? '—' : testi.beneficiario,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  dettagli.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: stile(dimensione: 12, colore: Colori.testoTenue),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${entrata ? '+' : ''}${formattaImporto(riga.importo, conValuta: true)}',
            style: stile(
              cifre: true,
              colore: entrata ? Colori.accentoScuro : null,
            ),
          ),
        ],
      ),
    );
    final tocco = onTap;
    if (tocco == null) return contenuto;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: tocco,
        child: Tooltip(message: 'Apri la transazione', child: contenuto),
      ),
    );
  }
}

/// [riga] riletta dal database dopo una modifica; `null` se la transazione
/// non c'è più.
Future<RigaRegistro?> rigaAggiornata(
  DatabaseDuckySaving db,
  RigaRegistro riga,
) async {
  final t = await (db.select(
    db.transazioni,
  )..where((x) => x.id.equals(riga.transazione.id))).getSingleOrNull();
  if (t == null) return null;
  Future<String?> nomeConto(String? id) async => id == null
      ? null
      : (await (db.select(
          db.conti,
        )..where((c) => c.id.equals(id))).getSingleOrNull())?.nome;
  final categoria = t.categoriaId == null
      ? null
      : (await (db.select(
          db.categorie,
        )..where((c) => c.id.equals(t.categoriaId!))).getSingleOrNull())?.nome;
  final parti = t.trasferimentoId != null || t.saldoIniziale
      ? const <ParteTransazione>[]
      : await db.partiDi(t.id);
  return RigaRegistro(
    transazione: t,
    conto: await nomeConto(t.contoId) ?? riga.conto,
    categoria: parti.isEmpty ? categoria : (await db.nomiDivise())[t.id],
    contoCollegato: riga.contoCollegato,
    parti: parti,
    nomiParti: parti.isEmpty
        ? const {}
        : {for (final c in await db.select(db.categorie).get()) c.id: c.nome},
  );
}
