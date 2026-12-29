// SPDX-License-Identifier: GPL-3.0-or-later
/// Le transazioni che formano lo speso di una categoria in un mese, aperte
/// toccando la cifra "Speso" nel Budget o una categoria nel Report.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/filtro_report.dart';
import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../l10n/contesto.dart';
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
) => _mostraElenco(
  context,
  titolo: '${categoria.nome} · ${titoloMese(mese)}',
  chiave: (categoria.id, mese),
  carica: (db) => db.movimentiCategoria(categoria.id, mese),
  vuoto: context.l.nessunaSpesaCategoria(mese.nome),
);

/// Le transazioni di una categoria nel periodo del Report, con i suoi filtri.
/// [categoriaId] `null` sono le uscite senza categoria.
Future<void> mostraSpeseReport(
  BuildContext context, {
  required String? categoriaId,
  required String nome,
  required Mese inizio,
  required Mese fine,
  required FiltroReport filtro,
}) => _mostraElenco(
  context,
  titolo: '$nome · ${titoloPeriodo(inizio, fine)}',
  chiave: (categoriaId, inizio, fine, filtro),
  carica: (db) =>
      db.movimentiReportCategoria(categoriaId, inizio, fine, filtro: filtro),
  vuoto: context.l.nessunaSpesaPeriodo,
);

Future<void> _mostraElenco(
  BuildContext context, {
  required String titolo,
  required Object chiave,
  required Future<List<RigaRegistro>> Function(DatabaseDuckySaving) carica,
  required String vuoto,
}) {
  return showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        titolo,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 520,
        child: Osserva<List<RigaRegistro>>(
          chiave: chiave,
          carica: carica,
          caricamento: SizedBox(
            height: 120,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: contesto.l.caricamentoInCorso,
              ),
            ),
          ),
          builder: (context, righe) => _ElencoSpese(righe: righe, vuoto: vuoto),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contesto).pop(),
          child: Text(contesto.l.chiudi),
        ),
      ],
    ),
  );
}

class _ElencoSpese extends StatefulWidget {
  const _ElencoSpese({required this.righe, required this.vuoto});

  final List<RigaRegistro> righe;

  /// Il testo da mostrare senza transazioni.
  final String vuoto;

  @override
  State<_ElencoSpese> createState() => _ElencoSpeseState();
}

class _ElencoSpeseState extends State<_ElencoSpese> {
  var _ordine = const OrdineSpese();

  @override
  Widget build(BuildContext context) {
    final righe = widget.righe;
    if (righe.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
        child: Text(widget.vuoto, style: stile(colore: Colori.testoTenue)),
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
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Colori.bordo)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l.nTransazioni(righe.length),
                  style: stile(colore: Colori.testoTenue),
                ),
              ),
              Text(
                context.l.spesoImporto(formattaImporto(speso, conValuta: true)),
                style: stile(peso: 600, cifre: true),
              ),
            ],
          ),
        ),
        if (conEntrate)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(
              context.l.entrateRiducono,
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
    final testi = testiRiga(context.l, riga);
    final dettagli = [
      riga.conto,
      if (riga.divisa && riga.quota != null)
        context.l.parteDiImporto(formattaImporto(t.importo, conValuta: true)),
      if (conCategoria) testi.categoria,
      if (t.nota?.isNotEmpty ?? false) t.nota!,
    ];
    final entrata = riga.importo > 0;
    final contenuto = Container(
      decoration: BoxDecoration(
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
        child: Tooltip(message: context.l.apriLaTransazione, child: contenuto),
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
