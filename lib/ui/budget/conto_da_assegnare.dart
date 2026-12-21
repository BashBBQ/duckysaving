// SPDX-License-Identifier: GPL-3.0-or-later
/// "Come si arriva a Da assegnare": il conto del mese, a scomparsa.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/budget.dart';
import '../../core/importo.dart';
import '../../l10n/contesto.dart';
import '../stato_app.dart';
import '../tema.dart';

String _euro(int centesimi) => formattaImporto(centesimi, conValuta: true);

String _soloMese(String nome) => nome.split(' ').first;

/// "Come si arriva a Da assegnare": il conto del mese, sempre visibile.
/// Mostra il rimasto del mese prima, gli sforamenti, i saldi iniziali (se ci
/// sono), le entrate e quanto si è messo nelle categorie. Con più mesi affiancati si mette un riquadro per
/// mese, uno accanto all'altro.
class ContoDaAssegnare extends StatelessWidget {
  const ContoDaAssegnare({
    super.key,
    required this.riepilogo,
    this.conNomeMese = false,
  });

  final RiepilogoBudget riepilogo;

  /// Titolo con il nome del mese, per distinguere i riquadri affiancati.
  final bool conNomeMese;

  @override
  Widget build(BuildContext context) {
    final r = riepilogo;
    final prima = _soloMese(r.mese.precedente.nome);
    final questo = _soloMese(r.mese.nome);
    final tenue = stile(dimensione: 13, colore: Colori.testoTenue);
    final forte = stile(dimensione: 13, peso: 600, cifre: true);

    Widget riga(String etichetta, int importo, {bool segno = true}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(etichetta, style: tenue)),
          Text(
            segno && importo > 0 ? '+${_euro(importo)}' : _euro(importo),
            style: forte,
          ),
        ],
      ),
    );

    return Container(
      key: const Key('conto-da-assegnare'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        border: Border.all(color: Colori.bordo),
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              conNomeMese
                  ? context.l.contoComeSiArrivaMese(questo)
                  : context.l.contoComeSiArriva,
              style: stile(dimensione: 13, peso: 600),
            ),
          ),
          riga(context.l.contoRimastoDa(prima), r.rimastoMesePrecedente),
          riga(context.l.contoSforamentiDi(prima), r.sforamentoMesePrecedente),
          if (r.saldiIniziali != 0)
            riga(context.l.contoSaldiIniziali, r.saldiIniziali),
          riga(context.l.contoEntrateDi(questo), r.entrateSole),
          if (r.numeroUsciteSenzaCategoria > 0) _rigaSenzaCategoria(context, r),
          riga(
            context.l.contoMessoNelleCategorie,
            -r.assegnatoMese,
            segno: false,
          ),
          const Divider(height: 12),
          riga(context.l.daAssegnare, r.daAssegnare, segno: false),
        ],
      ),
    );
  }
}

/// Riga toccabile con le uscite senza categoria del mese: apre il registro
/// con solo quelle.
Widget _rigaSenzaCategoria(BuildContext context, RiepilogoBudget r) {
  final n = r.numeroUsciteSenzaCategoria;
  final testo = context.l.speseSenzaCategoria(n);
  final importo = _euro(r.usciteSenzaCategoria);
  final avviso = Colori.attenzione;
  return Semantics(
    button: true,
    excludeSemantics: true,
    label: context.l.speseSenzaCategoriaEtichetta(testo, importo),
    child: InkWell(
      key: const Key('conto-senza-categoria'),
      onTap: () => StatoApp.leggi(context).apriSenzaCategoria(r.mese),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, size: 16, color: avviso),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                testo,
                style: stile(dimensione: 13, peso: 600, colore: avviso),
              ),
            ),
            Text(
              importo,
              style: stile(
                dimensione: 13,
                peso: 600,
                cifre: true,
                colore: avviso,
              ),
            ),
            Icon(Icons.chevron_right, size: 16, color: avviso),
          ],
        ),
      ),
    ),
  );
}

/// La stessa cosa, ma a scomparsa e chiusa di partenza: sul telefono lo spazio
/// è poco e il conto non deve togliere righe alla lista.
class ContoDaAssegnareATendina extends StatefulWidget {
  const ContoDaAssegnareATendina({super.key, required this.riepilogo});

  final RiepilogoBudget riepilogo;

  @override
  State<ContoDaAssegnareATendina> createState() =>
      _ContoDaAssegnareATendinaState();
}

class _ContoDaAssegnareATendinaState extends State<ContoDaAssegnareATendina> {
  bool _aperto = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          key: const Key('conto-da-assegnare-apri'),
          onPressed: () => setState(() => _aperto = !_aperto),
          icon: Icon(_aperto ? Icons.expand_less : Icons.expand_more, size: 18),
          label: Text(context.l.contoComeSiArriva),
        ),
        if (_aperto) ContoDaAssegnare(riepilogo: widget.riepilogo),
      ],
    );
  }
}
