/// Le schede del Report oltre a "Dove vanno i soldi": spesa per beneficiario,
/// andamento della spesa mese per mese, entrate e uscite in tabella e
/// patrimonio a fine mese.
library;

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../../core/filtro_report.dart';
import '../../core/andamento.dart';
import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../../l10n/contesto.dart';
import '../budget/spese_categoria.dart' show RigaSpesa, rigaAggiornata;
import '../dialoghi.dart' show apriNuovaTransazione;
import '../formati.dart';
import '../ordine_spese.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'grafici_report.dart';

part 'grafico_mesi.dart';
part 'report_andamento.dart';
part 'report_beneficiari.dart';
part 'report_entrate_uscite.dart';
part 'report_patrimonio.dart';

/// Colore del testo per gli importi negativi (come la pastiglia arancione).
const arancioneTesto = Color(0xFF8F3A0B);

/// Arancione chiaro dei debiti nel grafico del patrimonio.
const _arancioneDebiti = Color(0xFFF2B48C);

/// Azzurro delle attività nel grafico del patrimonio.
const _azzurroAttivita = Color(0xFFB7CEF4);

/// Colore di un gruppo nelle viste mese per mese: lo stesso delle altre
/// schede, perché dipende dalla posizione nel Budget.
Color coloreRiga(RigaMensile r) => r.id == null
    ? coloreNeutro
    : coloriGruppi[r.posizione % coloriGruppi.length];

/// "+703,97 €", "−120,00 €", "0,00 €".
String conSegno(int centesimi) =>
    centesimi > 0 ? '+${euro(centesimi)}' : euro(centesimi);

/// Sezione con titolo e spiegazione, su un riquadro bianco o sul fondo.
class SezioneReport extends StatelessWidget {
  const SezioneReport({
    super.key,
    required this.titolo,
    required this.spiegazione,
    required this.child,
    this.riquadro = true,
    this.telefono = false,
  });

  final String titolo;
  final String spiegazione;
  final Widget child;
  final bool riquadro;
  final bool telefono;

  @override
  Widget build(BuildContext context) {
    final contenuto = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titolo, style: stile(dimensione: 17, peso: 600)),
        const SizedBox(height: 4),
        Text(spiegazione, style: stile(colore: Colori.testoTenue)),
        const SizedBox(height: 12),
        child,
      ],
    );
    if (!riquadro) return contenuto;
    return Riquadro(
      child: Padding(
        padding: EdgeInsets.all(telefono ? 16 : 20),
        child: contenuto,
      ),
    );
  }
}

/// Un numero grande con l'etichetta sotto.
class NumeroReport extends StatelessWidget {
  const NumeroReport({
    super.key,
    required this.importo,
    required this.etichetta,
    this.colore,
    required this.telefono,
  });

  final String importo;
  final String etichetta;
  final Color? colore;
  final bool telefono;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          importo,
          style: stile(
            dimensione: telefono ? 22 : 26,
            peso: 700,
            titolo: true,
            cifre: true,
            colore: colore ?? Colori.testo,
          ),
        ),
        Text(
          etichetta,
          style: stile(dimensione: 13, colore: Colori.testoTenue),
        ),
      ],
    );
  }
}

Widget _titolo(String testo, bool telefono) => Text(
  testo,
  style: stile(dimensione: telefono ? 22 : 30, peso: 700, titolo: true),
);

Widget _vuoto(BuildContext context) =>
    Text(context.l.rpNessunImporto, style: stile(colore: Colori.testoTenue));

Color? _coloreSegno(int v) => v > 0
    ? Colori.accentoScuro
    : v < 0
    ? arancioneTesto
    : null;

class _Campione extends StatelessWidget {
  const _Campione(this.colore);

  final Color colore;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 12,
    height: 12,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: colore,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Beneficiari
