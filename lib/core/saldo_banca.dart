// SPDX-License-Identifier: GPL-3.0-or-later
/// Saldo del conto letto dalla banca (`GET /accounts/{uid}/balances`) e
/// confronto con il saldo del conto in DuckySaving. Importi in centesimi.
///
/// Il saldo della banca sta nel budget (colonna `saldi` dei collegamenti) e
/// viaggia con la sincronizzazione, con data e ora dello scarico.
library;

import 'dart:convert';

import '../l10n/app_localizations.dart';
import 'importo.dart';
import 'movimenti_banca.dart' show MovimentoSospeso, centesimiBanca;

/// Che cosa misura un saldo della banca.
enum TipoSaldoBanca {
  /// Contabile: solo i movimenti registrati, senza quelli in sospeso.
  contabile,

  /// Disponibile: può includere fido e movimenti in sospeso.
  disponibile,
}

/// Un saldo letto dalla banca.
class SaldoBanca {
  const SaldoBanca({required this.tipo, required this.centesimi, this.data});

  final TipoSaldoBanca tipo;
  final int centesimi;

  /// Data di riferimento dichiarata dalla banca, se c'è.
  final DateTime? data;

  Map<String, Object?> toJson() => {
    'tipo': tipo.name,
    'centesimi': centesimi,
    'data': data?.toIso8601String(),
  };

  static SaldoBanca? daJsonSalvato(Object? json) {
    if (json is! Map) return null;
    final tipo = TipoSaldoBanca.values
        .where((t) => t.name == json['tipo'])
        .firstOrNull;
    final centesimi = json['centesimi'];
    if (tipo == null || centesimi is! int) return null;
    final data = json['data'];
    return SaldoBanca(
      tipo: tipo,
      centesimi: centesimi,
      data: data is String ? DateTime.tryParse(data) : null,
    );
  }
}

/// Saldi di un conto presi dalla banca in un certo momento.
class SaldiBanca {
  const SaldiBanca({
    required this.letti,
    this.contabile,
    this.disponibile,
    this.valuta,
  });

  /// Quando li ha letti l'app.
  final DateTime letti;
  final SaldoBanca? contabile;
  final SaldoBanca? disponibile;

  /// Valuta dichiarata dalla banca (`EUR`), se diversa non si confronta.
  final String? valuta;

  /// La banca non ha dato nessun saldo utile.
  bool get vuoto => contabile == null && disponibile == null;

  /// Il saldo da confrontare: il contabile, altrimenti il disponibile.
  SaldoBanca? get perConfronto => contabile ?? disponibile;

  String toJson() => jsonEncode({
    'letti': letti.toIso8601String(),
    'valuta': valuta,
    'contabile': contabile?.toJson(),
    'disponibile': disponibile?.toJson(),
  });

