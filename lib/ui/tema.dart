// SPDX-License-Identifier: GPL-3.0-or-later
/// Colori, caratteri e tema dell'app (vedi "Aspetto" in `docs/FUNZIONI.md`).
library;

import 'package:material_ui/material_ui.dart';

/// Come sono disposte le schermate: la barra laterale e le tabelle di sempre,
/// la barra in alto e le righe leggere, la barra a icone e i riquadri, le
/// carte per gruppo.
enum Disposizione { classica, alta, icone, carte }

/// Le tinte di un aspetto. I nomi dicono il ruolo, non il colore.
class Palette {
  const Palette({
    required this.fondo,
    required this.barra,
    required this.barraSelezione,
    required this.barraBordo,
    required this.barraTitolo,
    required this.barraTesto,
    required this.barraTestoTenue,
    required this.barraNegativo,
    required this.accento,
    required this.accentoScuro,
    required this.suAccento,
    required this.primario,
    required this.suPrimario,
    required this.testo,
    required this.testoTenue,
    required this.bordo,
    required this.bordoLeggero,
    required this.bordoCampo,
    required this.bordoPulsante,
    required this.superficie,
    required this.fondoGruppo,
    required this.fondoTotale,
    required this.fondoGruppoTelefono,
    required this.fondoSelezione,
    required this.fondoAvviso,
    required this.bordoAvviso,
    required this.fondoPositivo,
    required this.fondoGiallo,
    required this.testoGiallo,
    required this.fondoNegativo,
    required this.positivo,
    required this.avviso,
    required this.attenzione,
    required this.errore,
    required this.neutro,
    required this.attivita,
    required this.debiti,
    required this.gruppi,
    this.luminosita = Brightness.light,
    this.raggio = 8,
    this.raggioCarta = 12,
    this.ombra = 0,
    this.disposizione = Disposizione.classica,
  });

  final Color fondo;
  final Color barra;
  final Color barraSelezione;
  final Color barraBordo;
  final Color barraTitolo;
  final Color barraTesto;
  final Color barraTestoTenue;
  final Color barraNegativo;
  final Color accento;
  final Color accentoScuro;
  final Color suAccento;
  final Color primario;
  final Color suPrimario;
  final Color testo;
  final Color testoTenue;
  final Color bordo;
  final Color bordoLeggero;
  final Color bordoCampo;
  final Color bordoPulsante;
  final Color superficie;
  final Color fondoGruppo;
  final Color fondoTotale;
  final Color fondoGruppoTelefono;
  final Color fondoSelezione;
  final Color fondoAvviso;
  final Color bordoAvviso;
  final Color fondoPositivo;
  final Color fondoGiallo;
  final Color testoGiallo;
  final Color fondoNegativo;
  final Color positivo;
  final Color avviso;
  final Color attenzione;
  final Color errore;
  final Color neutro;
  final Color attivita;
  final Color debiti;

  /// Un colore per gruppo nei grafici.
  final List<Color> gruppi;
  final Brightness luminosita;

  /// Angoli di pulsanti e campi, angoli delle carte e loro rilievo.
  final double raggio;
  final double raggioCarta;
  final double ombra;

  final Disposizione disposizione;
}

