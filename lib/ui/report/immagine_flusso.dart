/// Condivisione e salvataggio come immagine PNG dei diagrammi a flusso.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Come si consegna l'immagine all'utente; vero se consegnata. Nei test si
/// sostituisce [consegnaImmagineFlusso].
typedef ConsegnaImmagine = Future<bool> Function(Uint8List png, String nome);

/// Su Android si apre la condivisione di sistema; sul desktop si salva con
/// la finestra "Salva con nome".
Future<bool> condividiOSalvaPng(Uint8List png, String nome) async {
  if (Platform.isAndroid) {
    final cartella = await getTemporaryDirectory();
    final file = File('${cartella.path}/$nome');
    await file.writeAsBytes(png, flush: true);
    final esito = await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
    );
    return esito.status != ShareResultStatus.dismissed;
  }
  final dove = await FilePicker.saveFile(
    dialogTitle: 'Salva l\'immagine del diagramma',
    fileName: nome,
    bytes: png,
  );
  return dove != null;
}

/// Come si consegna l'immagine in questa esecuzione.
ConsegnaImmagine consegnaImmagineFlusso = condividiOSalvaPng;

/// Nome proposto per l'immagine: "Il flusso delle uscite" → "Il flusso delle
/// uscite.png", senza caratteri vietati nei nomi di file.
String nomeFileImmagine(String titolo) {
  final pulito = titolo.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  return '${pulito.isEmpty ? 'Diagramma' : pulito}.png';
}

/// Disegna in PNG ciò che sta dentro il [RepaintBoundary] di [chiave].
Future<Uint8List> catturaPng(GlobalKey chiave, {double scala = 2}) async {
  final oggetto = chiave.currentContext?.findRenderObject();
  if (oggetto is! RenderRepaintBoundary) {
    throw StateError('Diagramma non ancora disegnato.');
  }
  final immagine = await oggetto.toImage(pixelRatio: scala);
  try {
    final dati = await immagine.toByteData(format: ui.ImageByteFormat.png);
    if (dati == null) throw StateError('Immagine non generata.');
    return dati.buffer.asUint8List();
  } finally {
    immagine.dispose();
  }
}

/// Il diagramma con sotto il pulsante che lo condivide (Android) o lo salva
/// (desktop) come immagine; [extra] sono altri pulsanti da mettere accanto.
class DiagrammaConImmagine extends StatefulWidget {
  const DiagrammaConImmagine({
    super.key,
    required this.titolo,
    required this.diagramma,
    this.extra = const [],
  });

  final String titolo;
  final Widget diagramma;
  final List<Widget> extra;

  @override
  State<DiagrammaConImmagine> createState() => _DiagrammaConImmagineState();
}

class _DiagrammaConImmagineState extends State<DiagrammaConImmagine> {
  final _chiave = GlobalKey();
  bool _occupato = false;

  Future<void> _consegna() async {
    if (_occupato) return;
    final messaggi = ScaffoldMessenger.of(context);
    setState(() => _occupato = true);
    try {
      final png = await catturaPng(_chiave);
      final fatto = await consegnaImmagineFlusso(
        png,
        nomeFileImmagine(widget.titolo),
      );
      if (fatto && !Platform.isAndroid) {
        messaggi.showSnackBar(
          const SnackBar(content: Text('Immagine salvata.')),
        );
      }
    } catch (e) {
      messaggi.showSnackBar(SnackBar(content: Text('Immagine non creata: $e')));
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final android = Platform.isAndroid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _chiave,
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surface,
            child: widget.diagramma,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            ...widget.extra,
            TextButton.icon(
              onPressed: _occupato ? null : _consegna,
              icon: Icon(android ? Icons.share : Icons.image_outlined),
              label: Text(android ? 'Condividi immagine' : 'Salva immagine'),
            ),
          ],
        ),
      ],
    );
  }
}