  static SaldiBanca? daJsonSalvato(String? testo) {
    if (testo == null) return null;
    try {
      final m = jsonDecode(testo);
      if (m is! Map) return null;
      final letti = DateTime.tryParse('${m['letti']}');
      if (letti == null) return null;
      return SaldiBanca(
        letti: letti,
        valuta: m['valuta'] as String?,
        contabile: SaldoBanca.daJsonSalvato(m['contabile']),
        disponibile: SaldoBanca.daJsonSalvato(m['disponibile']),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Tipi ISO 20022 che Enable Banking riporta: in ordine di preferenza.
const _tipiContabili = ['CLBD', 'ITBD'];
const _tipiDisponibili = ['CLAV', 'ITAV'];

/// Legge l'elenco `balances` della risposta. Una banca può dare più saldi di
/// tipo diverso, uno solo o nessuno; le righe che non si capiscono si
/// ignorano. [quando] è il momento della lettura.
SaldiBanca saldiDaJson(List<Object?> righe, {required DateTime quando}) {
  SaldoBanca? scegli(List<String> tipi, TipoSaldoBanca tipo) {
    for (final t in tipi) {
      for (final r in righe) {
        if (r is! Map || r['balance_type'] != t) continue;
        final importo = r['balance_amount'];
        if (importo is! Map) continue;
        final c = centesimiBanca('${importo['amount'] ?? ''}', null);
        if (c == null) continue;
        final giorno = r['reference_date'] ?? r['last_change_date_time'];
        return SaldoBanca(
          tipo: tipo,
          centesimi: c,
          data: giorno is String ? DateTime.tryParse(giorno) : null,
        );
      }
    }
    return null;
  }

  String? valuta;
  for (final r in righe) {
    if (r is Map && r['balance_amount'] is Map) {
      valuta = (r['balance_amount'] as Map)['currency'] as String?;
      if (valuta != null) break;
    }
  }
  return SaldiBanca(
    letti: quando,
    valuta: valuta,
    contabile: scegli(_tipiContabili, TipoSaldoBanca.contabile),
    disponibile: scegli(_tipiDisponibili, TipoSaldoBanca.disponibile),
  );
}

/// Esito del confronto tra la banca e DuckySaving.
class ConfrontoSaldo {
  const ConfrontoSaldo({
    required this.saldoApp,
    required this.saldoBanca,
    required this.tipo,
    this.preferitoAlContabile = false,
  });

  final int saldoApp;
  final int saldoBanca;
  final TipoSaldoBanca tipo;

  /// Il contabile non tornava ma il disponibile sì (per esempio con risparmi
  /// impegnati): si confronta il disponibile.
  final bool preferitoAlContabile;

  /// App meno banca: positivo se DuckySaving segna di più.
  int get differenza => saldoApp - saldoBanca;
  bool get coincide => differenza == 0;
}

/// `null` se non c'è nulla da confrontare (nessun saldo, o valuta diversa
/// dall'euro, perché il saldo dell'app è in euro).
ConfrontoSaldo? confrontaSaldo(SaldiBanca? saldi, int saldoApp) {
  var s = saldi?.perConfronto;
  if (s == null) return null;
  if (saldi!.valuta != null && saldi.valuta != 'EUR') return null;
  var preferito = false;
  final d = saldi.disponibile;
  if (s.tipo == TipoSaldoBanca.contabile &&
      s.centesimi != saldoApp &&
      d != null &&
      d.centesimi == saldoApp) {
    s = d;
    preferito = true;
  }
  return ConfrontoSaldo(
    saldoApp: saldoApp,
    saldoBanca: s.centesimi,
    tipo: s.tipo,
    preferitoAlContabile: preferito,
  );
}

/// Movimento registrato in DuckySaving che la banca non ha ancora.
class MovimentoInAttesa {
  const MovimentoInAttesa({required this.importo, required this.nome});

  /// Centesimi: negativi per le uscite.
  final int importo;
  final String nome;
}

/// Conto di DuckySaving che sulla banca sta dentro lo stesso conto (un
/// portafoglio di accantonamento, come in HYPE): il suo saldo si somma a
/// quello del conto collegato nel confronto.
class ContoAccantonato {
  const ContoAccantonato({required this.nome, required this.saldo});

  final String nome;

  /// Centesimi.
  final int saldo;
}

/// Oltre questo numero la ricerca della combinazione costa troppo: si
/// guardano solo i primi (i più recenti).
const _maxInAttesa = 16;

/// I movimenti in attesa che spiegano [differenza] (app meno banca): tutti,
/// se la loro somma torna; altrimenti la combinazione di quelli con lo stesso
/// segno che ne copre di più senza superarla.
List<MovimentoInAttesa> spiegaDifferenza(
  int differenza,
  List<MovimentoInAttesa> inAttesa,
) {
  if (differenza == 0) return const [];
  if (inAttesa.fold(0, (s, m) => s + m.importo) == differenza) {
    return inAttesa;
  }
  final obiettivo = differenza.abs();
  final somme = <int, List<int>>{0: const []};
  var visti = 0;
  for (final (i, m) in inAttesa.indexed) {
    final importo = m.importo * differenza.sign;
    if (importo <= 0 || importo > obiettivo) continue;
    if (++visti > _maxInAttesa) break;
    for (final MapEntry(key: somma, value: indici) in [...somme.entries]) {
      if (somma + importo <= obiettivo) {
        somme.putIfAbsent(somma + importo, () => [...indici, i]);
      }
    }
  }
  final migliore = somme.keys.reduce((a, b) => a > b ? a : b);
  return [for (final i in somme[migliore]!) inAttesa[i]];
}

/// Le righe da mostrare sotto un conto collegato.
List<String> testoConfrontoSaldo(
  AppLocalizations l,
  SaldiBanca? saldi,
  int saldoApp, {
  List<MovimentoInAttesa> inAttesa = const [],
  List<ContoAccantonato> accantonati = const [],
  List<MovimentoSospeso> sospesi = const [],
  DateTime? ora,
}) {
  if (saldi == null) return const [];
  final conAccantonati = accantonati.fold(saldoApp, (s, a) => s + a.saldo);
  if (saldi.vuoto) return [l.bnSaldoNonFornito];
  final c = confrontaSaldo(saldi, conAccantonati);
  if (c == null) {
    return [l.bnSaldoNonConfrontabile(saldi.valuta ?? "?")];
  }
  final tipo = switch (c.tipo) {
    TipoSaldoBanca.contabile => l.bnSaldoContabile,
    TipoSaldoBanca.disponibile => l.bnSaldoDisponibile,
  };
  final quando = saldi.letti;
  final letto = l.bnLettoIl(
    '${quando.day}',
    '${quando.month}',
    '${quando.hour}:${quando.minute.toString().padLeft(2, '0')}',
  );
  final attesa = spiegaDifferenza(c.differenza, inAttesa);
  final nomiAccantonati = accantonati
      .map((a) => '${a.nome} ${formattaImporto(a.saldo, conValuta: true)}')
      .join(', ');
  final spiegata = attesa.fold(0, (s, m) => s + m.importo);
  final resto = c.differenza - spiegata;
  // Disponibile = saldo della banca meno i movimenti in sospeso e meno gli
  // accantonamenti; si mostra solo se è diverso dal saldo della banca.
  final disponibile =
      c.saldoBanca +
      sospesi.fold<int>(0, (s, m) => s + m.importo) -
      accantonati.fold<int>(0, (s, a) => s + a.saldo);
  final righe = [
    l.bnSaldoBanca(
      tipo,
      letto,
      formattaImporto(c.saldoBanca, conValuta: true),
      formattaImporto(c.saldoApp, conValuta: true),
    ),
    if (disponibile != c.saldoBanca)
      l.bnSaldoDisponibileRiga(formattaImporto(disponibile, conValuta: true)),
    if (accantonati.isNotEmpty) l.bnCompresiAccantonamenti(nomiAccantonati),
    if (ora != null && ora.difference(quando) > const Duration(days: 1))
      l.bnSaldoVecchio,
    if (c.coincide) l.bnSaldiCoincidono,
    if (attesa.isNotEmpty)
      l.bnInAttesaRiga(
        spiegata < 0 ? l.bnInAttesaAddebito : l.bnInAttesaAccredito,
        formattaImporto(spiegata.abs(), conValuta: true),
        attesa.map((m) => m.nome).join(', '),
      ),
    if (resto != 0)
      l.bnDifferenzaRiga(
        l.bnEtichettaDifferenza,
        formattaImporto(resto.abs(), conValuta: true),
        resto > 0 ? l.bnInPiuApp : l.bnInMenoApp,
      ),
    if (c.preferitoAlContabile)
      l.bnSaldoContabileNota(
        formattaImporto(saldi.contabile!.centesimi, conValuta: true),
      )
    else if (c.tipo == TipoSaldoBanca.disponibile)
      l.bnSoloDisponibile,
  ];
  return righe;
}
