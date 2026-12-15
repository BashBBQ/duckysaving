/// Segreti del collegamento alle banche nel portachiavi di sistema
/// (Secret Service su Linux, Credential Manager su Windows, Keystore su
/// Android): id dell'app, chiave privata e sessioni. Mai nel budget, nel
/// repository o su Dropbox (BANCHE.md, punto 1). Valgono per il dispositivo.
library;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/movimenti_banca.dart' show MovimentoSospeso;
import '../core/saldo_banca.dart';

/// Sessione salvata per un conto collegato.
typedef SessioneSalvata = ({String sessione, String uid});

abstract class Portachiavi {
  Future<String?> leggi(String chiave);
  Future<void> scrivi(String chiave, String valore);
  Future<void> elimina(String chiave);
}

class PortachiaviSistema implements Portachiavi {
  const PortachiaviSistema();
  static const _archivio = FlutterSecureStorage();

  @override
  Future<String?> leggi(String chiave) async =>
      decodificaValore(await _archivio.read(key: chiave));
  @override
  Future<void> scrivi(String chiave, String valore) =>
      _archivio.write(key: chiave, value: codificaValore(valore));
  @override
  Future<void> elimina(String chiave) => _archivio.delete(key: chiave);
}

/// Su Linux il plugin tiene tutti i valori in un unico JSON nel portachiavi
/// e, con un valore su più righe come la chiave `.pem`, scrive un JSON che
/// poi non sa rileggere: l'app si chiude alla lettura. Per questo ogni
/// valore si salva in base64 (solo caratteri ASCII stampabili).
const _prefisso = 'b64:';

String codificaValore(String valore) =>
    '$_prefisso${base64.encode(utf8.encode(valore))}';

String? decodificaValore(String? salvato) {
  if (salvato == null || !salvato.startsWith(_prefisso)) return salvato;
  try {
    return utf8.decode(base64.decode(salvato.substring(_prefisso.length)));
  } on FormatException {
    return null;
  }
}

/// Portachiavi in memoria, per i test.
class PortachiaviMemoria implements Portachiavi {
  final valori = <String, String>{};
  @override
  Future<String?> leggi(String chiave) async => valori[chiave];
  @override
  Future<void> scrivi(String chiave, String valore) async =>
      valori[chiave] = valore;
  @override
  Future<void> elimina(String chiave) async => valori.remove(chiave);
}

/// Accesso tipizzato ai segreti di Enable Banking.
class SegretiBanca {
  const SegretiBanca(this.portachiavi);
  final Portachiavi portachiavi;

  static const _idApp = 'enablebanking.id_app';
  static const _chiave = 'enablebanking.chiave_pem';
  static String _sessione(String collegamento) =>
      'enablebanking.sessione.$collegamento';

  Future<String?> idApp() => portachiavi.leggi(_idApp);
  Future<void> salvaIdApp(String id) => portachiavi.scrivi(_idApp, id.trim());

  Future<String?> chiavePem() => portachiavi.leggi(_chiave);
  Future<void> salvaChiavePem(String pem) => portachiavi.scrivi(_chiave, pem);

  Future<void> eliminaCredenziali() async {
    await portachiavi.elimina(_idApp);
    await portachiavi.elimina(_chiave);
  }

  /// Sessione e `uid` del conto per il collegamento [collegamento].
  Future<SessioneSalvata?> sessione(String collegamento) async {
    final testo = await portachiavi.leggi(_sessione(collegamento));
    if (testo == null) return null;
    try {
      final m = jsonDecode(testo) as Map<String, Object?>;
      return (sessione: m['sessione'] as String, uid: m['uid'] as String);
    } catch (_) {
      return null;
    }
  }

  Future<void> salvaSessione(String collegamento, SessioneSalvata s) async {
    await portachiavi.scrivi(
      _sessione(collegamento),
      jsonEncode({'sessione': s.sessione, 'uid': s.uid}),
    );
    // Sessione nuova: il consenso è stato rinnovato.
    await impostaDaRinnovare(collegamento, false);
  }

  Future<void> eliminaSessione(String collegamento) =>
      portachiavi.elimina(_sessione(collegamento));

  static String _saldo(String collegamento) =>
      'enablebanking.saldo.$collegamento';

