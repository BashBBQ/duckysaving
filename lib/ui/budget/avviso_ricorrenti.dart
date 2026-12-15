/// Avviso nel Budget quando ci sono ricorrenti arrivate a scadenza e ancora
/// da confermare: finché non si confermano non contano nel Budget.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../formati.dart';
import '../ricorrenti/schermata_ricorrenti.dart';
import '../stato_app.dart';
import '../tema.dart';

/// Fondo dell'avviso: un azzurro tenue, lo stesso della scelta dei mesi.
const _fondoAvviso = Color(0xFFEAF1FC);

/// Bordo dell'avviso.
const _bordoAvviso = Color(0xFFC9DAF6);

/// "1 ricorrente da confermare", "3 ricorrenti da confermare".
String testoAvvisoRicorrenti(int quante) => quante == 1
    ? '1 ricorrente da confermare'
    : '$quante ricorrenti da confermare';

/// Seconda riga dell'avviso: da quando sono in attesa e perché contano.
String dettaglioAvvisoRicorrenti(List<RigaDaConfermare> righe) {
  final prima = righe.first.scadenza.data;
  final dal = righe.length == 1
      ? 'Scadenza del ${dataCompleta(prima)}'
      : 'In attesa dal ${dataCompleta(prima)}';
  return '$dal · non conta${righe.length == 1 ? '' : 'no'} nel Budget '
      'finché non ${righe.length == 1 ? 'la' : 'le'} confermi';
}

/// "Previste fino a fine mese 150,00 €": le uscite ricorrenti che devono
/// ancora cadere nel mese in corso. Compare solo se [mese] è il mese di oggi
/// e c'è qualcosa da pagare. Su desktop sta accanto a "Speso nel mese".
class SpesePreviste extends StatelessWidget {
  const SpesePreviste({super.key, required this.mese, this.telefono = false});

  final Mese mese;
  final bool telefono;

  @override
  Widget build(BuildContext context) {
    if (!mese.contiene(DateTime.now())) return const SizedBox.shrink();
    return Osserva<({int totale, int variabili})>(
      chiave: mese,
      carica: (db) => db.spesePreviste(),
      caricamento: const SizedBox.shrink(),
      builder: (context, previste) {
        if (previste.totale <= 0 && previste.variabili <= 0) {
          return const SizedBox.shrink();
        }
        final stileTenue = stile(dimensione: 13, colore: Colori.testoTenue);
        final variabili = previste.variabili;
        final testo = Text.rich(
          key: const Key('spese-previste'),
          TextSpan(
            style: stileTenue,
            children: [
              const TextSpan(text: 'Previste fino a fine mese '),
              TextSpan(
                text: formattaImporto(previste.totale, conValuta: true),
                style: stile(dimensione: 13, peso: 600),
              ),
              if (variabili > 0)
                TextSpan(
                  text: variabili == 1
                      ? ' + 1 a importo variabile'
                      : ' + $variabili a importo variabile',
                ),
            ],
          ),
        );
        return telefono
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: testo,
              )
            : testo;
      },
    );
  }
}

/// L'avviso: compare solo se ci sono scadenze in attesa. Su desktop il
/// pulsante porta alla sezione Ricorrenti, sul telefono apre la schermata.
class AvvisoRicorrenti extends StatelessWidget {
  const AvvisoRicorrenti({super.key, this.telefono = false});

  final bool telefono;

  @override
  Widget build(BuildContext context) {
    return Osserva<List<RigaDaConfermare>>(
      carica: (db) => db.elencoDaConfermare(),
      caricamento: const SizedBox.shrink(),
      builder: (context, righe) {
        if (righe.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: telefono
              ? const EdgeInsets.fromLTRB(12, 10, 12, 2)
              : const EdgeInsets.only(top: 16),
          child: _Avviso(righe: righe, telefono: telefono),
        );
      },
    );
  }
}

class _Avviso extends StatelessWidget {
  const _Avviso({required this.righe, required this.telefono});

  final List<RigaDaConfermare> righe;
  final bool telefono;

  void _apri(BuildContext context) {
    if (telefono) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SchermataRicorrenti()),
      );
    } else {
      StatoApp.leggi(context).sezione = Sezione.ricorrenti;
    }
  }

  @override
  Widget build(BuildContext context) {
    final testi = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          testoAvvisoRicorrenti(righe.length),
          style: stile(peso: 600, colore: Colori.accentoScuro),
        ),
        Text(
          dettaglioAvvisoRicorrenti(righe),
          style: stile(dimensione: 12, colore: Colori.testoTenue),
        ),
      ],
    );
    return Material(
      key: const Key('avviso-ricorrenti'),
      color: _fondoAvviso,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: _bordoAvviso),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _apri(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              const Icon(
                Icons.event_repeat,
                size: 20,
                color: Colori.accentoScuro,
              ),
              const SizedBox(width: 12),
              Expanded(child: testi),
              const SizedBox(width: 8),
              if (telefono)
                const Icon(Icons.chevron_right, color: Colori.accentoScuro)
              else
                TextButton(
                  onPressed: () => _apri(context),
                  child: const Text('Vedi e conferma'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
