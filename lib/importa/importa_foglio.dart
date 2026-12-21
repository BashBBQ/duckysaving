// SPDX-License-Identifier: GPL-3.0-or-later
/// Dal foglio letto al database: abbinamento di conti e categorie per nome,
/// riconoscimento dei doppioni, anteprima e scrittura.
///
/// A differenza dell'importazione da YNAB 4, qui non si sostituisce nulla:
/// le transazioni si aggiungono a quelle presenti e le categorie del piano
/// si abbinano a quelle che ci sono già.
library;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/mese.dart';
import '../dati/database.dart';
import 'foglio.dart';
import 'importa_ynab4.dart' show tipoDaNome;

const _uuid = Uuid();

/// Gruppo per le categorie nuove che nel foglio non hanno un gruppo.
const gruppoImportate = 'Importate';

/// Una transazione del foglio pronta da importare.
class MovimentoInAnteprima {
  MovimentoInAnteprima({
    required this.movimento,
    required this.conto,
    required this.contoId,
    required this.categoria,
    required this.categoriaId,
    required this.categoriaNuova,
    required this.categoriaDalBeneficiario,
    required this.doppione,
    required this.simile,
  }) : scelta = doppione == Corrispondenza.nessuna;

  final MovimentoFoglio movimento;

  /// Nome del conto, e il suo id se esiste già.
  final String conto;
  final String? contoId;

  /// Nome della categoria da mostrare ("Gruppo: Categoria" se nuova), e il
  /// suo id se esiste già; entrambi `null` per "Da assegnare".
  final String? categoria;
  final String? categoriaId;

  /// La categoria da creare, se non c'è.
  final ({String gruppo, String nome})? categoriaNuova;

  /// Vero se la categoria non era nel foglio ma viene dall'ultima
  /// transazione con lo stesso beneficiario.
  final bool categoriaDalBeneficiario;

  final Corrispondenza doppione;

  /// La transazione già presente che sembra la stessa.
  final Transazione? simile;

  /// Se importarla: all'inizio sì per le nuove, no per i doppioni.
  bool scelta;
}

/// Una categoria del piano pronta da importare.
class VoceInAnteprima {
  VoceInAnteprima({
    required this.voce,
    required this.gruppo,
    required this.categoriaId,
    required this.assegnatoPrima,
  });

  final VocePiano voce;

  /// Gruppo in cui sta (o starà) la categoria.
  final String gruppo;

  /// Id della categoria se esiste già; `null` se si crea.
  final String? categoriaId;

  /// Quanto era già assegnato nel mese scelto.
  final int assegnatoPrima;

  bool get nuova => categoriaId == null;
}

/// Tutto quello che l'importazione farà, da mostrare prima di importare.
class AnteprimaImportazione {
  AnteprimaImportazione({
    required this.lettura,
    required this.movimenti,
    required this.voci,
    required this.scartate,
    required this.contiNuovi,
    required this.categorieNuove,
    required this.gruppiNuovi,
    required this.mese,
  });

  final LetturaFoglio lettura;
  final List<MovimentoInAnteprima> movimenti;
  final List<VoceInAnteprima> voci;
  final List<RigaScartata> scartate;
  final List<String> contiNuovi;

  /// "Gruppo: Categoria" delle categorie da creare.
  final List<String> categorieNuove;
  final List<String> gruppiNuovi;

  /// Mese in cui assegnare gli importi del piano.
  final Mese mese;

  Iterable<MovimentoInAnteprima> get scelti => movimenti.where((m) => m.scelta);

  /// Categorie e conti nuovi che servono davvero: per le transazioni solo
  /// quelli delle righe scelte.
  ({List<String> conti, List<String> categorie, List<String> gruppi})
  get daCreare {
    if (lettura.tipo == TipoFoglio.budget) {
      return (conti: const [], categorie: categorieNuove, gruppi: gruppiNuovi);
    }
    final conti = <String>{};
    final categorie = <String>{};
    final gruppi = <String>{};
    for (final m in scelti) {
      if (m.contoId == null) conti.add(m.conto);
      if (m.categoriaNuova case final c?) {
        categorie.add('${c.gruppo}: ${c.nome}');
        if (gruppiNuovi.contains(c.gruppo)) gruppi.add(c.gruppo);
      }
    }
    return (
      conti: conti.toList(),
      categorie: categorie.toList(),
      gruppi: gruppi.toList(),
    );
  }
}