const paletteClassica = Palette(
  fondo: Color(0xFFF5F6F8),
  barra: Color(0xFF16202E),
  barraSelezione: Color(0xFF2A3A52),
  barraBordo: Color(0xFF34445C),
  barraTitolo: Color(0xFFFFFFFF),
  barraTesto: Color(0xFFE8ECF2),
  barraTestoTenue: Color(0xFFA9B3C2),
  barraNegativo: Color(0xFFFFC9A3),
  accento: Color(0xFF1F5FD1),
  accentoScuro: Color(0xFF17479C),
  suAccento: Color(0xFFFFFFFF),
  primario: Color(0xFF1F5FD1),
  suPrimario: Color(0xFFFFFFFF),
  testo: Color(0xFF16202E),
  testoTenue: Color(0xFF4A5564),
  bordo: Color(0xFFE1E4EA),
  bordoLeggero: Color(0xFFECEEF2),
  bordoCampo: Color(0xFFC3C9D3),
  bordoPulsante: Color(0xFFD5D9E0),
  superficie: Color(0xFFFFFFFF),
  fondoGruppo: Color(0xFFF0F2F5),
  fondoTotale: Color(0xFFD9E5F8),
  fondoGruppoTelefono: Color(0xFFE9ECF1),
  fondoSelezione: Color(0xFFDCE8FB),
  fondoAvviso: Color(0xFFEAF1FC),
  bordoAvviso: Color(0xFFC9DAF6),
  fondoPositivo: Color(0xFFDDF3E6),
  fondoGiallo: Color(0xFFFFEFC2),
  testoGiallo: Color(0xFF6E4A00),
  fondoNegativo: Color(0xFFFBE3D2),
  positivo: Color(0xFF1B6B3A),
  avviso: Color(0xFF8F3A0B),
  attenzione: Color(0xFF9A4A00),
  errore: Color(0xFFB3261E),
  neutro: Color(0xFF9AA3AF),
  attivita: Color(0xFFB7CEF4),
  debiti: Color(0xFFF2B48C),
  gruppi: [
    Color(0xFF1F5FD1),
    Color(0xFFD9622B),
    Color(0xFF16956A),
    Color(0xFFB98200),
    Color(0xFFC94F80),
    Color(0xFF6250D6),
    Color(0xFF1A8599),
    Color(0xFF8A6A3D),
  ],
);

const palettePaperella = Palette(
  fondo: Color(0xFFFFF6DC),
  barra: Color(0xFFFFEAB0),
  barraSelezione: Color(0xFFFFFDF6),
  barraBordo: Color(0xFFE8C767),
  barraTitolo: Color(0xFF3D2B12),
  barraTesto: Color(0xFF5A4320),
  barraTestoTenue: Color(0xFF6B5428),
  barraNegativo: Color(0xFF9C3208),
  accento: Color(0xFF8A5300),
  accentoScuro: Color(0xFF704300),
  suAccento: Color(0xFFFFFFFF),
  primario: Color(0xFFFFB81F),
  suPrimario: Color(0xFF3D2B12),
  testo: Color(0xFF3D2B12),
  testoTenue: Color(0xFF6B5734),
  bordo: Color(0xFFF1E3BD),
  bordoLeggero: Color(0xFFF7EDCF),
  bordoCampo: Color(0xFFD9C48A),
  bordoPulsante: Color(0xFFD9C48A),
  superficie: Color(0xFFFFFDF6),
  fondoGruppo: Color(0xFFFCF0CC),
  fondoTotale: Color(0xFFFFE9A8),
  fondoGruppoTelefono: Color(0xFFF9EBC0),
  fondoSelezione: Color(0xFFFFE9A8),
  fondoAvviso: Color(0xFFFFF0C2),
  bordoAvviso: Color(0xFFF0CF74),
  fondoPositivo: Color(0xFFDDF3E6),
  fondoGiallo: Color(0xFFFFEFC2),
  testoGiallo: Color(0xFF6E4A00),
  fondoNegativo: Color(0xFFFFE3D1),
  positivo: Color(0xFF1B6B3A),
  avviso: Color(0xFF8F3A0B),
  attenzione: Color(0xFF9A4A00),
  errore: Color(0xFFB3261E),
  neutro: Color(0xFFA89C80),
  attivita: Color(0xFFB5E2DB),
  debiti: Color(0xFFFFC59E),
  raggio: 14,
  raggioCarta: 24,
  ombra: 2,
  disposizione: Disposizione.carte,
  gruppi: [
    Color(0xFFE69A00),
    Color(0xFFD9622B),
    Color(0xFF1F9384),
    Color(0xFFC94F80),
    Color(0xFF6250D6),
    Color(0xFF1A8599),
    Color(0xFFB98200),
    Color(0xFF8A6A3D),
  ],
);

