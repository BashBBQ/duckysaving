/// Report su più mesi e per beneficiario: l'andamento della spesa mese per
/// mese divisa per gruppi, la tabella delle entrate e delle uscite con totale,
/// media e netto, il patrimonio a fine mese e la spesa per beneficiario.
///
/// Ogni mese segue le regole di [calcolaReport]: la spesa di una categoria è
/// netta nel mese, i trasferimenti tra conti del budget e i saldi iniziali
/// restano fuori. Tutti gli importi sono in centesimi interi.
library;

import 'budget.dart';
import 'mese.dart';
import 'report.dart';

/// Media intera di [totale] su [n] valori, arrotondata al centesimo più
/// vicino (le metà si allontanano dallo zero).
int mediaIntera(int totale, int n) {
  if (n <= 0) return 0;
  final positivo = (totale.abs() * 2 + n) ~/ (2 * n);
  return totale < 0 ? -positivo : positivo;
}

/// I mesi da [inizio] a [fine] compresi.
List<Mese> mesiTra(Mese inizio, Mese fine) => [
  for (var m = inizio; !fine.inizio.isBefore(m.inizio); m = m.successivo) m,
];

/// Un report per ogni mese da [inizio] a [fine], nello stesso ordine.
List<Report> reportMensili({
  required Mese inizio,
  required Mese fine,
  required List<String> categorie,
  required List<MovimentoBudget> movimenti,
}) => [
  for (final m in mesiTra(inizio, fine))
    calcolaReport(
      inizio: m,
      fine: m,
      categorie: categorie,
      movimenti: movimenti,
    ),
];

/// Riga della tabella mese per mese: un gruppo (con le sue categorie) o una
/// categoria. `id` è `null` per le uscite senza categoria.
class RigaMensile {
  RigaMensile({
    required this.id,
    required this.valori,
    required this.posizione,
    this.figlie = const [],
  });

  final String? id;

  /// Un valore per mese, nell'ordine dei mesi della tabella.
  final List<int> valori;

  /// Posizione del gruppo nel Budget, per il colore; per le categorie è
  /// quella del loro gruppo.
  final int posizione;

  /// Le categorie di un gruppo con qualche importo, nell'ordine del Budget.
  final List<RigaMensile> figlie;

  late final int totale = valori.fold(0, (s, v) => s + v);

  int get media => mediaIntera(totale, valori.length);
}

/// Entrate e uscite mese per mese, con le uscite divise per gruppi e
/// categorie.
class TabellaMensile {
  TabellaMensile({
    required this.mesi,
    required this.entrate,
    required this.gruppi,
  });

  final List<Mese> mesi;

  /// Entrate di ogni mese.
  final RigaMensile entrate;

  /// Uscite per gruppo, nell'ordine del Budget; solo i gruppi con qualche
  /// uscita nel periodo, e "senza categoria" in fondo.
  final List<RigaMensile> gruppi;

  /// Uscite totali di ogni mese.
  late final RigaMensile uscite = RigaMensile(
    id: null,
    posizione: 0,
    valori: [
      for (var i = 0; i < mesi.length; i++)
        gruppi.fold(0, (s, g) => s + g.valori[i]),
    ],
  );

  /// Entrate meno uscite di ogni mese: quanto è cambiato il totale dei conti
  /// del budget, saldi iniziali esclusi.
  late final RigaMensile netto = RigaMensile(
    id: null,
    posizione: 0,
    valori: [
      for (var i = 0; i < mesi.length; i++)
        entrate.valori[i] - uscite.valori[i],
    ],
  );

  /// Uscita mensile più alta: il fondo scala del grafico dell'andamento.
  int get meseMassimo => uscite.valori.fold(0, (m, v) => v > m ? v : m);
}

/// Costruisce la tabella mese per mese da [mesi] (un report per mese) e dai
/// [gruppi] nell'ordine del Budget.
TabellaMensile tabellaMensile({
  required List<Report> mesi,
  required List<({String gruppoId, List<String> categorie})> gruppi,
}) {
  final n = mesi.length;
  // Uscite di ogni categoria (chiave null: senza categoria) per mese.
  final perCategoria = <String?, List<int>>{};
  for (final (i, r) in mesi.indexed) {
    for (final v in r.perCategoria) {
      perCategoria.putIfAbsent(v.categoriaId, () => List.filled(n, 0))[i] +=
          v.uscite;
    }
  }
  final righe = <RigaMensile>[];
  for (final (posizione, g) in gruppi.indexed) {
    final figlie = [
      for (final c in g.categorie)
        if (perCategoria[c] case final valori? when valori.any((v) => v != 0))
          RigaMensile(id: c, valori: valori, posizione: posizione),
    ];
    if (figlie.isEmpty) continue;
    righe.add(
      RigaMensile(
        id: g.gruppoId,
        posizione: posizione,
        figlie: figlie,
        valori: [
          for (var i = 0; i < n; i++) figlie.fold(0, (s, f) => s + f.valori[i]),
        ],
      ),
    );
  }
  if (perCategoria[null] case final valori?) {
    righe.add(RigaMensile(id: null, valori: valori, posizione: gruppi.length));
  }
  return TabellaMensile(
    mesi: [for (final r in mesi) r.fine],
    entrate: RigaMensile(
      id: null,
      posizione: 0,
      valori: [for (final r in mesi) r.entrate],
    ),
    gruppi: righe,
  );
}

