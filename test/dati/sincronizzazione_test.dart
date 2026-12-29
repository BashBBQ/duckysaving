// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:duckysaving/core/budget.dart';
import 'package:duckysaving/core/lingua.dart';
import 'package:duckysaving/core/movimenti_banca.dart';
import 'package:duckysaving/core/ricorrenza.dart';
import 'package:duckysaving/core/saldo_banca.dart';
import 'package:duckysaving/dati/dati_esempio.dart';
import 'package:duckysaving/dati/database.dart';
import 'package:duckysaving/dati/sincronizzazione.dart';
import 'package:duckysaving/l10n/contesto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lascia passare almeno un millesimo di secondo, così le modifiche fatte
/// dopo hanno un'ora più recente.
Future<void> attendi() => Future<void>.delayed(const Duration(milliseconds: 5));

/// Tutte le righe del budget, per confrontare due dispositivi.
Future<Map<String, List<Map<String, Object?>>>> contenuto(
  DatabaseDuckySaving db,
) async => {
  for (final t in db.allTables)
    t.actualTableName: [
      for (final r
          in await db
              .customSelect(
                'SELECT * FROM ${t.actualTableName} '
                'ORDER BY ${[for (final c in t.$primaryKey) c.name].join(', ')}',
              )
              .get())
        r.data,
    ],
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late CartellaLocale cartella;
  late DatabaseDuckySaving a;
  late DatabaseDuckySaving b;
  late RegistroSinc ra;
  late RegistroSinc rb;
  late IdEsempio id;

  /// Un giro su entrambi i dispositivi, due volte: alla fine si sono visti.
  Future<void> allinea() async {
    for (var i = 0; i < 2; i++) {
      await ra.ricevi(cartella);
      await ra.invia(cartella, nomeBudget: 'Casa');
      await rb.ricevi(cartella);
      await rb.invia(cartella);
    }
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sinc');
    cartella = CartellaLocale(tmp.path);
    a = DatabaseDuckySaving(NativeDatabase.memory());
    b = DatabaseDuckySaving(NativeDatabase.memory());
    ra = RegistroSinc(a);
    rb = RegistroSinc(b);
    id = await caricaDatiEsempio(a);
    final info = await ra.attiva(tmp.path);
    await ra.invia(cartella, nomeBudget: 'Casa');
    final condivisi = await RegistroSinc.budgetCondivisi(cartella);
    expect(condivisi.single.nome, 'Casa');
    expect(condivisi.single.id, info.budgetId);
    await rb.attiva(tmp.path, budgetId: condivisi.single.id);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    await tmp.delete(recursive: true);
  });

  test(
    'un budget rinominato cambia nome nella cartella e ha la data',
    () async {
      // A ha già inviato tutto: il nuovo nome va scritto anche senza modifiche.
      expect(await ra.invia(cartella, nomeBudget: 'Casa'), 0);
      await ra.invia(cartella, nomeBudget: '11271004pc');
      final condivisi = await RegistroSinc.budgetCondivisi(cartella);
      expect(condivisi.single.nome, '11271004pc');
      expect(condivisi.single.aggiornato, isNotNull);
      // Un dispositivo che si collega non cambia il nome già presente.
      await rb.invia(cartella, nomeBudget: 'Casa (2)');
      expect(
        (await RegistroSinc.budgetCondivisi(cartella)).single.nome,
        '11271004pc',
      );
    },
  );

  test('un dispositivo nuovo ricostruisce il budget dai registri', () async {
    expect(await rb.ricevi(cartella), greaterThan(0));
    expect(await contenuto(b), await contenuto(a));
    // Nessuna modifica ricevuta torna indietro come se fosse di B.
    expect(await rb.invia(cartella), 0);
  });

  test('modifiche diverse fatte in parallelo si uniscono', () async {
    await allinea();
    final spesa = id.categorie['Spesa alimentare']!;
    await a.assegna(spesa, meseEsempio, 12345);
    final nuova = await b.aggiungiTransazione(
      contoId: id.conti['Contanti']!,
      data: DateTime(2026, 11, 20),
      importo: -1500,
      categoriaId: spesa,
      beneficiario: 'Mercato',
    );
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final registro = await a.registroConto(id.conti['Contanti']!);
    expect(registro.map((r) => r.transazione.id), contains(nuova));
  });

  test('i saldi della banca viaggiano con il budget, con la data', () async {
    await a.salvaCollegamentoBanca(
      uid: 'c1',
      contoId: id.conti['Contanti']!,
      banca: 'ING',
      descrizione: 'IT00',
      scadenzaConsenso: DateTime(2027, 6, 1),
    );
    await allinea();
    expect((await b.elencoCollegamentiBanca()).single.saldi, isNull);
    final letti = DateTime(2026, 12, 28, 14, 5);
    await a.salvaSaldiBanca(
      'c1',
      SaldiBanca(
        letti: letti,
        contabile: const SaldoBanca(
          tipo: TipoSaldoBanca.contabile,
          centesimi: 123456,
        ),
      ),
    );
    await allinea();
    final saldi = SaldiBanca.daJsonSalvato(
      (await b.elencoCollegamentiBanca()).single.saldi,
    );
    expect(saldi?.letti, letti);
    expect(saldi?.contabile?.centesimi, 123456);
    // Un nuovo rinnovo del consenso non cancella il saldo.
    await b.salvaCollegamentoBanca(
      uid: 'c1',
      contoId: id.conti['Contanti']!,
      banca: 'ING',
      descrizione: 'IT00',
      scadenzaConsenso: DateTime(2027, 9, 1),
    );
    expect((await b.elencoCollegamentiBanca()).single.saldi, isNotNull);
  });

  test('i conti di accantonamento viaggiano con il budget', () async {
    await a.salvaCollegamentoBanca(
      uid: 'c1',
      contoId: id.conti['Contanti']!,
      banca: 'HYPE',
      descrizione: 'IT00',
      scadenzaConsenso: DateTime(2027, 6, 1),
    );
    await allinea();
    expect((await b.elencoCollegamentiBanca()).single.accantonati, isNull);
    await a.salvaAccantonatiBanca('c1', ['x', 'y']);
    await allinea();
    final salvati = (await b.elencoCollegamentiBanca()).single.accantonati;
    expect(jsonDecode(salvati!), ['x', 'y']);
  });

  test('sullo stesso campo vince la modifica più recente', () async {
    await allinea();
    final spesa = id.categorie['Spesa alimentare']!;
    await a.impostaObiettivo(spesa, const Obiettivo(importo: 10000));
    await attendi();
    await b.impostaObiettivo(spesa, const Obiettivo(importo: 20000));
    await attendi();
    // Campi diversi della stessa riga non si disturbano.
    await a.impostaSforamento(spesa, GestioneSforamento.categoria);
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final cat = (await a.categorieOrdinate())
        .map((c) => c.$2)
        .firstWhere((c) => c.id == spesa);
    expect(cat.obiettivoImporto, 20000);
    expect(cat.sforamento, GestioneSforamento.categoria);
  });

  test(
    'vince la modifica fatta dopo, anche con l\'orologio indietro',
    () async {
      await allinea();
      final spesa = id.categorie['Spesa alimentare']!;
      await b.impostaObiettivo(spesa, const Obiettivo(importo: 20000));
      // L'orologio di B è avanti di un giorno.
      await b.customStatement(
        'UPDATE sinc_registro SET ora = ora + 86400000 WHERE dispositivo = ?',
        [(await rb.info()).dispositivo],
      );
      await allinea();
      // A vede la modifica di B e poi cambia lo stesso campo: vince A.
      await a.impostaObiettivo(spesa, const Obiettivo(importo: 30000));
      await allinea();
      expect(await contenuto(b), await contenuto(a));
      final cat = (await b.categorieOrdinate())
          .map((c) => c.$2)
          .firstWhere((c) => c.id == spesa);
      expect(cat.obiettivoImporto, 30000);
    },
  );

  test('una riga rovinata in mezzo non ferma quelle dopo', () async {
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 10000),
    );
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 20000),
    );
    await ra.invia(cartella);
    final info = await ra.info();
    final file = File('${tmp.path}/${info.budgetId}/${info.dispositivo}.jsonl');
    final righe = const LineSplitter().convert(await file.readAsString());
    righe.insert(righe.length - 1, '{rovinata');
    await file.writeAsString('${righe.join('\n')}\n');

    await rb.ricevi(cartella);

    final cat = (await b.categorieOrdinate())
        .map((c) => c.$2)
        .firstWhere((c) => c.id == id.categorie['Spesa alimentare']);
    expect(cat.obiettivoImporto, 20000);
  });

  test('una modifica che non si applica non ferma le altre', () async {
    await a.creaGruppo('Uno');
    await a.creaGruppo('Due');
    await a.creaGruppo('Tre');
    await ra.invia(cartella);
    final info = await ra.info();
    final file = File('${tmp.path}/${info.budgetId}/${info.dispositivo}.jsonl');
    final righe = const LineSplitter().convert(await file.readAsString());
    // Al gruppo «Due» manca la colonna obbligatoria `nome`.
    final i = righe.indexWhere((r) => r.contains('"Due"'));
    final m = jsonDecode(righe[i]) as Map<String, Object?>;
    (m['v'] as Map).remove('nome');
    righe[i] = jsonEncode(m);
    await file.writeAsString('${righe.join('\n')}\n');

    await rb.ricevi(cartella);

    final nomi = (await b.select(b.gruppiCategorie).get()).map((g) => g.nome);
    expect(nomi, containsAll(['Uno', 'Tre']));
    expect(nomi, isNot(contains('Due')));
    final letti = await b
        .customSelect(
          'SELECT ultimo FROM sinc_letti WHERE dispositivo = ?',
          variables: [Variable.withString(info.dispositivo!)],
        )
        .getSingle();
    expect(letti.read<int>('ultimo'), (m['n'] as int) + 1);
    final registro = await b
        .customSelect(
          'SELECT 1 FROM sinc_registro WHERE dispositivo = ? AND numero = ?',
          variables: [
            Variable.withString(info.dispositivo!),
            Variable.withInt(m['n'] as int),
          ],
        )
        .get();
    expect(registro, isEmpty);
  });

  test('un secondo giro senza modifiche non rilegge il registro', () async {
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 10000),
    );
    await ra.invia(cartella);
    expect(await rb.ricevi(cartella), greaterThan(0));
    // Senza il contatore delle righe lette resta solo la cache a saltare il file.
    await b.customStatement('DELETE FROM sinc_letti');
    expect(await rb.ricevi(cartella), 0);

    // Una riga aggiunta in coda viene applicata comunque.
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 20000),
    );
    await ra.invia(cartella);
    expect(await rb.ricevi(cartella), greaterThan(0));
    final cat = (await b.categorieOrdinate())
        .map((c) => c.$2)
        .firstWhere((c) => c.id == id.categorie['Spesa alimentare']);
    expect(cat.obiettivoImporto, 20000);
  });

  test('il registro si scrive in coda e si riscrive se è cambiato', () async {
    final info = await ra.info();
    final file = File('${tmp.path}/${info.budgetId}/${info.dispositivo}.jsonl');
    final prima = await file.readAsString();
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 10000),
    );
    expect(await ra.invia(cartella), greaterThan(0));
    final dopo = await file.readAsString();
    expect(dopo.startsWith(prima), isTrue);
    expect(dopo.length, greaterThan(prima.length));

    // Il file torna a una versione vecchia: si riscrive tutto.
    await file.writeAsString(prima);
    await a.impostaObiettivo(
      id.categorie['Spesa alimentare']!,
      const Obiettivo(importo: 20000),
    );
    await ra.invia(cartella);
    final righe = const LineSplitter().convert(await file.readAsString());
    final numeri = [for (final r in righe) (jsonDecode(r) as Map)['n'] as int];
    expect(numeri, orderedEquals([...numeri]..sort()));
    expect(numeri.toSet().length, numeri.length);
    expect(await rb.ricevi(cartella), greaterThan(0));
    expect(await contenuto(b), await contenuto(a));
  });

  test('una transazione modificata su due dispositivi resta una', () async {
    await allinea();
    final contanti = id.conti['Contanti']!;
    final taxi = (await a.registroConto(contanti))
        .map((r) => r.transazione)
        .firstWhere((t) => t.beneficiario == 'Taxi');
    // A cambia l'importo, B la nota, prima di allinearsi.
    await a.modificaTransazione(
      taxi.id,
      tipo: TipoMovimento.uscita,
      importo: 4500,
      contoId: contanti,
      beneficiario: 'Taxi',
      categoriaId: taxi.categoriaId,
      nota: taxi.nota,
      data: taxi.data,
    );
    await attendi();
    await b.modificaTransazione(
      taxi.id,
      tipo: TipoMovimento.uscita,
      importo: -taxi.importo,
      contoId: contanti,
      beneficiario: 'Taxi',
      categoriaId: taxi.categoriaId,
      nota: 'Stazione',
      data: taxi.data,
    );
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final righe = (await a.registroConto(contanti))
        .map((r) => r.transazione)
        .where((t) => t.beneficiario == 'Taxi')
        .toList();
    expect(righe, hasLength(1));
    expect(righe.single.importo, -4500);
    expect(righe.single.nota, 'Stazione');
  });

  test('un dispositivo nuovo parte dal riassunto', () async {
    await allinea();
    final spesa = id.categorie['Spesa alimentare']!;
    // Tanta storia sullo stesso campo, poi una transazione eliminata.
    for (var i = 1; i <= 30; i++) {
      await a.impostaObiettivo(spesa, Obiettivo(importo: i * 100));
    }
    final bar = await b.aggiungiTransazione(
      contoId: id.conti['Contanti']!,
      data: DateTime(2026, 11, 20),
      importo: -900,
      beneficiario: 'Bar',
    );
    await allinea();
    await a.eliminaTransazione(bar);
    await allinea();
    expect(await ra.scriviRiassunto(cartella, forza: true), isTrue);
    // Modifiche arrivate dopo il riassunto, da entrambi.
    await a.assegna(spesa, meseEsempio, 4242);
    await b.impostaSpesaFissa(spesa, true);
    await ra.invia(cartella);
    await rb.invia(cartella);

    final storia =
        (await a
                .customSelect('SELECT count(*) AS n FROM sinc_registro')
                .getSingle())
            .read<int>('n');
    final c = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(c.close);
    final rc = RegistroSinc(c);
    await rc.attiva(tmp.path, budgetId: (await ra.info()).budgetId);
    final applicate = await rc.ricevi(cartella);
    expect(applicate, lessThan(storia - 25));
    await allinea();
    expect(await contenuto(c), await contenuto(a));
    final cat = (await c.categorieOrdinate())
        .map((x) => x.$2)
        .firstWhere((x) => x.id == spesa);
    expect(cat.obiettivoImporto, 3000);
    expect(cat.spesaFissa, isTrue);
    expect(
      (await c.registroConto(id.conti['Contanti']!))
          .map((r) => r.transazione.id),
      isNot(contains(bar)),
    );

    // Da qui C è un dispositivo come gli altri.
    await c.assegna(spesa, meseEsempio, 5000);
    await rc.invia(cartella);
    await allinea();
    expect(await contenuto(a), await contenuto(c));
    expect(await contenuto(b), await contenuto(c));
  });

  test('una riga eliminata resta eliminata', () async {
    await allinea();
    final t = await a.aggiungiTransazione(
      contoId: id.conti['Contanti']!,
      data: DateTime(2026, 11, 20),
      importo: -900,
      beneficiario: 'Bar',
    );
    await allinea();
    await a.eliminaTransazione(t);
    await attendi();
    // B, che non sa ancora dell'eliminazione, la segna riconciliata dopo.
    await b.segnaRiconciliata(t);
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final ids = (await b.registroConto(id.conti['Contanti']!))
        .map((r) => r.transazione.id);
    expect(ids, isNot(contains(t)));
  });

  test('un\'assegnazione tolta e poi rimessa torna', () async {
    await allinea();
    final spesa = id.categorie['Spesa alimentare']!;
    await a.assegna(spesa, meseEsempio, 0);
    await allinea();
    await attendi();
    await b.assegna(spesa, meseEsempio, 5000);
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final riga = await a
        .customSelect(
          'SELECT importo FROM assegnazioni WHERE categoria_id = ? AND mese = ?',
          variables: [
            Variable.withString(spesa),
            Variable.withInt(meseEsempio.chiave),
          ],
        )
        .getSingle();
    expect(riga.read<int>('importo'), 5000);
  });

  test('le ricorrenti preparate su due dispositivi non si doppiano', () async {
    final r = await a.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 1299,
      contoId: id.conti['Conto corrente']!,
      beneficiario: 'Abbonamento',
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 9, 5),
    );
    await allinea();
    // Entrambi aprono l'app prima di essersi allineati.
    await a.generaRicorrenti(oggi: DateTime(2026, 11, 17));
    await b.generaRicorrenti(oggi: DateTime(2026, 11, 17));
    await allinea();
    expect(await contenuto(b), await contenuto(a));
    final generate = (await a.registroConto(id.conti['Conto corrente']!))
        .where((x) => x.transazione.ricorrenzaId == r);
    expect(generate, hasLength(3));
  });

  test('una ricorrente spostata da A non salta mesi dopo l\'unione', () async {
    final conto = id.conti['Conto corrente']!;
    final r = await a.salvaRicorrenza(
      tipo: TipoMovimento.uscita,
      importo: 1299,
      contoId: conto,
      beneficiario: 'Affitto',
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 1, 10),
    );
    await a.generaRicorrenti(oggi: DateTime(2026, 6, 30));
    await allinea();
    await b.generaRicorrenti(oggi: DateTime(2026, 6, 30));
    // A sposta la prossima volta al 20/07; B, che non lo sa, il 10/07 genera.
    await a.salvaRicorrenza(
      id: r,
      tipo: TipoMovimento.uscita,
      importo: 1299,
      contoId: conto,
      beneficiario: 'Affitto',
      frequenza: Frequenza.mensile,
      prossima: DateTime(2026, 7, 20),
    );
    await attendi();
    await b.generaRicorrenti(oggi: DateTime(2026, 7, 10));
    final oggi = DateTime(2026, 7, 10);
    for (var i = 0; i < 2; i++) {
      await ra.ricevi(cartella, oggi: oggi);
      await ra.invia(cartella);
      await rb.ricevi(cartella, oggi: oggi);
      await rb.invia(cartella);
    }
    Future<DateTime?> prossima(DatabaseDuckySaving db) async {
      final x = await (db.select(
        db.ricorrenze,
      )..where((t) => t.id.equals(r))).getSingle();
      return prossimaScadenza(
        inizio: x.inizio,
        frequenza: x.frequenza,
        generate: x.generate,
      );
    }

    expect(await prossima(a), DateTime(2026, 7, 20));
    expect(await prossima(b), DateTime(2026, 7, 20));
    expect(await contenuto(b), await contenuto(a));
    // Il 20/07 entra una volta sola, e nessun dispositivo si corregge più.
    final dopo = DateTime(2026, 7, 20);
    await a.generaRicorrenti(oggi: dopo);
    await b.generaRicorrenti(oggi: dopo);
    for (var i = 0; i < 3; i++) {
      await ra.ricevi(cartella, oggi: dopo);
      await ra.invia(cartella);
      await rb.ricevi(cartella, oggi: dopo);
      await rb.invia(cartella);
    }
    expect(await contenuto(b), await contenuto(a));
    final volte = (await a.registroConto(conto))
        .where((x) => x.transazione.ricorrenzaId == r);
    // Da gennaio a giugno, il 10/07 di B e il 20/07.
    expect(volte, hasLength(8));
    expect(await prossima(a), DateTime(2026, 8, 20));
  });

  test(
    'una scadenza preparata per una ricorrente eliminata altrove sparisce',
    () async {
      final r = await a.salvaRicorrenza(
        tipo: TipoMovimento.uscita,
        importo: 1299,
        contoId: id.conti['Conto corrente']!,
        beneficiario: 'Abbonamento',
        frequenza: Frequenza.mensile,
        prossima: DateTime(2026, 11, 5),
        automatica: false,
      );
      await allinea();
      // A elimina la ricorrente; B, che non lo sa, ne prepara la scadenza.
      await a.eliminaRicorrenza(r);
      await b.generaRicorrenti(oggi: DateTime(2026, 11, 17));
      expect(await b.quanteDaConfermare(), 1);
      await allinea();
      expect(await a.quanteDaConfermare(), 0);
      expect(await b.quanteDaConfermare(), 0);
      expect(await contenuto(b), await contenuto(a));
    },
  );

  test('una riga che aspetta la sua categoria non la perde', () async {
    await allinea();
    final gruppo = (await a.categorieOrdinate()).first.$2.gruppoId;
    final nuova = await a.creaCategoria(gruppo, 'Vacanze');
    await allinea();
    final t = await b.aggiungiTransazione(
      contoId: id.conti['Contanti']!,
      data: DateTime(2026, 11, 20),
      importo: -2500,
      categoriaId: nuova,
      beneficiario: 'Albergo',
    );
    await rb.invia(cartella);

    // Un terzo dispositivo legge la transazione prima della categoria.
    final c = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(c.close);
    final rc = RegistroSinc(c);
    await rc.attiva(tmp.path, budgetId: (await ra.info()).budgetId);
    final dispositivoB = (await rb.info()).dispositivo!;
    await rc.ricevi(_PrimaDi(cartella, '$dispositivoB.jsonl'));
    final riga = await c
        .customSelect(
          'SELECT categoria_id FROM transazioni WHERE id = ?',
          variables: [Variable.withString(t)],
        )
        .getSingle();
    expect(riga.read<String?>('categoria_id'), nuova);
  });

  test('le modifiche fatte a sincronizzazione spenta partono dopo', () async {
    await allinea();
    await ra.disattiva();
    expect((await ra.info()).attiva, isFalse);
    expect(await ra.invia(cartella), 0);
    await a.assegna(id.categorie['Spesa alimentare']!, meseEsempio, 777);
    await ra.attiva(tmp.path);
    await allinea();
    expect(await contenuto(b), await contenuto(a));
  });

  test(
    'il sincronizzatore scrive le modifiche e legge quelle degli altri',
    () async {
      final sa = Sincronizzatore(
        a,
        cartella: cartella,
        nomeBudget: 'Casa',
        attesaDopoModifica: const Duration(milliseconds: 20),
      );
      final sb = Sincronizzatore(b, cartella: cartella);
      await sa.avvia();
      await sb.avvia();
      expect(await contenuto(b), await contenuto(a));
      await a.assegna(id.categorie['Spesa alimentare']!, meseEsempio, 4242);
      // Poco dopo la modifica A la scrive da solo.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final esito = await sb.sincronizza();
      expect(esito.ricevute, greaterThan(0));
      expect(await contenuto(b), await contenuto(a));
      expect(sb.stato.ultima, isNotNull);
      expect(sb.stato.errore, isNull);
      await sa.chiudi();
      await sb.chiudi();
    },
  );

  test('alla chiusura scrive subito le modifiche in attesa', () async {
    final sa = Sincronizzatore(
      a,
      cartella: cartella,
      nomeBudget: 'Casa',
      attesaDopoModifica: const Duration(hours: 1),
    );
    await sa.avvia();
    await a.assegna(id.categorie['Spesa alimentare']!, meseEsempio, 4242);
    expect(await sa.scriviPrimaDiUscire(), isNull);
    await rb.ricevi(cartella);
    expect(await contenuto(b), await contenuto(a));
    await sa.chiudi();
  });

  test(
    'alla chiusura segnala l\'errore ma prova comunque a scrivere',
    () async {
      final guasta = _Guasta(cartella);
      final sa = Sincronizzatore(a, cartella: guasta, nomeBudget: 'Casa');
      await a.assegna(id.categorie['Spesa alimentare']!, meseEsempio, 4242);
      guasta.letturaRotta = true;
      expect(await sa.scriviPrimaDiUscire(), lCorrente.sncErroreCartella);
      await rb.ricevi(cartella);
      expect(await contenuto(b), await contenuto(a));
      await sa.chiudi();
    },
  );

  group('gli errori mostrati seguono la lingua e non sono grezzi', () {
    tearDown(() => Lingua.imposta('it'));

    test('BudgetSostituito in inglese non è in italiano', () {
      Lingua.imposta('en');
      for (final e in const [
        BudgetSostituito(),
        BudgetSostituito(eliminato: true),
      ]) {
        expect('$e', isNot(contains('budget è')));
        expect('$e', isNot(contains('Smetti')));
        expect('$e', contains('Stop syncing'));
        expect('$e', e.testo(lCorrente));
      }
      Lingua.imposta('it');
      expect(
        '${const BudgetSostituito()}',
        contains('Smetti di sincronizzare'),
      );
    });

    test('un guasto di rete non compare grezzo nello stato', () async {
      final guasta = _Guasta(cartella)
        ..letturaRotta = true
        ..guasto = const SocketException('Failed host lookup: dropbox');
      final sa = Sincronizzatore(a, cartella: guasta, nomeBudget: 'Casa');
      await sa.sincronizza();
      final testo = sa.stato.errore!;
      expect(testo, lCorrente.sncErroreRete);
      expect(testo, isNot(contains('SocketException')));
      expect(testo, isNot(contains('Failed host lookup')));
      await sa.chiudi();
    });

    test(
      'budget protetto e dispositivo senza nome seguono la lingua',
      () async {
        final protezione = {
          'versione': 1,
          'kdf': 'argon2id',
          'memoria': 8192,
          'iterazioni': 1,
          'parallelismo': 1,
          'sale': base64.encode(List.filled(16, 1)),
          'chiave': base64.encode(List.filled(60, 2)),
          'modificata': 1,
          'firma': base64.encode(List.filled(32, 3)),
        };
        await cartella.scrivi(
          'protetto',
          'budget.json',
          jsonEncode({'protezione': protezione}),
        );
        final idCondiviso = (await RegistroSinc.budgetCondivisi(cartella))
            .firstWhere((c) => c.id != 'protetto')
            .id;
        await cartella.scrivi(idCondiviso, 'senza-nome.json', '{}');
        Lingua.imposta('en');
        final condivisi = await RegistroSinc.budgetCondivisi(cartella);
        expect(
          condivisi.firstWhere((c) => c.id == 'protetto').nome,
          'Password-protected budget',
        );
        expect([
          for (final d in await ra.altriDispositivi(cartella)) d.nome,
        ], contains('Device'));
        Lingua.imposta('it');
        expect(
          (await RegistroSinc.budgetCondivisi(cartella))
              .firstWhere((c) => c.id == 'protetto')
              .nome,
          'Budget protetto da password',
        );
      },
    );

    test('un errore sconosciuto porta il testo tradotto davanti', () {
      Lingua.imposta('en');
      expect(
        testoErroreSinc(StateError('boh')),
        startsWith('Unexpected sync error'),
      );
    });
  });

  test('alla chiusura non aspetta all\'infinito', () async {
    final guasta = _Guasta(cartella)..bloccata = Completer<void>();
    final sa = Sincronizzatore(a, cartella: guasta, nomeBudget: 'Casa');
    expect(
      await sa.scriviPrimaDiUscire(limite: const Duration(milliseconds: 50)),
      contains('non risponde'),
    );
    guasta.bloccata!.complete();
    await sa.chiudi();
  });

  test('una modifica arrivata prima della sua riga non si perde', () async {
    await allinea();
    final spesa = id.categorie['Spesa alimentare']!;
    await attendi();
    await b.customStatement(
      "UPDATE categorie SET nome = 'Spesa e casa' WHERE id = ?",
      [spesa],
    );
    await rb.invia(cartella);

    // Un terzo dispositivo legge il registro di B prima di quello di A.
    final c = DatabaseDuckySaving(NativeDatabase.memory());
    addTearDown(c.close);
    final rc = RegistroSinc(c);
    await rc.attiva(tmp.path, budgetId: (await ra.info()).budgetId);
    final dispositivoB = (await rb.info()).dispositivo!;
    await rc.ricevi(_PrimaDi(cartella, '$dispositivoB.jsonl'));

    final nome = await c
        .customSelect(
          'SELECT nome FROM categorie WHERE id = ?',
          variables: [Variable.withString(spesa)],
        )
        .getSingle();
    expect(nome.read<String>('nome'), 'Spesa e casa');
    expect(await contenuto(c), await contenuto(b));
  });

  test(
    'colonne sconosciute nel registro non fermano la sincronizzazione',
    () async {
      await allinea();
      final budget = (await ra.info()).budgetId!;
      final ora = DateTime.now().millisecondsSinceEpoch;
      final righe = [
        // Riga con una colonna di una versione più nuova dell'app.
        {
          'n': 1,
          'ora': ora,
          't': 'gruppi_categorie',
          'k': {'id': 'g-nuovo'},
          'v': {'id': 'g-nuovo', 'nome': 'Nuovo', 'ordine': 99, 'futura': 1},
        },
        // Campo che qui non esiste.
        {
          'n': 2,
          'ora': ora,
          't': 'gruppi_categorie',
          'k': {'id': 'g-nuovo'},
          'c': 'futura',
          'v': 5,
        },
        // Chiave costruita per eliminare tutte le righe.
        {
          'n': 3,
          'ora': ora,
          't': 'conti',
          'k': {'id = id OR 1': 1},
        },
        // Colonna costruita per cambiare tutte le righe.
        {
          'n': 4,
          'ora': ora,
          't': 'gruppi_categorie',
          'k': {'id': 'g-nuovo'},
          'c': "nome = 'x', ordine",
          'v': 0,
        },
      ];
      await cartella.scrivi(
        budget,
        'estraneo.jsonl',
        '${righe.map(jsonEncode).join('\n')}\n',
      );
      final conti = (await contenuto(b))['conti']!.length;

      expect(await rb.ricevi(cartella), 4);
      final dopo = await contenuto(b);
      expect(dopo['conti']!.length, conti);
      final gruppo = dopo['gruppi_categorie']!.firstWhere(
        (g) => g['id'] == 'g-nuovo',
      );
      expect(gruppo['nome'], 'Nuovo');
      expect(gruppo['ordine'], 99);
      expect(dopo['gruppi_categorie']!.where((g) => g['nome'] == 'x'), isEmpty);
    },
  );

  group('righe rimesse dopo un\'eliminazione', () {
    Future<String> spesa() => a.aggiungiTransazione(
      contoId: id.conti['Conto corrente']!,
      data: DateTime(2026, 12, 1),
      importo: -500,
      beneficiario: 'Da rimettere',
    );

    Future<List<Transazione>> rimesse(DatabaseDuckySaving db) => (db.select(
      db.transazioni,
    )..where((t) => t.beneficiario.equals('Da rimettere'))).get();

    /// Elimina su A, sincronizza, poi preme «Annulla».
    Future<String> eliminaEAnnulla() async {
      final t = await spesa();
      await allinea();
      await a.annulla.dimentica();
      await a.eliminaTransazione(t);
      await allinea();
      expect(await rimesse(b), isEmpty);
      await attendi();
      expect(await a.annulla.annulla(), isTrue);
      return t;
    }

    test('l\'annulla di un\'eliminazione arriva agli altri', () async {
      await eliminaEAnnulla();
      await allinea();
      expect(await rimesse(b), hasLength(1));
      expect(await contenuto(b), await contenuto(a));
    });

    test('dopo l\'annulla le modifiche degli altri valgono ancora', () async {
      final t = await eliminaEAnnulla();
      await allinea();
      await attendi();
      await (b.update(b.transazioni)..where((x) => x.id.equals(t))).write(
        const TransazioniCompanion(importo: Value(-700)),
      );
      await allinea();
      expect((await rimesse(a)).single.importo, -700);
      expect(await contenuto(b), await contenuto(a));
    });

    test('un\'eliminazione successiva vince di nuovo', () async {
      final t = await eliminaEAnnulla();
      await allinea();
      await attendi();
      await b.eliminaTransazione(t);
      await allinea();
      expect(await rimesse(a), isEmpty);
      expect(await rimesse(b), isEmpty);
    });

    test('un dispositivo nuovo la vede anche dal riassunto', () async {
      await eliminaEAnnulla();
      await allinea();
      await ra.scriviRiassunto(cartella, forza: true);
      final c = DatabaseDuckySaving(NativeDatabase.memory());
      addTearDown(c.close);
      final rc = RegistroSinc(c);
      await rc.attiva(tmp.path, budgetId: (await ra.info()).budgetId);
      await rc.ricevi(cartella);
      expect(await rimesse(c), hasLength(1));
    });
  });

  group('movimenti della banca scaricati su due dispositivi', () {
    final movimento = MovimentoBanca(
      idEsterno: 'REF1',
      data: DateTime(2026, 12, 10),
      importo: -1234,
      beneficiario: 'Dalla banca',
      causale: null,
      contabilizzato: true,
    );
    String conto() => id.conti['Conto corrente']!;

    Future<List<Transazione>> scaricate(DatabaseDuckySaving db) => (db.select(
      db.transazioni,
    )..where((t) => t.idEsterno.equals('REF1'))).get();

    setUp(allinea);

    test('resta una sola transazione e una sola riga di storico', () async {
      await a.importaMovimentiBanca(conto(), [movimento]);
      await attendi();
      await b.importaMovimentiBanca(conto(), [movimento]);
      await allinea();
      expect(await scaricate(a), hasLength(1));
      expect(await a.select(a.storicoBanca).get(), hasLength(1));
      expect(await contenuto(b), await contenuto(a));
    });

    test('una modifica fatta prima del secondo scarico resta', () async {
      await a.importaMovimentiBanca(conto(), [movimento]);
      final t = (await scaricate(a)).single;
      await attendi();
      final categoria = id.categorie.values.last;
      await a.categorizza(t.id, categoria);
      await attendi();
      await b.importaMovimentiBanca(conto(), [movimento]);
      await allinea();
      expect((await scaricate(a)).single.categoriaId, categoria);
      expect((await scaricate(b)).single.categoriaId, categoria);
      expect(await contenuto(b), await contenuto(a));
    });

    test('un\'eliminazione vince sul secondo scarico', () async {
      await a.importaMovimentiBanca(conto(), [movimento]);
      await a.eliminaTransazione((await scaricate(a)).single.id);
      await attendi();
      await b.importaMovimentiBanca(conto(), [movimento]);
      await allinea();
      expect(await scaricate(a), isEmpty);
      expect(await scaricate(b), isEmpty);
    });

    test('anche un movimento «Da abbinare» resta uno solo', () async {
      for (final giorno in [8, 9]) {
        await a.aggiungiTransazione(
          contoId: conto(),
          data: DateTime(2026, 12, giorno),
          importo: -1234,
        );
      }
      await allinea();
      await a.importaMovimentiBanca(conto(), [movimento]);
      await attendi();
      await b.importaMovimentiBanca(conto(), [movimento]);
      await allinea();
      expect(await a.select(a.movimentiDaAbbinare).get(), hasLength(1));
      expect(await contenuto(b), await contenuto(a));
    });

    test('un id già occupato non ferma lo scarico', () async {
      await a.importaMovimentiBanca(conto(), [movimento]);
      final t = (await scaricate(a)).single;
      // Spostata su un altro conto e senza storico (dati di prima): allo
      // scarico il movimento torna, con l'id già preso.
      await (a.update(a.transazioni)..where((x) => x.id.equals(t.id))).write(
        TransazioniCompanion(contoId: Value(id.conti['Contanti']!)),
      );
      await a.delete(a.storicoBanca).go();
      final esito = await a.importaMovimentiBanca(conto(), [movimento]);
      expect(esito.nuove, 1);
    });
  });
}

