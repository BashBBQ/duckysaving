// SPDX-License-Identifier: GPL-3.0-or-later
/// Lettura di fogli di calcolo come tabelle di celle: file `.xlsx` (anche
/// quelli scaricati da Google Fogli) e file CSV, compresi gli estratti conto
/// delle banche.
///
/// Solo lettura, più la scrittura del modello da compilare: il codice è
/// indipendente dal database e da Flutter.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../l10n/contesto.dart';

/// Errore sollevato quando un file non si riesce a leggere come foglio.
class FoglioNonValido implements Exception {
  FoglioNonValido(this.testo);

  final Messaggio testo;

  /// Il messaggio in italiano, per i registri e i test.
  String get messaggio => testo(lProvvisoria);

  @override
  String toString() => messaggio;
}

/// Una cella. Nei file `.xlsx` le date e gli importi sono spesso numeri:
/// [numero] è vero e [testo] contiene il numero come lo scrive il file
/// ("45612", "-12.5", "1.2E-2"), senza passare dalla virgola mobile.
class Cella {
  const Cella(this.testo, {this.numero = false, this.data1904 = false});

  static const vuota = Cella('');

  final String testo;
  final bool numero;

  /// Il file conta le date dal 1904: vale solo se la cella si legge come data.
  final bool data1904;

  bool get isEmpty => testo.trim().isEmpty;

  @override
  String toString() => testo;
}

/// Un foglio: nome e righe. La riga di indice `i` è la riga `i + 1` del
/// foglio di calcolo, anche quando è vuota, così i messaggi di errore
/// indicano lo stesso numero che si vede in Excel.
class Foglio {
  Foglio(this.nome, this.righe);

  final String nome;
  final List<List<Cella>> righe;

  /// Numero di colonne della riga più lunga.
  int get colonne =>
      righe.fold(0, (massimo, r) => r.length > massimo ? r.length : massimo);

  Cella cella(int riga, int colonna) {
    if (riga < 0 || riga >= righe.length) return Cella.vuota;
    final r = righe[riga];
    return colonna >= 0 && colonna < r.length ? r[colonna] : Cella.vuota;
  }
}

/// Lettera della colonna come in Excel: 0 → "A", 26 → "AA".
String letteraColonna(int indice) {
  var n = indice + 1;
  final buffer = StringBuffer();
  while (n > 0) {
    final resto = (n - 1) % 26;
    buffer.write(String.fromCharCode(0x41 + resto));
    n = (n - 1) ~/ 26;
  }
  return buffer.toString().split('').reversed.join();
}

/// Righe e colonne di un foglio di Excel: oltre, il file è costruito apposta.
const _maxRighe = 1048576;
const _maxColonne = 16384;

int _indiceColonna(String lettere) {
  var n = 0;
  for (final c in lettere.toUpperCase().codeUnits) {
    n = n * 26 + (c - 0x40);
    // Basta sapere che è oltre: così il conto non va in overflow.
    if (n > _maxColonne) break;
  }
  return n - 1;
}

/// Vero se [byte] sembra un archivio ZIP, cioè un file `.xlsx`.
bool sembraXlsx(Uint8List byte) =>
    byte.length > 4 && byte[0] == 0x50 && byte[1] == 0x4B;

/// Legge un file scelto dall'utente: `.xlsx` oppure testo CSV.
List<Foglio> leggiFoglioDiCalcolo(String nomeFile, Uint8List byte) {
  if (sembraXlsx(byte)) return leggiXlsx(byte);
  final testo = testoDaByte(byte);
  if (testo.trimLeft().startsWith('<')) {
    throw FoglioNonValido((l) => l.impErrNonFoglio(nomeFile));
  }
  final nome = nomeFile.replaceFirst(RegExp(r'\.[^.]*$'), '');
  return [Foglio(nome, leggiRigheCsv(testo))];
}

// ---------------------------------------------------------------------------
// Testo e CSV

