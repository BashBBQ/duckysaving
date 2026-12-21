// SPDX-License-Identifier: GPL-3.0-or-later
/// Schermata Transazioni: il registro di un conto.
library;

import '../../l10n/app_localizations.dart';
import '../../l10n/contesto.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/importo.dart';
import '../../core/mese.dart';
import '../../dati/database.dart';
import '../da_assegnare.dart';
import '../dialoghi.dart';
import '../formati.dart';
import '../selettore_mese.dart';
import '../guscio.dart' show larghezzaDesktop;
import '../ricorrenti/schermata_ricorrenti.dart';
import '../stato_app.dart';
import '../tema.dart';
import 'avviso_divisioni.dart';

part 'elenco_registro.dart';
part 'intestazione_registro.dart';
part 'righe_registro.dart';
part 'tabella_registro.dart';

class _DatiRegistro {
  _DatiRegistro({
    required this.conto,
    required this.riconciliato,
    required this.daRiconciliare,
    required this.righe,
    this.conti = const [],
  });

  /// Conto mostrato; `null` per il registro di tutti i conti.
  final SaldoConto? conto;

  String titolo(AppLocalizations l) {
    final c = conto;
    if (c == null) return l.tuttiIConti;
    return c.conto.chiuso ? l.contoChiusoTitolo(c.conto.nome) : c.conto.nome;
  }

  final int riconciliato;
  final int daRiconciliare;
  final List<RigaRegistro> righe;

  /// Conti aperti, per il menu del filtro per conto.
  final List<SaldoConto> conti;
}

Future<_DatiRegistro?> _carica(
  DatabaseDuckySaving db,
  String? contoId,
  bool tutti,
) async {
  final aperti = await db.saldiConti();
  var saldi = aperti;
  // Un conto chiuso si apre dall'elenco dei conti chiusi: storico visibile.
  if (!tutti && contoId != null && !saldi.any((s) => s.conto.id == contoId)) {
    final chiusi = await db.saldiConti(chiusi: true);
    if (chiusi.any((s) => s.conto.id == contoId)) saldi = chiusi;
  }
  if (saldi.isEmpty) return null;
  if (tutti) {
    return _DatiRegistro(
      conto: null,
      riconciliato: saldi.fold(0, (s, c) => s + c.riconciliato),
      daRiconciliare: saldi.fold(0, (s, c) => s + c.daRiconciliare),
      righe: await db.registroConto(null, senzaChiusi: true),
      conti: aperti,
    );
  }
  final saldo = saldi.firstWhere(
    (s) => s.conto.id == contoId,
    orElse: () => saldi.first,
  );
  return _DatiRegistro(
    conto: saldo,
    riconciliato: saldo.riconciliato,
    daRiconciliare: saldo.daRiconciliare,
    righe: await db.registroConto(saldo.conto.id),
    conti: aperti,
  );
}

/// Testi di una riga, condivisi tra tabella ed elenco.
({String beneficiario, String categoria}) testiRiga(
  AppLocalizations l,
  RigaRegistro r,
) {
  final t = r.transazione;
  if (r.trasferimento) {
    final altro = r.contoCollegato ?? l.contoEliminato;
    return (
      beneficiario: t.importo < 0
          ? l.trasferimentoA(altro)
          : l.trasferimentoDa(altro),
      categoria: l.tipoTrasferimento,
    );
  }
  return (
    // Il nome del saldo iniziale è salvato in italiano: si traduce a video.
    beneficiario: t.saldoIniziale && t.beneficiario == 'Saldo iniziale'
        ? l.saldoIniziale
        : t.beneficiario ?? '',
    categoria:
        r.categoria ??
        (t.importo == 0
            ? l.senzaImporto
            : t.importo > 0
            ? nomeDaAssegnare(l, t.meseSuccessivo)
            : l.senzaCategoria),
  );
}

/// Vero se [ricerca] è un importo e corrisponde a [centesimi], col segno
/// o senza: «40» trova gli importi da 40,00 a 40,99; con i decimali
/// («12,5», «12.50») trova quelli che cominciano così. I punti delle
/// migliaia si possono scrivere o no («1.250» o «1250»).
bool importoCorrisponde(int centesimi, String ricerca) {
  var q = ricerca.trim().replaceAll('€', '').replaceAll(' ', '');
  q = q.replaceFirst(RegExp(r'^[-−+]'), '');
  if (!RegExp(r'^\d[\d.,]*$').hasMatch(q)) return false;
  // Un punto seguito da una o due cifre in fondo è la virgola decimale.
  final decimale = RegExp(r'[.,](\d{0,2})$').firstMatch(q);
  String interi;
  String? decimali;
  if (decimale != null) {
    interi = q.substring(0, decimale.start).replaceAll(RegExp('[.,]'), '');
    decimali = decimale.group(1);
  } else {
    interi = q.replaceAll(RegExp('[.,]'), '');
  }
  if (interi.isEmpty) return false;
  final valore = centesimi.abs();
  if (BigInt.parse(interi) != BigInt.from(valore ~/ 100)) return false;
  if (decimali == null || decimali.isEmpty) return true;
  return (valore % 100).toString().padLeft(2, '0').startsWith(decimali);
}