/// Patrimonio a fine mese: la somma dei saldi di tutti i conti, compresi
/// quelli fuori budget.
class PatrimonioMese {
  const PatrimonioMese({
    required this.mese,
    required this.attivita,
    required this.debiti,
    required this.variazione,
    this.saldiIniziali = 0,
  });

  final Mese mese;

  /// Somma dei conti con saldo positivo.
  final int attivita;

  /// Somma dei conti con saldo negativo (carte di credito, prestiti): zero o
  /// negativa.
  final int debiti;

  /// Differenza rispetto alla fine del mese precedente, senza i
  /// [saldiIniziali]: solo i movimenti veri.
  final int variazione;

  /// Saldi iniziali dei conti datati nel mese: soldi che c'erano già.
  final int saldiIniziali;

  int get netto => attivita + debiti;
}

/// Saldo di ogni conto alla fine di ogni mese da [inizio] a [fine], diviso
/// in attività e debiti. Contano tutti i [movimenti]; quelli che sono un
/// saldo iniziale entrano nel saldo ma non nella variazione del mese.
List<PatrimonioMese> calcolaPatrimonio({
  required Mese inizio,
  required Mese fine,
  required Iterable<
    ({String contoId, DateTime data, int importo, bool saldoIniziale})
  >
  movimenti,
}) {
  final ordinati = movimenti.toList()..sort((a, b) => a.data.compareTo(b.data));
  final saldi = <String, int>{};
  var prossimo = 0;
  // Saldi iniziali incontrati dall'ultimo azzeramento.
  var iniziali = 0;
  void avanzaFino(DateTime limite) {
    while (prossimo < ordinati.length &&
        ordinati[prossimo].data.isBefore(limite)) {
      final m = ordinati[prossimo++];
      saldi[m.contoId] = (saldi[m.contoId] ?? 0) + m.importo;
      if (m.saldoIniziale) iniziali += m.importo;
    }
  }

  int somma() => saldi.values.fold(0, (s, v) => s + v);

  avanzaFino(inizio.inizio);
  var precedente = somma();
  final risultato = <PatrimonioMese>[];
  for (final m in mesiTra(inizio, fine)) {
    iniziali = 0;
    avanzaFino(m.fine);
    var attivita = 0;
    var debiti = 0;
    for (final s in saldi.values) {
      if (s > 0) {
        attivita += s;
      } else {
        debiti += s;
      }
    }
    risultato.add(
      PatrimonioMese(
        mese: m,
        attivita: attivita,
        debiti: debiti,
        variazione: attivita + debiti - precedente - iniziali,
        saldiIniziali: iniziali,
      ),
    );
    precedente = attivita + debiti;
  }
  return risultato;
}

/// Spesa netta verso un beneficiario nel periodo.
class SpesaBeneficiario {
  const SpesaBeneficiario({
    required this.chiave,
    required this.nome,
    required this.uscite,
    required this.transazioni,
  });

  /// Nome senza spazi ai lati e in minuscolo: "Lidl" e "lidl " sono lo
  /// stesso beneficiario.
  final String chiave;

  /// Il nome come compare la prima volta.
  final String nome;

  /// Spese meno rimborsi, sempre positiva.
  final int uscite;

  /// Quante transazioni formano la spesa.
  final int transazioni;
}

/// Nome mostrato per le transazioni senza beneficiario.
const senzaBeneficiario = 'Senza beneficiario';

/// Chiave con cui si raggruppano i beneficiari.
String chiaveBeneficiario(String nome) {
  final pulito = nome.trim().toLowerCase();
  return pulito.isEmpty ? senzaBeneficiario.toLowerCase() : pulito;
}

/// Spesa per beneficiario da [movimenti] (uscite negative, rimborsi
/// positivi), dal più grande; a parità, in ordine di nome. Restano fuori i
/// beneficiari che hanno ricevuto meno di quanto hanno restituito.
List<SpesaBeneficiario> spesaPerBeneficiario(
  Iterable<({String nome, int importo})> movimenti,
) {
  final nomi = <String, String>{};
  final netto = <String, int>{};
  final conteggio = <String, int>{};
  for (final m in movimenti) {
    final chiave = chiaveBeneficiario(m.nome);
    final nome = m.nome.trim();
    nomi.putIfAbsent(chiave, () => nome.isEmpty ? senzaBeneficiario : nome);
    netto[chiave] = (netto[chiave] ?? 0) - m.importo;
    conteggio[chiave] = (conteggio[chiave] ?? 0) + 1;
  }
  final voci = [
    for (final MapEntry(key: chiave, value: uscite) in netto.entries)
      if (uscite > 0)
        SpesaBeneficiario(
          chiave: chiave,
          nome: nomi[chiave]!,
          uscite: uscite,
          transazioni: conteggio[chiave]!,
        ),
  ];
  voci.sort((a, b) {
    final perImporto = b.uscite.compareTo(a.uscite);
    return perImporto != 0 ? perImporto : a.chiave.compareTo(b.chiave);
  });
  return voci;
}