/// Testo di un file: UTF-8 (con o senza BOM), UTF-16 come lo salva a volte
/// Windows, altrimenti Latin-1 (molti estratti conto delle banche).
String testoDaByte(Uint8List byte) {
  if (byte.length >= 2 && byte[0] == 0xFF && byte[1] == 0xFE) {
    return String.fromCharCodes(
      Uint16List.sublistView(
        Uint8List.fromList(byte.sublist(2, byte.length - byte.length % 2)),
      ),
    );
  }
  try {
    return utf8.decode(byte);
  } on FormatException {
    return latin1.decode(byte);
  }
}

/// Il separatore più frequente nelle prime righe, fuori dalle virgolette:
/// tabulazione, punto e virgola o virgola. Gli estratti conto hanno spesso
/// righe di presentazione prima delle colonne, per questo non basta la
/// prima riga.
String separatoreCsv(String testo) {
  const candidati = ['\t', ';', ','];
  // Per ogni riga, quante volte compare ogni candidato fuori dalle virgolette.
  final righe = <Map<String, int>>[];
  var riga = <String, int>{};
  var traVirgolette = false;
  for (var i = 0; i < testo.length && righe.length < 30; i++) {
    final c = testo[i];
    if (c == '"') {
      traVirgolette = !traVirgolette;
    } else if (!traVirgolette) {
      if (c == '\n') {
        if (riga.isNotEmpty) righe.add(riga);
        riga = {};
      } else if (candidati.contains(c)) {
        riga[c] = (riga[c] ?? 0) + 1;
      }
    }
  }
  if (riga.isNotEmpty) righe.add(riga);

  // Il separatore è quello che compare lo stesso numero di volte in più
  // righe; a parità, nell'ordine di [candidati].
  var migliore = ',';
  var massimo = 0;
  for (final s in candidati) {
    final volte = <int, int>{};
    for (final r in righe) {
      if (r[s] case final n?) volte[n] = (volte[n] ?? 0) + 1;
    }
    final uguali = volte.values.fold(0, (m, v) => v > m ? v : m);
    if (uguali > massimo) (migliore, massimo) = (s, uguali);
  }
  return migliore;
}

/// Legge un CSV come righe di celle: campi tra virgolette con `""` per le
/// virgolette interne, eventuale BOM iniziale, righe di Windows o Unix. Le
/// righe vuote restano (vuote), così la numerazione coincide con il file.
List<List<Cella>> leggiRigheCsv(String testo, {String? separatore}) => [
  for (final r in righeCsv(testo, separatore: separatore))
    [for (final c in r) Cella(c.trim())],
];

/// Come [leggiRigheCsv], ma con il testo dei campi così com'è.
List<List<String>> righeCsv(String testo, {String? separatore}) {
  if (testo.startsWith('﻿')) testo = testo.substring(1);
  final sep = separatore ?? separatoreCsv(testo);
  final righe = <List<String>>[];
  var riga = <String>[];
  final campo = StringBuffer();
  var traVirgolette = false;
  var rigaIniziata = false;

  void chiudiCampo() {
    riga.add(campo.toString());
    campo.clear();
  }

  void chiudiRiga() {
    chiudiCampo();
    righe.add(riga.length == 1 && riga.first.isEmpty ? <String>[] : riga);
    riga = <String>[];
    rigaIniziata = false;
  }

  for (var i = 0; i < testo.length; i++) {
    final c = testo[i];
    if (traVirgolette) {
      if (c == '"') {
        if (i + 1 < testo.length && testo[i + 1] == '"') {
          campo.write('"');
          i++;
        } else {
          traVirgolette = false;
        }
      } else {
        campo.write(c);
      }
      continue;
    }
    if (c == '"') {
      traVirgolette = true;
      rigaIniziata = true;
    } else if (c == sep) {
      chiudiCampo();
      rigaIniziata = true;
    } else if (c == '\n') {
      chiudiRiga();
    } else if (c == '\r') {
      // Le righe di Windows finiscono con \r\n: si ignora \r.
    } else {
      campo.write(c);
      rigaIniziata = true;
    }
  }
  if (rigaIniziata || campo.isNotEmpty) chiudiRiga();
  // Le righe vuote in fondo non servono.
  while (righe.isNotEmpty && righe.last.isEmpty) {
    righe.removeLast();
  }
  return righe;
}

