// Genera le immagini della guida all'uso (docs/guida/*.png) con i dati di
// esempio. Non fa parte dei test normali: si lancia a mano con
//
//   flutter test test_schermate/schermate_guida_test.dart
//
// e riscrive le immagini in docs/guida/.

// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart' show segretiBanca;
import 'package:duckysaving/ui/sincronizzazione/schermata_sincronizzazione.dart'
    show forzaDropbox;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/dati/archivio_budget_test.dart' show archivioIn;

const desktop = Size(1280, 800);
const telefono = Size(390, 844);

Future<void> _caricaCaratteri() async {
  Future<void> carica(String famiglia, Future<ByteData> dati) async {
    final loader = FontLoader(famiglia)..addFont(dati);
    await loader.load();
  }

  await carica('Inter', rootBundle.load('assets/fonts/Inter.ttf'));
  await carica(
    'SpaceGrotesk',
    rootBundle.load('assets/fonts/SpaceGrotesk.ttf'),
  );
  // Icone: il carattere di Material che Flutter tiene nella sua cache.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final icone = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icone.existsSync()) {
      final byte = await icone.readAsBytes();
      await carica('MaterialIcons', Future.value(ByteData.sublistView(byte)));
    }
  }
}

Future<void> _attendi(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _salva(WidgetTester tester, String nome) async {
  await _attendi(tester);
  await _cattura(tester, nome);
}

Future<void> _cattura(WidgetTester tester, String nome) async {
  final vista = tester.binding.renderViews.first;
  final strato = vista.debugLayer! as OffsetLayer;
  // Lo strato della vista applica già il devicePixelRatio: i limiti sono in
  // pixel fisici.
  await tester.runAsync(() async {
    final immagine = await strato.toImage(
      Offset.zero & tester.view.physicalSize,
    );
    final png = await immagine.toByteData(format: ui.ImageByteFormat.png);
    final file = File('docs/guida/$nome.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Come testWidgets, ma con le ombre vere: nei test di norma sono disegnate
/// come bordi neri. La variabile va rimessa a posto prima della fine del test.
void schermata(String nome, WidgetTesterCallback corpo) {
  testWidgets(nome, (tester) async {
    debugDisableShadows = false;
    try {
      await corpo(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

void main() {
  late DatabaseDuckySaving db;

  setUpAll(_caricaCaratteri);
  setUp(() {
    db = DatabaseDuckySaving(NativeDatabase.memory());
    // Niente contorni dello stato attivo, come quando si usa il dito.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
  });
  tearDown(() => db.close());

  Future<void> avvia(
    WidgetTester tester,
    Size dimensione, {
    bool esempio = true,
  }) async {
    tester.view.physicalSize = dimensione * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    if (esempio) await tester.runAsync(() => caricaDatiEsempio(db));
    await tester.pumpWidget(DuckySavingApp(db: db, mese: meseEsempio));
    await _attendi(tester);
  }

  schermata('benvenuto', (tester) async {
    await avvia(tester, desktop, esempio: false);
    await _salva(tester, 'benvenuto');
  });

  schermata('budget su desktop', (tester) async {
    await avvia(tester, desktop);
    await _salva(tester, 'budget');
    await tester.tap(find.text('Trasporti'));
    await _salva(tester, 'categoria');
  });

  schermata('transazioni su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Conto corrente').first);
    await _salva(tester, 'transazioni');
  });

  schermata('ricorrenti su desktop', (tester) async {
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      final categorie = {
        for (final (_, c) in await db.categorieOrdinate()) c.nome: c.id,
      };
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 75000,
        contoId: conto,
        beneficiario: 'Proprietario',
        categoriaId: categorie['Affitto'],
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 3),
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: conto,
        beneficiario: 'Stipendio',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 27),
        meseSuccessivo: true,
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 2500,
        contoId: conto,
        beneficiario: 'Palestra',
        categoriaId: categorie['Abbonamenti'],
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 10),
        automatica: false,
      );
    });
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text('Ricorrenti').first);
    await _salva(tester, 'ricorrenti');
  });

  schermata('importa su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Importa').first);
    await _salva(tester, 'importa');
  });

  schermata('report su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text('Report').first);
    await _salva(tester, 'report');
  });

  schermata('budget e nuova transazione sul telefono', (tester) async {
    await avvia(tester, telefono);
    await _salva(tester, 'budget_telefono');
    await tester.tap(find.byTooltip('Aggiungi transazione').first);
    await _salva(tester, 'nuova_transazione_telefono');
  });

  // --- Sincronizzazione, nuovo anno, banche (solo dati inventati) ---

  /// Archivio in una cartella temporanea con il budget di esempio, più un
  /// budget condiviso in una cartella che finge di essere dentro Dropbox.
  Future<
    ({
      ArchivioBudget archivio,
      VoceBudget primo,
      VoceBudget secondo,
      String radice,
      String id,
    })
  >
  archivioDiProva(WidgetTester tester) async {
    final tmp = Directory('${Directory.systemTemp.path}/utente')..createSync();
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // ignorato
      }
    });
    final archivio = archivioIn(tmp);
    final radice = Directory('${tmp.path}/Dropbox/DuckySaving')
      ..createSync(recursive: true);
    final r = (await tester.runAsync(() async {
      final primo = await archivio.daAprire();
      final dbPrimo = archivio.apri(primo);
      await caricaDatiEsempio(dbPrimo);
      await dbPrimo.close();
      final secondo = await archivio.crea('Casa al mare');
      final db = archivio.apri(secondo);
      await db.creaConto('Cassa', TipoConto.contanti);
      final registro = RegistroSinc(db);
      final info = await registro.attiva(radice.path);
      await registro.invia(
        CartellaLocale(radice.path),
        nomeBudget: secondo.nome,
      );
      await db.close();
      return (primo: primo, secondo: secondo, id: info.budgetId!);
    }))!;
    return (
      archivio: archivio,
      primo: r.primo,
      secondo: r.secondo,
      radice: radice.path,
      id: r.id,
    );
  }

  Future<void> avviaConArchivio(
    WidgetTester tester,
    Size dimensione,
    ArchivioBudget archivio,
    VoceBudget voce,
  ) async {
    tester.view.physicalSize = dimensione * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      DuckySavingApp(
        db: archivio.apri(voce),
        archivio: archivio,
        budget: voce,
        mese: meseEsempio,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await _attendi(tester);
    }
  }

  schermata('sincronizzazione con budget condiviso', (tester) async {
    final p = await archivioDiProva(tester);
    await avviaConArchivio(tester, desktop, p.archivio, p.secondo);
    await tester.tap(find.text('Sincronizzazione').first);
    for (var i = 0; i < 8; i++) {
      await _attendi(tester);
    }
    await _salva(tester, 'sincronizzazione');
  });

  schermata('sfoglia Dropbox sul telefono', (tester) async {
    forzaDropbox = true;
    addTearDown(() {
      forzaDropbox = null;
      DropboxSalvato.provaImposta(null);
    });
    const albero = {
      '': ['Documenti', 'DuckySaving', 'Foto'],
      '/Documenti': <String>[],
      '/Foto': <String>[],
      '/DuckySaving': ['0f8fad5b-d9cb-469f-a165-70867728950e_casa'],
    };
    DropboxSalvato.provaImposta(
      ConnessioneDropbox(
        chiaveApp: 'k',
        tokenRinnovo: 'r',
        invia: (metodo, url, testata, corpo) async {
          if (url.path == '/oauth2/token') {
            return RispostaHttp(
              200,
              utf8.encode('{"access_token":"a","expires_in":14400}'),
            );
          }
          final percorso = (jsonDecode(utf8.decode(corpo)) as Map)['path'];
          return RispostaHttp(
            200,
            utf8.encode(
              jsonEncode({
                'entries': [
                  for (final n in albero[percorso]!)
                    {'.tag': 'folder', 'name': n},
                ],
                'has_more': false,
              }),
            ),
          );
        },
      ),
    );
    await avvia(tester, telefono);
    await tester.tap(find.text('Altro'));
    await _attendi(tester);
    await tester.tap(find.text('Sincronizzazione'));
    await _attendi(tester);
    await _salva(tester, 'sincronizzazione_telefono');
    await tester.tap(find.text('Sfoglia Dropbox'));
    await _attendi(tester);
    await _salva(tester, 'sfoglia_dropbox_telefono');
  });

  schermata('nuovo anno da questo budget', (tester) async {
    final p = await archivioDiProva(tester);
    await avviaConArchivio(tester, desktop, p.archivio, p.primo);
    await tester.tap(find.text(p.primo.nome));
    await _attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni').last);
    await _attendi(tester);
    await tester.tap(find.text('Nuovo anno da questo budget'));
    await _salva(tester, 'nuovo_anno');
  });

  schermata('banche con collegamento da rinnovare', (tester) async {
    segretiBanca = SegretiBanca(PortachiaviMemoria());
    await tester.runAsync(() async {
      await caricaDatiEsempio(db);
      final conto = (await db.saldiConti()).first.conto.id;
      await db.salvaCollegamentoBanca(
        uid: 'h1',
        contoId: conto,
        banca: 'Banca Esempio',
        descrizione: 'Conto Corrente',
        scadenzaConsenso: DateTime.now().add(const Duration(days: 60)),
      );
    });
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text('Banche').first);
    await _salva(tester, 'banche');
  });

  schermata('budget eliminato altrove', (tester) async {
    final p = await archivioDiProva(tester);
    await tester.runAsync(
      () => RegistroSinc.eliminaCondiviso(CartellaLocale(p.radice), p.id),
    );
    await avviaConArchivio(tester, telefono, p.archivio, p.secondo);
    for (var i = 0; i < 3; i++) {
      await _attendi(tester);
    }
    await _salva(tester, 'eliminato_altrove');
  });

  schermata('elimina anche dalla cartella condivisa', (tester) async {
    final p = await archivioDiProva(tester);
    await avviaConArchivio(tester, desktop, p.archivio, p.primo);
    await tester.tap(find.text(p.primo.nome));
    await _attendi(tester);
    await tester.tap(find.byTooltip('Altre azioni').first);
    await _attendi(tester);
    await tester.tap(find.text('Elimina'));
    await _salva(tester, 'elimina_budget');
  });
}