const paletteNotte = Palette(
  fondo: Color(0xFF090B10),
  barra: Color(0xFF050609),
  barraSelezione: Color(0xFF1B2030),
  barraBordo: Color(0xFF262C3B),
  barraTitolo: Color(0xFFF4F6FB),
  barraTesto: Color(0xFFE6E9F2),
  barraTestoTenue: Color(0xFF8D95A8),
  barraNegativo: Color(0xFFFF8A70),
  accento: Color(0xFFC8F527),
  accentoScuro: Color(0xFFD9F97A),
  suAccento: Color(0xFF000000),
  primario: Color(0xFFC8F527),
  suPrimario: Color(0xFF000000),
  testo: Color(0xFFF4F6FB),
  testoTenue: Color(0xFF9AA2B6),
  bordo: Color(0xFF262C3B),
  bordoLeggero: Color(0xFF1F2432),
  bordoCampo: Color(0xFF3A4256),
  bordoPulsante: Color(0xFF3A4256),
  superficie: Color(0xFF141822),
  fondoGruppo: Color(0xFF1B2030),
  fondoTotale: Color(0xFF262E12),
  fondoGruppoTelefono: Color(0xFF1B2030),
  fondoSelezione: Color(0xFF2A3314),
  fondoAvviso: Color(0xFF1E2A10),
  bordoAvviso: Color(0xFF4A5E18),
  fondoPositivo: Color(0xFF12301F),
  fondoGiallo: Color(0xFF332B0C),
  testoGiallo: Color(0xFFFFD66B),
  fondoNegativo: Color(0xFF3A1C16),
  positivo: Color(0xFF5FD68B),
  avviso: Color(0xFFFF8A70),
  attenzione: Color(0xFFFFB45C),
  errore: Color(0xFFFF7A70),
  neutro: Color(0xFF5C6478),
  attivita: Color(0xFF2F6E86),
  debiti: Color(0xFF9A4A36),
  raggio: 10,
  raggioCarta: 16,
  disposizione: Disposizione.icone,
  gruppi: [
    Color(0xFFC8F527),
    Color(0xFF3FDCFF),
    Color(0xFFFF6FAE),
    Color(0xFFFFB45C),
    Color(0xFFA78BFA),
    Color(0xFF34D399),
    Color(0xFFFFD66B),
    Color(0xFFC4A484),
  ],
  luminosita: Brightness.dark,
);

const paletteNebbia = Palette(
  fondo: Color(0xFFFAFAF7),
  barra: Color(0xFFF1F2EE),
  barraSelezione: Color(0xFFE3F2EE),
  barraBordo: Color(0xFFE0E2DC),
  barraTitolo: Color(0xFF1C2230),
  barraTesto: Color(0xFF3A4152),
  barraTestoTenue: Color(0xFF5F6675),
  barraNegativo: Color(0xFFA8390A),
  accento: Color(0xFF0E7C6B),
  accentoScuro: Color(0xFF0A5C4F),
  suAccento: Color(0xFFFFFFFF),
  primario: Color(0xFF0E7C6B),
  suPrimario: Color(0xFFFFFFFF),
  testo: Color(0xFF1C2230),
  testoTenue: Color(0xFF5F6675),
  bordo: Color(0xFFE7E8E3),
  bordoLeggero: Color(0xFFEFF0EC),
  bordoCampo: Color(0xFFC9CCC4),
  bordoPulsante: Color(0xFFD8DAD3),
  superficie: Color(0xFFFFFFFF),
  fondoGruppo: Color(0xFFF5F6F2),
  fondoTotale: Color(0xFFE3F2EE),
  fondoGruppoTelefono: Color(0xFFF0F1EC),
  fondoSelezione: Color(0xFFE3F2EE),
  fondoAvviso: Color(0xFFEEF6F4),
  bordoAvviso: Color(0xFFC7E2DB),
  fondoPositivo: Color(0xFFDDF3E6),
  fondoGiallo: Color(0xFFFFEFC2),
  testoGiallo: Color(0xFF6E4A00),
  fondoNegativo: Color(0xFFFDEEE6),
  positivo: Color(0xFF1B6B3A),
  avviso: Color(0xFF9A3412),
  attenzione: Color(0xFF9A4A00),
  errore: Color(0xFFB3261E),
  neutro: Color(0xFF9AA0A8),
  attivita: Color(0xFFB9DDD6),
  debiti: Color(0xFFF2B48C),
  raggio: 6,
  raggioCarta: 8,
  disposizione: Disposizione.alta,
  gruppi: [
    Color(0xFF0E7C6B),
    Color(0xFF5B6B8C),
    Color(0xFFC08A2E),
    Color(0xFFC94F80),
    Color(0xFF6250D6),
    Color(0xFF1A8599),
    Color(0xFF8A6A3D),
    Color(0xFFD9622B),
  ],
);