// ---------------------------------------------------------------------------
// XLSX

Iterable<XmlElement> _elementi(XmlNode nodo, String nome) =>
    nodo.descendantElements.where((e) => e.localName == nome);

String? _attributo(XmlElement e, String nome) {
  for (final a in e.attributes) {
    if (a.localName == nome) return a.value;
  }
  return null;
}

/// Limiti di un file `.xlsx`: oltre questi non si legge, per non esaurire la
/// memoria con un file enorme o costruito apposta.
class LimitiXlsx {
  const LimitiXlsx({
    this.byteFile = 100 * 1024 * 1024,
    this.byteDecompressi = 200 * 1024 * 1024,
    this.voci = 2000,
  });

  /// Dimensione massima del file.
  final int byteFile;

  /// Totale massimo dei dati decompressi.
  final int byteDecompressi;

  /// Numero massimo di file dentro l'archivio.
  final int voci;

  /// Errore se un file di [byte] byte è troppo grande.
  void controllaFile(int byte) {
    if (byte > byteFile) {
      throw FoglioNonValido(
        (l) => l.impErrFileTroppoGrande(byteFile ~/ (1024 * 1024)),
      );
    }
  }

  FoglioNonValido get _troppiDati => FoglioNonValido(
    (l) => l.impErrXlsxTroppiDati(byteDecompressi ~/ (1024 * 1024)),
  );
}

/// L'archivio di un `.xlsx` aperto, con il conto dei dati letti.
class _Xlsx {
  _Xlsx(this.archivio, this.limiti);

  final Archive archivio;
  final LimitiXlsx limiti;
  var _letti = 0;

  /// Controlla l'indice dell'archivio prima di decomprimere qualsiasi cosa:
  /// numero di voci e dimensioni dichiarate (poi la libreria non lascia che
  /// una voce superi la sua).
  static _Xlsx apri(Uint8List byte, LimitiXlsx limiti) {
    limiti.controllaFile(byte.length);
    final nonValido = FoglioNonValido((l) => l.impErrXlsxNonValido);
    try {
      var voci = 0;
      var totale = 0;
      for (final v in ZipDirectory().headers(
        InputMemoryStream(byte),
        files: false,
      )) {
        if (++voci > limiti.voci) {
          throw FoglioNonValido((l) => l.impErrXlsxTroppeVoci(limiti.voci));
        }
        // Un collegamento simbolico si decomprimerebbe già all'apertura, e
        // in un .xlsx non ce ne sono.
        final simbolico =
            v.versionMadeBy >> 8 == 3 &&
            (v.externalFileAttributes >> 16) & 0xf000 == 0xa000;
        if (simbolico || v.uncompressedSize < 0) throw nonValido;
        if (v.uncompressedSize > limiti.byteDecompressi - totale) {
          throw limiti._troppiDati;
        }
        totale += v.uncompressedSize;
      }
      return _Xlsx(ZipDecoder().decodeBytes(byte), limiti);
    } on FoglioNonValido {
      rethrow;
    } catch (_) {
      throw nonValido;
    }
  }

  /// La voce [percorso] come documento XML, `null` se non c'è.
  XmlDocument? xml(String percorso) {
    final file = archivio.findFile(percorso);
    if (file == null) return null;
    final Uint8List contenuto;
    try {
      contenuto = file.content;
    } on ArchiveException {
      // La voce è rotta o più grande di quanto dichiara.
      throw FoglioNonValido((l) => l.impErrXlsxNonValido);
    }
    // Si conta ogni lettura: più schede possono puntare alla stessa voce.
    _letti += contenuto.length;
    if (_letti > limiti.byteDecompressi) throw limiti._troppiDati;
    return XmlDocument.parse(utf8.decode(contenuto, allowMalformed: true));
  }
}

