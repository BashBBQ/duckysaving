// SPDX-License-Identifier: GPL-3.0-or-later
part of 'modulo_transazione.dart';

class _DatiModulo {
  _DatiModulo(this.categorie, this.conti, this.budget, this.beneficiari);

  final List<(GruppoCategorie, Categoria)> categorie;
  final List<SaldoConto> conti;
  final RiepilogoBudget budget;

  /// Beneficiari già usati, per l'autocompletamento.
  final List<BeneficiarioNoto> beneficiari;
}

/// Come rinominare il beneficiario di una transazione modificata.
enum _Rinomina { soloQuesta, tutte }

/// Una parte nell'editor della divisione: l'importo si scrive senza segno,
/// quello è del tipo (uscita o entrata).
class _Parte {
  _Parte({this.categoriaId, String importo = '', this.nota})
    : importo = TextEditingController(text: importo);

  final chiave = UniqueKey();
  final TextEditingController importo;
  String? categoriaId;

  /// Non si modifica dal modulo, ma si conserva.
  final String? nota;

  /// Centesimi scritti; zero se il campo è vuoto o non valido.
  int get centesimi {
    try {
      return importoFacoltativo(importo.text);
    } on ImportoNonValido {
      return 0;
    }
  }
}