/// Quanto è stato importato.
typedef EsitoFoglio = ({
  int transazioni,
  int conti,
  int categorie,
  int assegnazioni,
});

/// Prepara l'anteprima di [lettura] su [db].
///
/// Le transazioni senza conto nel foglio vanno sul conto [contoId] oppure,
/// se [nuovoConto] è indicato, su un conto nuovo con quel nome; senza l'uno
/// e l'altro sono scartate. Gli importi del piano si assegnano in [mese].
Future<AnteprimaImportazione> preparaImportazione(
  DatabaseDuckySaving db,
  LetturaFoglio lettura, {
  String? contoId,
  String? nuovoConto,
  required Mese mese,
}) async {
  final conti = await db.select(db.conti).get();
  final gruppi = await db.select(db.gruppiCategorie).get();
  final categorie = await (db.select(
    db.categorie,
  )..orderBy([(c) => OrderingTerm.asc(c.ordine)])).get();

  final contiPerNome = {for (final c in conti) chiaveNome(c.nome): c};
  final gruppiPerId = {for (final g in gruppi) g.id: g};
  final gruppiPerNome = {for (final g in gruppi) chiaveNome(g.nome): g};

  /// Cerca una categoria per nome, preferendo quella nel gruppo indicato.
  // Sotto quali gruppi il foglio scrive ogni nome di categoria.
  final gruppiNelFoglio = <String, Set<String>>{};
  void nelFoglio(String nome, String? gruppo) {
    if (gruppo == null) return;
    (gruppiNelFoglio[chiaveNome(nome)] ??= {}).add(chiaveNome(gruppo));
  }

  for (final v in lettura.voci) {
    nelFoglio(v.categoria, v.gruppo);
  }
  for (final m in lettura.movimenti) {
    if (m.categoria case final testo?) {
      final parti = dividiCategoria(testo);
      nelFoglio(parti.nome, parti.gruppo);
    }
  }

  // Con un gruppo, vale la categoria di quel gruppo. Quella di un altro si
  // prende solo se il gruppo scritto non c'è, il nome è uno solo e il foglio
  // non lo ripete sotto altri gruppi.
  Categoria? cercaCategoria(String nome, String? gruppo) {
    final chiave = chiaveNome(nome);
    final stessoNome = categorie
        .where((c) => chiaveNome(c.nome) == chiave)
        .toList();
    if (gruppo == null) return stessoNome.firstOrNull;
    final g = gruppiPerNome[chiaveNome(gruppo)];
    if (g != null) {
      return stessoNome.where((c) => c.gruppoId == g.id).firstOrNull;
    }
    final unica =
        stessoNome.length == 1 && (gruppiNelFoglio[chiave]?.length ?? 0) <= 1;
    return unica ? stessoNome.single : null;
  }

  final scartate = [...lettura.scartate];
  final gruppiNuovi = <String>[];
  final categorieNuove = <String>[];

  /// Gruppo per una categoria nuova: quello esistente con lo stesso nome,
  /// altrimenti uno nuovo.
  String gruppoPer(String? nome) {
    final n = nome ?? gruppoImportate;
    final g = gruppiPerNome[chiaveNome(n)];
    if (g != null) return g.nome;
    if (!gruppiNuovi.any((x) => chiaveNome(x) == chiaveNome(n))) {
      gruppiNuovi.add(n);
    }
    return gruppiNuovi.firstWhere((x) => chiaveNome(x) == chiaveNome(n));
  }

  final voci = <VoceInAnteprima>[];
  final movimenti = <MovimentoInAnteprima>[];
  final contiNuovi = <String>[];

  if (lettura.tipo == TipoFoglio.budget) {
    final assegnato = {
      for (final a in await (db.select(
        db.assegnazioni,
      )..where((a) => a.mese.equals(mese.chiave))).get())
        a.categoriaId: a.importo,
    };
    final viste = <String>{};
    for (final v in lettura.voci) {
      final esistente = cercaCategoria(v.categoria, v.gruppo);
      final unica =
          esistente?.id ??
          chiaveNome('${v.gruppo ?? gruppoImportate}:${v.categoria}');
      if (!viste.add(unica)) {
        scartate.add((
          riga: v.riga,
          motivo: (l) => l.impCategoriaRipetuta(v.categoria),
        ));
        continue;
      }
      final String gruppo;
      if (esistente != null) {
        gruppo = gruppiPerId[esistente.gruppoId]?.nome ?? '';
      } else {
        gruppo = gruppoPer(v.gruppo);
        categorieNuove.add('$gruppo: ${v.categoria}');
      }
      voci.add(
        VoceInAnteprima(
          voce: v,
          gruppo: gruppo,
          categoriaId: esistente?.id,
          assegnatoPrima: esistente == null ? 0 : assegnato[esistente.id] ?? 0,
        ),
      );
    }
  } else {
    // Categoria usata più di recente per ogni beneficiario.
    final perBeneficiario = <String, String>{};
    final recenti =
        await (db.select(db.transazioni)
              ..where(
                (t) =>
                    t.categoriaId.isNotNull() &
                    t.beneficiario.isNotNull() &
                    t.trasferimentoId.isNull(),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.data)]))
            .get();
    for (final t in recenti) {
      perBeneficiario.putIfAbsent(
        chiaveNome(t.beneficiario!),
        () => t.categoriaId!,
      );
    }
    final categoriePerId = {for (final c in categorie) c.id: c};

    final esistenti = await db.select(db.transazioni).get();
    final daAbbinare = <MovimentoFoglio>[];
    final contoDi = <MovimentoFoglio, ({String nome, String? id})>{};
    String? contoPredefinito;
    if (contoId != null) {
      contoPredefinito = conti.where((c) => c.id == contoId).firstOrNull?.nome;
    }
    contoPredefinito ??= nuovoConto?.trim().isEmpty ?? true
        ? null
        : nuovoConto!.trim();
    for (final m in lettura.movimenti) {
      final nome = m.conto ?? contoPredefinito;
      if (nome == null) {
        scartate.add((riga: m.riga, motivo: (l) => l.impCellaMancaConto));
        continue;
      }
      final esistente = contiPerNome[chiaveNome(nome)];
      if (esistente == null &&
          !contiNuovi.any((c) => chiaveNome(c) == chiaveNome(nome))) {
        contiNuovi.add(nome);
      }
      contoDi[m] = (
        nome:
            esistente?.nome ??
            contiNuovi.firstWhere((c) => chiaveNome(c) == chiaveNome(nome)),
        id: esistente?.id,
      );
      daAbbinare.add(m);
    }
    final doppioni = trovaDoppioni(
      esistenti: [
        for (final t in esistenti)
          (chiave: t.contoId, data: t.data, importo: t.importo),
      ],
      nuove: [
        for (final m in daAbbinare)
          (
            chiave: contoDi[m]!.id ?? 'nuovo:${chiaveNome(contoDi[m]!.nome)}',
            data: m.data,
            importo: m.importo,
          ),
      ],
    );
    final nuoveCategorie = <String, ({String gruppo, String nome})>{};
    for (final (i, m) in daAbbinare.indexed) {
      String? categoria;
      String? categoriaId;
      ({String gruppo, String nome})? nuova;
      var dalBeneficiario = false;
      if (m.categoria case final testo?) {
        final parti = dividiCategoria(testo);
        final c =
            cercaCategoria(testo, null) ??
            cercaCategoria(parti.nome, parti.gruppo);
        if (c != null) {
          categoriaId = c.id;
          categoria = c.nome;
        } else {
          final chiave = chiaveNome(
            '${parti.gruppo ?? gruppoImportate}:${parti.nome}',
          );
          nuova = nuoveCategorie.putIfAbsent(
            chiave,
            () => (gruppo: gruppoPer(parti.gruppo), nome: parti.nome),
          );
          final etichetta = '${nuova.gruppo}: ${nuova.nome}';
          if (!categorieNuove.contains(etichetta)) {
            categorieNuove.add(etichetta);
          }
          categoria = etichetta;
        }
      } else if (m.beneficiario case final b?) {
        final c = categoriePerId[perBeneficiario[chiaveNome(b)]];
        if (c != null) {
          categoriaId = c.id;
          categoria = c.nome;
          dalBeneficiario = true;
        }
      }
      final d = doppioni[i];
      movimenti.add(
        MovimentoInAnteprima(
          movimento: m,
          conto: contoDi[m]!.nome,
          contoId: contoDi[m]!.id,
          categoria: categoria,
          categoriaId: categoriaId,
          categoriaNuova: nuova,
          categoriaDalBeneficiario: dalBeneficiario,
          doppione: d.tipo,
          simile: d.indice == null ? null : esistenti[d.indice!],
        ),
      );
    }
  }

  scartate.sort((a, b) => a.riga.compareTo(b.riga));
  return AnteprimaImportazione(
    lettura: lettura,
    movimenti: movimenti,
    voci: voci,
    scartate: scartate,
    contiNuovi: contiNuovi,
    categorieNuove: categorieNuove,
    gruppiNuovi: gruppiNuovi,
    mese: mese,
  );
}