/// Vero per un'uscita senza categoria (trasferimenti esclusi): quella che
/// riduce "Da assegnare" senza che nessuna categoria la copra.
bool eUscitaSenzaCategoria(RigaRegistro r) {
  return !r.trasferimento &&
      !r.transazione.saldoIniziale &&
      r.voci.any((v) => v.categoriaId == null && v.importo < 0);
}

/// Mese del budget in cui conta [r] (come [MovimentoBudget.mese]).
Mese meseBudgetDi(RigaRegistro r) {
  final t = r.transazione;
  final m = Mese.di(t.data);
  return t.meseSuccessivo &&
          t.categoriaId == null &&
          !r.divisa &&
          !r.trasferimento
      ? m.successivo
      : m;
}

bool _corrisponde(AppLocalizations l, RigaRegistro r, String ricerca) {
  if (ricerca.isEmpty) return true;
  if (importoCorrisponde(r.transazione.importo, ricerca)) return true;
  final testi = testiRiga(l, r);
  final q = ricerca.toLowerCase();
  return [
    testi.beneficiario,
    testi.categoria,
    r.transazione.nota ?? '',
  ].any((s) => s.toLowerCase().contains(q));
}

/// Colonne per cui si può ordinare il registro.
enum OrdinePer {
  data,
  conto,
  beneficiario,
  categoria,
  nota,
  uscita,
  entrata,
  stato;

  String etichetta(AppLocalizations l) => switch (this) {
    data => l.data,
    conto => l.conto,
    beneficiario => l.beneficiario,
    categoria => l.categoria,
    nota => l.nota,
    uscita => l.tipoUscita,
    entrata => l.tipoEntrata,
    stato => l.stato,
  };
}

