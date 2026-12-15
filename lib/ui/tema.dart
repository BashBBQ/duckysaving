/// Colori, caratteri e tema dell'app (vedi "Aspetto" in `docs/FUNZIONI.md`).
library;

import 'package:material_ui/material_ui.dart';

abstract final class Colori {
  static const fondo = Color(0xFFF5F6F8);
  static const barra = Color(0xFF16202E);
  static const barraSelezione = Color(0xFF2A3A52);
  static const barraBordo = Color(0xFF34445C);
  static const barraTesto = Color(0xFFE8ECF2);
  static const barraTestoTenue = Color(0xFFA9B3C2);
  static const barraNegativo = Color(0xFFFFC9A3);

  static const accento = Color(0xFF1F5FD1);
  static const accentoScuro = Color(0xFF17479C);

  static const testo = Color(0xFF16202E);
  static const testoTenue = Color(0xFF4A5564);
  static const bordo = Color(0xFFE1E4EA);
  static const bordoLeggero = Color(0xFFECEEF2);
  static const bordoCampo = Color(0xFFC3C9D3);
  static const fondoGruppo = Color(0xFFF0F2F5);
  static const fondoTotale = Color(0xFFD9E5F8);
  static const fondoGruppoTelefono = Color(0xFFE9ECF1);
  static const bianco = Color(0xFFFFFFFF);

  /// Testi di stato: tutto torna, da controllare, da risolvere.
  static const positivo = Color(0xFF1B6B3A);
  static const avviso = Color(0xFF8F3A0B);
  static const errore = Color(0xFFB3261E);
}

/// Colori della "pastiglia" del disponibile: blu se positivo, grigio se zero,
/// arancione se negativo.
({Color fondo, Color testo}) coloriDisponibile(int centesimi) {
  if (centesimi > 0) {
    return (fondo: const Color(0xFFDCE8FB), testo: Colori.accentoScuro);
  }
  if (centesimi == 0) {
    return (fondo: Colori.bordoLeggero, testo: Colori.testoTenue);
  }
  return (fondo: const Color(0xFFFBE3D2), testo: const Color(0xFF8F3A0B));
}

/// Stile di testo con il peso applicato anche all'asse dei caratteri
/// variabili, così Inter e Space Grotesk mostrano davvero il grassetto.
TextStyle stile({
  double? dimensione,
  int peso = 400,
  Color? colore,
  bool titolo = false,
  bool cifre = false,
  double? spaziatura,
}) {
  return TextStyle(
    fontFamily: titolo ? 'SpaceGrotesk' : 'Inter',
    fontSize: dimensione,
    fontWeight: FontWeight.values[(peso ~/ 100 - 1).clamp(0, 8)],
    fontVariations: [FontVariation.weight(peso.toDouble())],
    fontFeatures: cifre ? const [FontFeature.tabularFigures()] : null,
    color: colore,
    letterSpacing: spaziatura,
  );
}

/// Etichetta maiuscola delle intestazioni di tabella.
TextStyle get stileIntestazione => stile(
  dimensione: 12,
  peso: 600,
  colore: Colori.testoTenue,
  spaziatura: 0.7,
);

ThemeData temaDuckySaving() {
  final schema = ColorScheme.fromSeed(
    seedColor: Colori.accento,
    primary: Colori.accento,
    surface: Colori.bianco,
  );
  final base = ThemeData(
    colorScheme: schema,
    scaffoldBackgroundColor: Colori.fondo,
    fontFamily: 'Inter',
  );
  final bordoCampo = OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Colori.bordoCampo),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: Colori.testo,
      displayColor: Colori.testo,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colori.bianco,
      border: bordoCampo,
      enabledBorder: bordoCampo,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: stile(peso: 600, dimensione: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        foregroundColor: Colori.testo,
        backgroundColor: Colori.bianco,
        side: const BorderSide(color: Color(0xFFD5D9E0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: stile(peso: 600, dimensione: 14),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Colori.bianco),
  );
}

/// Riquadro bianco con bordo, usato per le tabelle.
class Riquadro extends StatelessWidget {
  const Riquadro({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Material e non Container: le righe toccabili mostrano l'effetto al tocco.
    return Material(
      color: Colori.bianco,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Importo disponibile in una pastiglia colorata.
class PastigliaImporto extends StatelessWidget {
  const PastigliaImporto({
    super.key,
    required this.testo,
    required this.centesimi,
  });

  final String testo;
  final int centesimi;

  @override
  Widget build(BuildContext context) {
    final c = coloriDisponibile(centesimi);
    // Il colore non basta: a voce si dice anche se il disponibile è sforato.
    return Semantics(
      label: centesimi < 0 ? '$testo, sforato' : testo,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: c.fondo,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          testo,
          style: stile(peso: 600, colore: c.testo, cifre: true, dimensione: 14),
          maxLines: 1,
        ),
      ),
    );
  }
}