  /// Ultimi saldi letti dalla banca: restano sul dispositivo, fuori dal
  /// budget e dalla sincronizzazione. Un portachiavi che non risponde dà
  /// «nessun saldo», mai un errore.
  Future<SaldiBanca?> saldi(String collegamento) async {
    try {
      return SaldiBanca.daJsonSalvato(
        await portachiavi.leggi(_saldo(collegamento)),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> salvaSaldi(String collegamento, SaldiBanca saldi) async {
    try {
      await portachiavi.scrivi(_saldo(collegamento), saldi.toJson());
    } catch (_) {}
  }

  Future<void> eliminaSaldi(String collegamento) async {
    try {
      await portachiavi.elimina(_saldo(collegamento));
    } catch (_) {}
  }

  static String _sospesi(String collegamento) =>
      'enablebanking.sospesi.$collegamento';

  /// Movimenti in sospeso all'ultimo scarico: restano sul dispositivo, come i
  /// saldi.
  Future<List<MovimentoSospeso>> sospesi(String collegamento) async {
    try {
      final m = jsonDecode(
        await portachiavi.leggi(_sospesi(collegamento)) ?? '[]',
      );
      return [
        for (final v in m as List)
          MovimentoSospeso(
            importo: (v as Map)['importo'] as int,
            nome: v['nome'] as String,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> salvaSospesi(
    String collegamento,
    List<MovimentoSospeso> sospesi,
  ) async {
    try {
      if (sospesi.isEmpty) {
        await portachiavi.elimina(_sospesi(collegamento));
      } else {
        await portachiavi.scrivi(
          _sospesi(collegamento),
          jsonEncode([
            for (final m in sospesi) {'importo': m.importo, 'nome': m.nome},
          ]),
        );
      }
    } catch (_) {}
  }

  static String _accantonati(String collegamento) =>
      'enablebanking.accantonati.$collegamento';

  /// Conti di DuckySaving che sulla banca stanno dentro lo stesso conto
  /// (portafogli di accantonamento): il loro saldo si somma nel confronto.
  /// Restano sul dispositivo, come i saldi.
  Future<List<String>> accantonati(String collegamento) async {
    try {
      final m = jsonDecode(
        await portachiavi.leggi(_accantonati(collegamento)) ?? '[]',
      );
      return [if (m is List) ...m.whereType<String>()];
    } catch (_) {
      return const [];
    }
  }

  Future<void> salvaAccantonati(String collegamento, List<String> ids) async {
    try {
      if (ids.isEmpty) {
        await portachiavi.elimina(_accantonati(collegamento));
      } else {
        await portachiavi.scrivi(_accantonati(collegamento), jsonEncode(ids));
      }
    } catch (_) {}
  }

  static String _daRinnovare(String collegamento) =>
      'enablebanking.da_rinnovare.$collegamento';

  /// Esito dell'ultimo aggiornamento: la banca ha risposto che il consenso è
  /// scaduto o revocato. Resta sul dispositivo, anche tra i riavvii, finché
  /// non si rinnova il consenso o un aggiornamento riesce.
  Future<bool> daRinnovare(String collegamento) async {
    try {
      return await portachiavi.leggi(_daRinnovare(collegamento)) == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> impostaDaRinnovare(String collegamento, bool valore) async {
    try {
      if (valore) {
        await portachiavi.scrivi(_daRinnovare(collegamento), '1');
      } else {
        await portachiavi.elimina(_daRinnovare(collegamento));
      }
    } catch (_) {}
  }

  static String _nonInEuro(String collegamento) =>
      'enablebanking.non_in_euro.$collegamento';

  /// Movimenti non in euro trovati dall'ultimo aggiornamento riuscito: la
  /// banca li dà, l'app non li importa. Non è un errore del collegamento.
  Future<int> nonInEuro(String collegamento) async {
    try {
      final testo = await portachiavi.leggi(_nonInEuro(collegamento));
      return int.tryParse(testo ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> salvaNonInEuro(String collegamento, int n) async {
    try {
      if (n > 0) {
        await portachiavi.scrivi(_nonInEuro(collegamento), '$n');
      } else {
        await portachiavi.elimina(_nonInEuro(collegamento));
      }
    } catch (_) {}
  }

  static String _erroreScarico(String collegamento) =>
      'enablebanking.errore.$collegamento';

  /// Motivo per cui l'ultimo aggiornamento non è riuscito (rete, banca non
  /// raggiungibile…), escluso il consenso scaduto; `null` se è andato bene.
  Future<String?> erroreScarico(String collegamento) async {
    try {
      return await portachiavi.leggi(_erroreScarico(collegamento));
    } catch (_) {
      return null;
    }
  }

  Future<void> salvaErroreScarico(String collegamento, String? motivo) async {
    try {
      if (motivo == null) {
        await portachiavi.elimina(_erroreScarico(collegamento));
      } else {
        await portachiavi.scrivi(_erroreScarico(collegamento), motivo);
      }
    } catch (_) {}
  }
}