/// Testo di un elemento `<si>` o `<is>`: unisce i pezzi `<t>` (anche quelli
/// formattati diversamente), senza le guide fonetiche.
String _testoRicco(XmlElement e) {
  final buffer = StringBuffer();
  for (final t in _elementi(e, 't')) {
    if (t.ancestors.whereType<XmlElement>().any((a) => a.localName == 'rPh')) {
      continue;
    }
    buffer.write(t.innerText);
  }
  return buffer.toString();
}

/// Legge tutti i fogli di un file `.xlsx`, nell'ordine delle schede.
///
/// Si leggono i valori delle celle (per le formule, l'ultimo risultato
/// salvato), non i formati: una data è il numero di giorni di Excel e sarà
/// la mappatura delle colonne a dire che è una data.
List<Foglio> leggiXlsx(
  Uint8List byte, {
  LimitiXlsx limiti = const LimitiXlsx(),
}) {
  final xlsx = _Xlsx.apri(byte, limiti);
  final libro = xlsx.xml('xl/workbook.xml');
  if (libro == null) {
    throw FoglioNonValido((l) => l.impErrNonXlsx);
  }

  final collegamenti = <String, String>{};
  final rels = xlsx.xml('xl/_rels/workbook.xml.rels');
  if (rels != null) {
    for (final r in _elementi(rels, 'Relationship')) {
      final id = _attributo(r, 'Id');
      var destinazione = _attributo(r, 'Target');
      if (id == null || destinazione == null) continue;
      destinazione = destinazione.startsWith('/')
          ? destinazione.substring(1)
          : 'xl/$destinazione';
      collegamenti[id] = destinazione;
    }
  }

  final condivise = <String>[];
  final ss = xlsx.xml('xl/sharedStrings.xml');
  if (ss != null) {
    for (final si in _elementi(ss, 'si')) {
      condivise.add(_testoRicco(si));
    }
  }

  final data1904 = _elementi(
    libro,
    'workbookPr',
  ).any((e) => const ['1', 'true'].contains(_attributo(e, 'date1904')));

  final fogli = <Foglio>[];
  var n = 0;
  for (final s in _elementi(libro, 'sheet')) {
    n++;
    final nome = _attributo(s, 'name') ?? 'Foglio $n';
    final id = s.attributes
        .where((a) => a.localName == 'id' && a.name.prefix != null)
        .map((a) => a.value)
        .firstOrNull;
    final percorso = collegamenti[id] ?? 'xl/worksheets/sheet$n.xml';
    final doc = xlsx.xml(percorso);
    if (doc == null) continue;
    fogli.add(Foglio(nome, _righeFoglio(doc, condivise, data1904)));
  }
  if (fogli.isEmpty) throw FoglioNonValido((l) => l.impErrXlsxSenzaFogli);
  return fogli;
}

FoglioNonValido _fuoriLimite() =>
    FoglioNonValido((l) => l.impErrXlsxFuoriLimite);

List<List<Cella>> _righeFoglio(
  XmlDocument doc,
  List<String> condivise,
  bool data1904,
) {
  final righe = <List<Cella>>[];
  var prossimaRiga = 0;
  for (final r in _elementi(doc, 'row')) {
    final numero = int.tryParse(_attributo(r, 'r') ?? '');
    final indice = numero != null ? numero - 1 : prossimaRiga;
    if (indice >= _maxRighe) throw _fuoriLimite();
    while (righe.length < indice) {
      righe.add(<Cella>[]);
    }
    final celle = <Cella>[];
    var prossimaColonna = 0;
    for (final c in r.childElements.where((e) => e.localName == 'c')) {
      final rif = _attributo(c, 'r');
      final lettere = rif == null
          ? null
          : RegExp(r'^[A-Za-z]+').firstMatch(rif)?.group(0);
      final colonna = lettere == null
          ? prossimaColonna
          : _indiceColonna(lettere);
      if (colonna >= _maxColonne) throw _fuoriLimite();
      prossimaColonna = colonna + 1;
      final cella = _cella(c, condivise, data1904);
      if (cella.isEmpty) continue;
      while (celle.length < colonna) {
        celle.add(Cella.vuota);
      }
      celle.add(cella);
    }
    if (indice < righe.length) {
      righe[indice] = celle;
    } else {
      righe.add(celle);
    }
    prossimaRiga = indice + 1;
  }
  while (righe.isNotEmpty && righe.last.isEmpty) {
    righe.removeLast();
  }
  return righe;
}

