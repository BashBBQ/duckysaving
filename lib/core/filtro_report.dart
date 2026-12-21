// SPDX-License-Identifier: GPL-3.0-or-later
/// Filtri del Report per conto, categoria e beneficiario.
library;

import 'andamento.dart' show chiaveBeneficiario;

/// Quali transazioni contano nel Report. Un insieme `null` vuol dire
/// "tutti"; un insieme vuoto non è ammesso (equivarrebbe a non mostrare
/// niente).
///
/// - **Conti:** solo le transazioni dei conti scelti; il patrimonio solo di
///   quei conti.
/// - **Categorie:** solo le transazioni di quelle categorie; restano quindi
///   fuori le entrate da assegnare e le uscite senza categoria. Anche
///   l'assegnato si limita alle categorie scelte.
/// - **Beneficiari:** solo le transazioni di quei beneficiari (confrontati
///   come in [chiaveBeneficiario], senza badare a maiuscole e spazi).
class FiltroReport {
  const FiltroReport({this.conti, this.categorie, this.beneficiari});

  final Set<String>? conti;
  final Set<String>? categorie;

  /// Chiavi dei beneficiari, da [chiaveBeneficiario].
  final Set<String>? beneficiari;

  /// Quanti filtri sono attivi, da 0 a 3.
  int get attivi =>
      (conti == null ? 0 : 1) +
      (categorie == null ? 0 : 1) +
      (beneficiari == null ? 0 : 1);

  bool get vuoto => attivi == 0;

  /// Vero se la transazione passa il filtro.
  bool accetta({
    required String contoId,
    required String? categoriaId,
    required String? beneficiario,
  }) {
    if (conti != null && !conti!.contains(contoId)) return false;
    if (categorie != null &&
        (categoriaId == null || !categorie!.contains(categoriaId))) {
      return false;
    }
    if (beneficiari != null &&
        !beneficiari!.contains(chiaveBeneficiario(beneficiario ?? ''))) {
      return false;
    }
    return true;
  }

  /// Vero se il conto conta per il patrimonio.
  bool accettaConto(String contoId) =>
      conti == null || conti!.contains(contoId);

  /// Vero se l'assegnato della categoria conta.
  bool accettaCategoria(String categoriaId) =>
      categorie == null || categorie!.contains(categoriaId);

  FiltroReport copiaCon({
    Set<String>? Function()? conti,
    Set<String>? Function()? categorie,
    Set<String>? Function()? beneficiari,
  }) => FiltroReport(
    conti: conti == null ? this.conti : conti(),
    categorie: categorie == null ? this.categorie : categorie(),
    beneficiari: beneficiari == null ? this.beneficiari : beneficiari(),
  );

  static bool _uguali(Set<String>? a, Set<String>? b) => a == null
      ? b == null
      : b != null && a.length == b.length && a.containsAll(b);

  @override
  bool operator ==(Object other) =>
      other is FiltroReport &&
      _uguali(conti, other.conti) &&
      _uguali(categorie, other.categorie) &&
      _uguali(beneficiari, other.beneficiari);

  @override
  int get hashCode => Object.hash(
    conti == null ? null : Object.hashAllUnordered(conti!),
    categorie == null ? null : Object.hashAllUnordered(categorie!),
    beneficiari == null ? null : Object.hashAllUnordered(beneficiari!),
  );
}