/// Ordina le righe per [colonna]. A parità di valore vale la data, dalla più
/// recente. Per Uscita ed Entrata le righe senza importo in quella colonna
/// stanno sempre in fondo, in qualunque verso.
List<RigaRegistro> ordinaRighe(
  AppLocalizations l,
  List<RigaRegistro> righe,
  OrdinePer colonna, {
  required bool crescente,
}) {
  int perData(RigaRegistro a, RigaRegistro b) {
    final c = b.transazione.data.compareTo(a.transazione.data);
    return c != 0 ? c : b.transazione.importo.compareTo(a.transazione.importo);
  }

  int testo(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

  int? importoColonna(RigaRegistro r) {
    final i = r.transazione.importo;
    return switch (colonna) {
      OrdinePer.uscita => i < 0 ? -i : null,
      OrdinePer.entrata => i > 0 ? i : null,
      _ => null,
    };
  }

  int confronta(RigaRegistro a, RigaRegistro b) {
    switch (colonna) {
      case OrdinePer.data:
        final c = perData(b, a); // crescente = dalla più vecchia
        return crescente ? c : -c;
      case OrdinePer.uscita || OrdinePer.entrata:
        final ia = importoColonna(a), ib = importoColonna(b);
        if (ia == null || ib == null) {
          if (ia == ib) return perData(a, b);
          return ia == null ? 1 : -1;
        }
        final c = crescente ? ia.compareTo(ib) : ib.compareTo(ia);
        return c != 0 ? c : perData(a, b);
      case _:
        final c = switch (colonna) {
          OrdinePer.conto => testo(a.conto, b.conto),
          OrdinePer.beneficiario => testo(
            testiRiga(l, a).beneficiario,
            testiRiga(l, b).beneficiario,
          ),
          OrdinePer.categoria => testo(
            testiRiga(l, a).categoria,
            testiRiga(l, b).categoria,
          ),
          OrdinePer.nota => testo(
            a.transazione.nota ?? '',
            b.transazione.nota ?? '',
          ),
          // Crescente: prima le da riconciliare.
          _ => (a.transazione.riconciliata ? 1 : 0).compareTo(
            b.transazione.riconciliata ? 1 : 0,
          ),
        };
        if (c != 0) return crescente ? c : -c;
        return perData(a, b);
    }
  }

  return [...righe]..sort(confronta);
}

class SchermataTransazioni extends StatefulWidget {
  const SchermataTransazioni({super.key});

  @override
  State<SchermataTransazioni> createState() => _SchermataTransazioniState();
}

class _SchermataTransazioniState extends State<SchermataTransazioni> {
  // Il testo vive nel controller, posseduto dallo stato: campo e filtro
  // leggono la stessa fonte e non possono più divergere.
  final _controlloRicerca = TextEditingController();
  String get _ricerca => _controlloRicerca.text;
  OrdinePer _ordine = OrdinePer.data;
  bool _crescente = false;

  @override
  void dispose() {
    _controlloRicerca.dispose();
    super.dispose();
  }

  /// Tocco su una colonna: la prima volta ordina per quella colonna (le date
  /// e gli importi dal più grande, i testi dalla A), la seconda inverte.
  void _ordinaPer(OrdinePer colonna) => setState(() {
    if (_ordine == colonna) {
      _crescente = !_crescente;
    } else {
      _ordine = colonna;
      _crescente =
          !(colonna == OrdinePer.data ||
              colonna == OrdinePer.uscita ||
              colonna == OrdinePer.entrata);
    }
  });

  @override
  Widget build(BuildContext context) {
    final stato = StatoApp.di(context);
    final contoId = stato.contoId;
    final tutti = stato.tuttiIConti;
    final soloSenza = stato.soloSenzaCategoria;
    final meseSenza = stato.meseSenzaCategoria;
    final perMese = stato.registroPerMese;
    final mese = stato.mese;
    return Osserva<_DatiRegistro?>(
      chiave: (contoId, tutti),
      carica: (db) => _carica(db, contoId, tutti),
      builder: (context, dati) {
        if (dati == null) {
          return Scaffold(
            appBar: AppBar(title: Text(context.l.sezioneTransazioni)),
            body: Center(child: Text(context.l.nonCiSonoConti)),
          );
        }
        final righe = ordinaRighe(
          context.l,
          [
            for (final r in dati.righe)
              if (_corrisponde(context.l, r, _ricerca) &&
                  (!perMese || meseBudgetDi(r) == mese) &&
                  (!soloSenza ||
                      (eUscitaSenzaCategoria(r) &&
                          (meseSenza == null || meseBudgetDi(r) == meseSenza))))
                r,
          ],
          // Senza la colonna Conto non si ordina per conto.
          _ordine == OrdinePer.conto && dati.conto != null
              ? OrdinePer.data
              : _ordine,
          crescente: _crescente,
        );
        final contoNuove = dati.conto?.conto.id;
        return LayoutBuilder(
          builder: (context, vincoli) {
            final largo = vincoli.maxWidth >= 640;
            return Scaffold(
              appBar: largo ? null : _barraTelefono(context, dati),
              floatingActionButton: largo
                  ? null
                  : FloatingActionButton(
                      tooltip: context.l.aggiungiTransazione,
                      backgroundColor: Colori.primario,
                      foregroundColor: Colori.suPrimario,
                      onPressed: () =>
                          apriNuovaTransazione(context, contoId: contoNuove),
                      child: const Icon(Icons.add),
                    ),
              body: _corpo(context, dati, righe, largo, vincoli.maxWidth),
            );
          },
        );
      },
    );
  }

  /// Intestazione, ricerca e registro. Le righe sono in una lista pigra: si
  /// costruiscono solo quelle visibili, qualunque sia lo storico.
  Widget _corpo(
    BuildContext context,
    _DatiRegistro dati,
    List<RigaRegistro> righe,
    bool largo,
    double larghezza,
  ) {
    final perMese = StatoApp.leggi(context).registroPerMese;
    final tabella = largo
        ? _Tabella(
            conColonnaConto: dati.conto == null,
            ordine: _ordine,
            crescente: _crescente,
            onOrdina: _ordinaPer,
          )
        : null;
    final elenco = _Elenco(conConto: dati.conto == null);
    final vuoto = righe.isEmpty;
    // Con la tabella la prima voce è l'intestazione delle colonne.
    final intestazioneTabella = tabella != null && !vuoto ? 1 : 0;
    final riquadro = BoxDecoration(
      color: Colori.superficie,
      border: Border.all(color: Colori.bordo),
      borderRadius: BorderRadius.circular(Colori.raggioCarta),
    );
    final lista = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: largo
              ? const EdgeInsets.fromLTRB(32, 24, 32, 32)
              : const EdgeInsets.fromLTRB(16, 16, 16, 88),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (largo) ...[
                      _Intestazione(dati: dati),
                      const SizedBox(height: 20),
                    ] else ...[
                      _Saldi(dati: dati),
                      const SizedBox(height: 16),
                    ],
                    // Sul telefono il filtro serve solo nel registro di tutti i
                    // conti: in quello di un conto lo spazio è per le righe.
                    if (largo || dati.conto == null) ...[
                      _BarraFiltri(dati: dati),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _CampoRicerca(
                          controllo: _controlloRicerca,
                          onChanged: (_) => setState(() {}),
                        ),
                        if (largo || StatoApp.di(context).soloSenzaCategoria)
                          _FiltroSenzaCategoria(),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const AvvisoDivisioni(),
                    if (vuoto)
                      Riquadro(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            StatoApp.leggi(context).soloSenzaCategoria
                                ? context.l.nessunaUscitaSenzaCategoria
                                : _ricerca.isEmpty
                                ? (perMese
                                      ? context.l.nessunaTransazioneMese
                                      : context.l.nessunaTransazione)
                                : context.l.nessunaTransazioneRicerca,
                            style: stile(colore: Colori.testoTenue),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (!vuoto)
                DecoratedSliver(
                  // Il riquadro unico: solo dove le righe non sono schede
                  // staccate (Paperella, Notte sul telefono) né piatte
                  // (Nebbia).
                  decoration: switch (Colori.disposizione) {
                    Disposizione.classica => riquadro,
                    Disposizione.icone when tabella != null => riquadro,
                    _ => const BoxDecoration(),
                  },
                  sliver: SliverList.builder(
                    itemCount: righe.length + intestazioneTabella,
                    itemBuilder: (context, i) {
                      if (intestazioneTabella == 1 && i == 0) {
                        return tabella!.intestazione(context);
                      }
                      final k = i - intestazioneTabella;
                      return Material(
                        type: MaterialType.transparency,
                        child: tabella != null
                            ? tabella.riga(context, righe[k])
                            : elenco.riga(context, righe[k], k),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    if (tabella == null || larghezza >= _Tabella.larghezzaMinima) return lista;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(width: _Tabella.larghezzaMinima, child: lista),
    );
  }

  PreferredSizeWidget _barraTelefono(BuildContext context, _DatiRegistro dati) {
    final conto = dati.conto;
    return AppBar(
      title: Text(
        dati.titolo(context.l),
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      actions: [
        // Solo nel registro di tutti i conti: negli altri la barra è piena.
        if (conto == null)
          IconButton(
            key: const Key('filtro-senza-categoria-telefono'),
            tooltip: StatoApp.di(context).soloSenzaCategoria
                ? context.l.mostraTutteTransazioni
                : context.l.mostraSoloUsciteSenzaCategoria,
            isSelected: StatoApp.di(context).soloSenzaCategoria,
            icon: const Icon(Icons.warning_amber_rounded),
            selectedIcon: const Icon(Icons.filter_alt),
            onPressed: () => StatoApp.leggi(
              context,
            ).filtraSenzaCategoria(!StatoApp.leggi(context).soloSenzaCategoria),
          ),
        PopupMenuButton<OrdinePer>(
          tooltip: context.l.ordina,
          icon: const Icon(Icons.sort),
          itemBuilder: (_) => [
            for (final o in OrdinePer.values)
              if (o != OrdinePer.conto || conto == null)
                CheckedPopupMenuItem(
                  value: o,
                  checked: o == _ordine,
                  child: Text(
                    o == _ordine
                        ? '${o.etichetta(context.l)} ${_crescente ? '↑' : '↓'}'
                        : o.etichetta(context.l),
                  ),
                ),
          ],
          onSelected: _ordinaPer,
        ),
        if (conto != null) ...[
          IconButton(
            tooltip: context.l.transazioniRicorrenti,
            icon: const Icon(Icons.autorenew),
            onPressed: () => apriRicorrentiDelConto(context, conto.conto.nome),
          ),
          IconButton(
            tooltip: context.l.modificaConto,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => mostraModificaConto(context, conto.conto),
          ),
          if (conto.conto.chiuso)
            IconButton(
              key: const Key('riapri-conto'),
              tooltip: context.l.riapriConto,
              icon: const Icon(Icons.lock_open_outlined),
              onPressed: () => _riapri(context, conto.conto),
            ),
          TextButton(
            onPressed: () => mostraRiconcilia(context, conto),
            child: Text(context.l.riconcilia),
          ),
        ],
      ],
    );
  }
}

/// Apre le sole ricorrenti del conto. Su desktop restano nell'area di
/// contenuto, con la barra laterale visibile; sul telefono è una schermata
/// con il tasto indietro.
Future<void> apriRicorrentiDelConto(BuildContext context, String nomeConto) {
  if (MediaQuery.sizeOf(context).width >= larghezzaDesktop) {
    StatoApp.leggi(context).apriRicorrentiDelConto(nomeConto);
    return Future.value();
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SchermataRicorrenti(nomeConto: nomeConto),
    ),
  );
}

/// Riapre un conto chiuso dal suo registro (stessa logica della lista dei
/// conti chiusi: torna in fondo all'ordine).
Future<void> _riapri(BuildContext context, Conto conto) =>
    StatoApp.leggi(context).db.riapriConto(conto.id);