Cella _cella(XmlElement c, List<String> condivise, bool data1904) {
  final tipo = _attributo(c, 't');
  final v = c.childElements.where((e) => e.localName == 'v').firstOrNull;
  final valore = v?.innerText ?? '';
  switch (tipo) {
    case 's':
      final i = int.tryParse(valore.trim());
      return Cella(
        i != null && i >= 0 && i < condivise.length ? condivise[i].trim() : '',
      );
    case 'inlineStr':
      final is_ = c.childElements.where((e) => e.localName == 'is').firstOrNull;
      return Cella(is_ == null ? '' : _testoRicco(is_).trim());
    case 'str':
      return Cella(valore.trim());
    case 'b':
      return Cella(valore.trim() == '1' ? 'VERO' : 'FALSO');
    case 'e':
      return Cella.vuota;
    default:
      final t = valore.trim();
      return t.isEmpty
          ? Cella.vuota
          : Cella(t, numero: true, data1904: data1904);
  }
}

// ---------------------------------------------------------------------------
// Scrittura (il modello da compilare)

String _escape(String testo) => testo
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Cella numerica di un foglio da scrivere: un importo, che Excel mostra
/// con due decimali e può sommare. Nel file si scrive come testo decimale
/// ricavato dai centesimi, senza passare per la virgola mobile.
class ImportoCella {
  const ImportoCella(this.centesimi);
  final int centesimi;

  String get _decimale {
    final cifre = centesimi.abs().toString().padLeft(3, '0');
    final segno = centesimi < 0 ? '-' : '';
    return '$segno${cifre.substring(0, cifre.length - 2)}.'
        '${cifre.substring(cifre.length - 2)}';
  }
}

/// Cella con una data, che Excel mostra come data: nel formato del sistema
/// o, con [iso], come aaaa-mm-gg.
class DataCella {
  const DataCella(this.giorno, {this.iso = false});
  final DateTime giorno;
  final bool iso;

  /// Giorni dal 30/12/1899, come li conta Excel.
  int get _seriale => DateTime.utc(
    giorno.year,
    giorno.month,
    giorno.day,
  ).difference(DateTime.utc(1899, 12, 30)).inDays;
}

/// Un foglio da scrivere: [larghezze] in caratteri. Ogni cella è un testo
/// ([String]), un [ImportoCella] o una [DataCella].
typedef FoglioDaScrivere = ({
  String nome,
  List<List<Object>> righe,
  List<int> larghezze,
});