/// Cartella che elenca per primo il file [primo].
class _PrimaDi implements CartellaSinc {
  _PrimaDi(this._cartella, this._primo);

  final CartellaSinc _cartella;
  final String _primo;

  @override
  Future<List<String>> elenca(String budget) async {
    final file = await _cartella.elenca(budget);
    return [
      if (file.contains(_primo)) _primo,
      ...file.where((f) => f != _primo),
    ];
  }

  @override
  Future<String?> leggi(String budget, String nome) =>
      _cartella.leggi(budget, nome);

  @override
  Future<void> scrivi(String budget, String nome, String contenuto) =>
      _cartella.scrivi(budget, nome, contenuto);

  @override
  Future<void> aggiungi(String budget, String nome, String contenuto) =>
      _cartella.aggiungi(budget, nome, contenuto);

  @override
  Future<int?> dimensione(String budget, String nome) =>
      _cartella.dimensione(budget, nome);

  @override
  Future<void> elimina(String budget, String nome) =>
      _cartella.elimina(budget, nome);

  @override
  Future<List<String>> budget() => _cartella.budget();

  @override
  String get descrizione => _cartella.descrizione;
}

/// Cartella che si può rompere o bloccare.
class _Guasta extends _PrimaDi {
  _Guasta(CartellaSinc cartella) : super(cartella, '');

  bool letturaRotta = false;
  Object guasto = const FileSystemException('guasto');
  Completer<void>? bloccata;

  @override
  Future<List<String>> elenca(String budget) async {
    await bloccata?.future;
    if (letturaRotta) throw guasto;
    return super.elenca(budget);
  }
}