/// Gli aspetti che si possono scegliere.
enum Aspetto {
  classico(paletteClassica),
  paperella(palettePaperella),
  notte(paletteNotte),
  nebbia(paletteNebbia);

  const Aspetto(this.palette);

  final Palette palette;
}

/// I colori dell'aspetto in uso.
abstract final class Colori {
  static Palette attuale = paletteClassica;

  static Disposizione get disposizione => attuale.disposizione;
  static double get raggio => attuale.raggio;
  static double get raggioCarta => attuale.raggioCarta;
  static Color get fondo => attuale.fondo;
  static Color get barra => attuale.barra;
  static Color get barraSelezione => attuale.barraSelezione;
  static Color get barraBordo => attuale.barraBordo;
  static Color get barraTitolo => attuale.barraTitolo;
  static Color get barraTesto => attuale.barraTesto;
  static Color get barraTestoTenue => attuale.barraTestoTenue;
  static Color get barraNegativo => attuale.barraNegativo;
  static Color get accento => attuale.accento;
  static Color get accentoScuro => attuale.accentoScuro;
  static Color get suAccento => attuale.suAccento;
  static Color get primario => attuale.primario;
  static Color get suPrimario => attuale.suPrimario;
  static Color get testo => attuale.testo;
  static Color get testoTenue => attuale.testoTenue;
  static Color get bordo => attuale.bordo;
  static Color get bordoLeggero => attuale.bordoLeggero;
  static Color get bordoCampo => attuale.bordoCampo;
  static Color get bordoPulsante => attuale.bordoPulsante;
  static Color get superficie => attuale.superficie;
  static Color get fondoGruppo => attuale.fondoGruppo;
  static Color get fondoTotale => attuale.fondoTotale;
  static Color get fondoGruppoTelefono => attuale.fondoGruppoTelefono;
  static Color get fondoSelezione => attuale.fondoSelezione;
  static Color get fondoAvviso => attuale.fondoAvviso;
  static Color get bordoAvviso => attuale.bordoAvviso;
  static Color get fondoPositivo => attuale.fondoPositivo;
  static Color get fondoGiallo => attuale.fondoGiallo;
  static Color get testoGiallo => attuale.testoGiallo;
  static Color get fondoNegativo => attuale.fondoNegativo;
  static Color get positivo => attuale.positivo;
  static Color get avviso => attuale.avviso;
  static Color get attenzione => attuale.attenzione;
  static Color get errore => attuale.errore;
  static Color get neutro => attuale.neutro;
  static Color get attivita => attuale.attivita;
  static Color get debiti => attuale.debiti;
}

/// Colori della "pastiglia" del disponibile: blu se positivo, grigio se zero,
/// arancione se negativo.
({Color fondo, Color testo}) coloriDisponibile(int centesimi) {
  if (centesimi > 0) {
    return (fondo: Colori.fondoSelezione, testo: Colori.accentoScuro);
  }
  if (centesimi == 0) {
    return (fondo: Colori.bordoLeggero, testo: Colori.testoTenue);
  }
  return (fondo: Colori.fondoNegativo, testo: Colori.avviso);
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
    brightness: Colori.attuale.luminosita,
    primary: Colori.accento,
    onPrimary: Colori.suAccento,
    surface: Colori.superficie,
    onSurface: Colori.testo,
  );
  final base = ThemeData(
    colorScheme: schema,
    scaffoldBackgroundColor: Colori.fondo,
    fontFamily: 'Inter',
  );
  final bordoCampo = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Colori.raggio),
    borderSide: BorderSide(color: Colori.bordoCampo),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: 'Inter',
      bodyColor: Colori.testo,
      displayColor: Colori.testo,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colori.superficie,
      border: bordoCampo,
      enabledBorder: bordoCampo,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colori.primario,
        foregroundColor: Colori.suPrimario,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Colori.raggio),
        ),
        textStyle: stile(peso: 600, dimensione: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        foregroundColor: Colori.testo,
        backgroundColor: Colori.superficie,
        side: BorderSide(color: Colori.bordoPulsante),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Colori.raggio),
        ),
        textStyle: stile(peso: 600, dimensione: 14),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: Colori.superficie),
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
      color: Colori.superficie,
      elevation: Colori.attuale.ombra,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colori.bordo),
        borderRadius: BorderRadius.circular(Colori.raggioCarta),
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