/// Scrive un file `.xlsx` semplice, con la prima riga in grassetto. Per il
/// modello da compilare importi e date restano testo ("12,50",
/// "03/11/2026"), così chi compila vede gli esempi come vanno scritti;
/// l'esportazione usa [ImportoCella] e [DataCella], che Excel sa sommare e
/// ordinare.
Uint8List scriviXlsx(List<FoglioDaScrivere> fogli) {
  final archivio = Archive();
  void aggiungi(String nome, String contenuto) =>
      archivio.addFile(ArchiveFile.string(nome, contenuto));

  const intestazioneXml =
      '<?xml version="1.0" encoding="UTF-8" '
      'standalone="yes"?>\n';
  const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const nsR =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const nsPkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const tipoFoglio =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.'
      'worksheet+xml';

  aggiungi(
    '[Content_Types].xml',
    '$intestazioneXml<Types xmlns="http://schemas.openxmlformats.org/package/'
        '2006/content-types">'
        '<Default Extension="rels" ContentType="application/'
        'vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/'
        'vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/'
        'vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '${[for (var i = 1; i <= fogli.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$tipoFoglio"/>'].join()}'
        '</Types>',
  );
  aggiungi(
    '_rels/.rels',
    '$intestazioneXml<Relationships xmlns="$nsPkg">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/'
        'officeDocument/2006/relationships/officeDocument" '
        'Target="xl/workbook.xml"/></Relationships>',
  );
  aggiungi(
    'xl/workbook.xml',
    '$intestazioneXml<workbook xmlns="$ns" xmlns:r="$nsR"><sheets>'
        '${[for (final (i, f) in fogli.indexed) '<sheet name="${_escape(f.nome)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
        '</sheets></workbook>',
  );
  aggiungi(
    'xl/_rels/workbook.xml.rels',
    '$intestazioneXml<Relationships xmlns="$nsPkg">'
        '${[for (var i = 1; i <= fogli.length; i++) '<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
        '<Relationship Id="rId${fogli.length + 1}" Type="http://schemas.'
        'openxmlformats.org/officeDocument/2006/relationships/styles" '
        'Target="styles.xml"/></Relationships>',
  );
  aggiungi(
    'xl/styles.xml',
    '$intestazioneXml<styleSheet xmlns="$ns">'
        '<numFmts count="1"><numFmt numFmtId="164" '
        'formatCode="yyyy-mm-dd"/></numFmts>'
        '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
        '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="2"><fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill></fills>'
        '<borders count="1"><border/></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" '
        'borderId="0"/></cellStyleXfs>'
        '<cellXfs count="5"><xf numFmtId="0" fontId="0" fillId="0" '
        'borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" '
        'borderId="0" xfId="0" applyFont="1"/>'
        '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" '
        'applyNumberFormat="1"/>'
        '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" '
        'applyNumberFormat="1"/>'
        '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" '
        'applyNumberFormat="1"/></cellXfs>'
        '<cellStyles count="1"><cellStyle name="Normal" xfId="0" '
        'builtinId="0"/></cellStyles></styleSheet>',
  );
  for (final (i, f) in fogli.indexed) {
    final righe = StringBuffer();
    for (final (r, riga) in f.righe.indexed) {
      righe.write('<row r="${r + 1}">');
      for (final (c, cella) in riga.indexed) {
        final posto = '${letteraColonna(c)}${r + 1}';
        switch (cella) {
          case ImportoCella():
            righe.write('<c r="$posto" s="2"><v>${cella._decimale}</v></c>');
          case DataCella():
            final s = cella.iso ? 4 : 3;
            righe.write('<c r="$posto" s="$s"><v>${cella._seriale}</v></c>');
          default:
            final testo = '$cella';
            if (testo.isEmpty) continue;
            final stileCella = r == 0 ? ' s="1"' : '';
            righe.write(
              '<c r="$posto" t="inlineStr"$stileCella>'
              '<is><t xml:space="preserve">${_escape(testo)}</t></is></c>',
            );
        }
      }
      righe.write('</row>');
    }
    final colonne = [
      for (final (c, l) in f.larghezze.indexed)
        '<col min="${c + 1}" max="${c + 1}" width="$l" customWidth="1"/>',
    ].join();
    aggiungi(
      'xl/worksheets/sheet${i + 1}.xml',
      '$intestazioneXml<worksheet xmlns="$ns">'
          '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" '
          'topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
          '</sheetView></sheetViews>'
          '${colonne.isEmpty ? '' : '<cols>$colonne</cols>'}'
          '<sheetData>$righe</sheetData></worksheet>',
    );
  }
  return ZipEncoder().encodeBytes(archivio);
}