/// Scrive in [db] quello che [anteprima] prepara: per le transazioni solo le
/// righe scelte, da riconciliare; per il piano le categorie mancanti e
/// l'assegnato del mese (che sostituisce quello che c'era).
Future<EsitoFoglio> importaFoglio(
  DatabaseDuckySaving db,
  AnteprimaImportazione anteprima,
) => db.transaction(() async {
  final daCreare = anteprima.daCreare;
  final gruppiEsistenti = await db.select(db.gruppiCategorie).get();
  final idGruppi = {for (final g in gruppiEsistenti) chiaveNome(g.nome): g.id};
  var ordineGruppo = gruppiEsistenti.fold(
    0,
    (m, g) => g.ordine >= m ? g.ordine + 1 : m,
  );
  final categorieEsistenti = await db.select(db.categorie).get();
  var ordineCategoria = categorieEsistenti.fold(
    0,
    (m, c) => c.ordine >= m ? c.ordine + 1 : m,
  );
  for (final g in daCreare.gruppi) {
    idGruppi[chiaveNome(g)] = await db.creaGruppo(g, ordine: ordineGruppo++);
  }
  final idCategorie = <String, String>{};
  Future<String> categoria(String gruppo, String nome) async {
    final chiave = chiaveNome('$gruppo:$nome');
    return idCategorie[chiave] ??= await db.creaCategoria(
      idGruppi[chiaveNome(gruppo)]!,
      nome,
      ordine: ordineCategoria++,
    );
  }

  final conti = await db.select(db.conti).get();
  var ordineConto = conti.fold(0, (m, c) => c.ordine >= m ? c.ordine + 1 : m);
  final idConti = <String, String>{};
  for (final nome in daCreare.conti) {
    idConti[chiaveNome(nome)] = await db.creaConto(
      nome,
      tipoDaNome(nome),
      ordine: ordineConto++,
    );
  }

  var transazioni = 0;
  var assegnazioni = 0;
  if (anteprima.lettura.tipo == TipoFoglio.budget) {
    for (final v in anteprima.voci) {
      final id = v.categoriaId ?? await categoria(v.gruppo, v.voce.categoria);
      await db.assegna(id, anteprima.mese, v.voce.importo);
      assegnazioni++;
    }
  } else {
    final righe = <TransazioniCompanion>[];
    for (final m in anteprima.scelti) {
      final f = m.movimento;
      final contoId = m.contoId ?? idConti[chiaveNome(m.conto)]!;
      final categoriaId = switch (m.categoriaNuova) {
        final c? => await categoria(c.gruppo, c.nome),
        null => m.categoriaId,
      };
      righe.add(
        TransazioniCompanion.insert(
          id: _uuid.v4(),
          contoId: contoId,
          data: DateTime(f.data.year, f.data.month, f.data.day),
          importo: f.importo,
          beneficiario: Value(f.beneficiario),
          categoriaId: Value(categoriaId),
          nota: Value(f.nota),
        ),
      );
    }
    await db.batch((b) => b.insertAll(db.transazioni, righe));
    transazioni = righe.length;
  }
  return (
    transazioni: transazioni,
    conti: daCreare.conti.length,
    categorie: idCategorie.length,
    assegnazioni: assegnazioni,
  );
});
