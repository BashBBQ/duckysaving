// Genera le immagini della guida all'uso (docs/guida/*.png) con i dati di
// esempio. Non fa parte dei test normali: si lancia a mano con
//
//   flutter test test_schermate/schermate_guida_test.dart
//
// e riscrive le immagini in docs/guida/. Per la guida in inglese:
//
//   GUIDA_LINGUA=en flutter test test_schermate/schermate_guida_test.dart
//
// che scrive in docs/en/guide/.

// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:duckysaving/banche/portachiavi.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/archivio_budget.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/nomi_esempio.dart';
import 'package:duckysaving/dati/dropbox.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/main.dart';
import 'package:duckysaving/ui/aspetto.dart';
import 'package:duckysaving/ui/tema.dart' show Aspetto;
import 'package:duckysaving/l10n/app_localizations.dart';
import 'package:duckysaving/l10n/lingua_scelta.dart';
import 'package:duckysaving/ui/banche/schermata_banche.dart' show segretiBanca;
import 'package:duckysaving/ui/sincronizzazione/schermata_sincronizzazione.dart'
    show forzaDropbox;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/dati/archivio_budget_test.dart' show archivioIn;

/// Lingua delle immagini: `it` (predefinita) o `en`.
final _lingua = Platform.environment['GUIDA_LINGUA'] ?? 'it';

/// Cartella delle immagini nella lingua scelta.
final _cartella = _lingua == 'it' ? 'docs/guida' : 'docs/$_lingua/guide';

/// I testi dell'app nella lingua delle immagini.
final _l = lookupAppLocalizations(Locale(_lingua));

/// [it] o [en], secondo la lingua delle immagini.
String _t(String it, String en) => _lingua == 'en' ? en : it;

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
    final file = File('$_cartella/$nome.png');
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
    Lingua.imposta(_lingua);
    ScelteLingua.provaSoloMemoria();
    ScelteLingua.scelta.value = _lingua;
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
    await tester.pumpWidget(
      DuckySavingApp(db: db, mese: meseEsempio, lingua: ScelteLingua.scelta),
    );
    await _attendi(tester);
  }

  schermata('benvenuto', (tester) async {
    await avvia(tester, desktop, esempio: false);
    await _salva(tester, 'benvenuto');
  });

  schermata('budget su desktop', (tester) async {
    await avvia(tester, desktop);
    await _salva(tester, 'budget');
    await tester.tap(find.text(nomeEsempio('Trasporti')));
    await _salva(tester, 'categoria');
  });

  schermata('transazioni su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text(nomeEsempio('Conto corrente')).first);
    await _salva(tester, 'transazioni');
  });

  /// I dati di esempio con tre ricorrenti, per Ricorrenti e Previsione.
  Future<void> caricaRicorrenti(WidgetTester tester) async {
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
        beneficiario: nomeEsempio('Proprietario'),
        categoriaId: categorie[nomeEsempio('Affitto')],
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 12, 3),
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.entrata,
        importo: 225500,
        contoId: conto,
        beneficiario: nomeEsempio('Stipendio'),
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 27),
        meseSuccessivo: true,
      );
      await db.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 2500,
        contoId: conto,
        beneficiario: _t('Palestra', 'Gym'),
        categoriaId: categorie[nomeEsempio('Abbonamenti')],
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 10),
        automatica: false,
      );
    });
  }

  schermata('ricorrenti su desktop', (tester) async {
    await caricaRicorrenti(tester);
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text(_l.sezioneRicorrenti).first);
    await _salva(tester, 'ricorrenti');
  });

  schermata('importa su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text(_l.sezioneImporta).first);
    await _salva(tester, 'importa');
  });

  schermata('report su desktop', (tester) async {
    await avvia(tester, desktop);
    await tester.tap(find.text(_l.sezioneReport).first);
    await _salva(tester, 'report');
  });

  schermata('previsione su desktop', (tester) async {
    await caricaRicorrenti(tester);
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text(_l.sezioneReport).first);
    await _attendi(tester);
    await tester.tap(find.text(_l.rpSchedaPrevisione));
    await _salva(tester, 'previsione');
  });

  schermata('budget e nuova transazione sul telefono', (tester) async {
    await avvia(tester, telefono);
    await _salva(tester, 'budget_telefono');
    await tester.tap(find.byTooltip(_l.aggiungiTransazione).first);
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
      final secondo = await archivio.crea(_t('Casa al mare', 'Beach house'));
      final db = archivio.apri(secondo);
      await db.creaConto(_t('Cassa', 'Cash box'), TipoConto.contanti);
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
        lingua: ScelteLingua.scelta,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await _attendi(tester);
    }
  }

  schermata('sincronizzazione con budget condiviso', (tester) async {
    final p = await archivioDiProva(tester);
    await avviaConArchivio(tester, desktop, p.archivio, p.secondo);
    await tester.tap(find.text(_l.sezioneSincronizzazione).first);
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
    final albero = {
      '': [_t('Documenti', 'Documents'), 'DuckySaving', _t('Foto', 'Photos')],
      '/${_t('Documenti', 'Documents')}': <String>[],
      '/${_t('Foto', 'Photos')}': <String>[],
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
    await tester.tap(find.text(_l.schedaAltro));
    await _attendi(tester);
    await tester.tap(find.text(_l.sezioneSincronizzazione));
    await _attendi(tester);
    await _salva(tester, 'sincronizzazione_telefono');
    await tester.tap(find.text(_l.sncSfogliaDropbox));
    await _attendi(tester);
    await _salva(tester, 'sfoglia_dropbox_telefono');
  });

  schermata('nuovo anno da questo budget', (tester) async {
    final p = await archivioDiProva(tester);
    await avviaConArchivio(tester, desktop, p.archivio, p.primo);
    await tester.tap(find.text(p.primo.nome));
    await _attendi(tester);
    await tester.tap(find.byTooltip(_l.altreAzioni).last);
    await _attendi(tester);
    await tester.tap(find.text(_l.nuovoAnnoTitolo));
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
        descrizione: _t('Conto Corrente', 'Checking account'),
        scadenzaConsenso: DateTime.now().add(const Duration(days: 60)),
      );
    });
    await avvia(tester, desktop, esempio: false);
    await tester.tap(find.text(_l.sezioneBanche).first);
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
    await tester.tap(find.byTooltip(_l.altreAzioni).first);
    await _attendi(tester);
    await tester.tap(find.text(_l.elimina));
    await _salva(tester, 'elimina_budget');
  });

  // Anteprime degli aspetti, in docs/immagini/ (la guida usa solo il Classico):
  //   flutter test test_schermate/schermate_guida_test.dart --plain-name anteprima
  for (final a in Aspetto.values.skip(1)) {
    for (final (suffisso, misura) in [('', desktop), ('_telefono', telefono)]) {
      schermata('anteprima ${a.name}$suffisso', (tester) async {
        SceltaAspetto.provaSoloMemoria();
        await SceltaAspetto.imposta(a);
        addTearDown(() => SceltaAspetto.imposta(Aspetto.classico));
        await avvia(tester, misura);
        await _salva(tester, '../immagini/aspetto_${a.name}$suffisso');
      });
    }
  }
}
