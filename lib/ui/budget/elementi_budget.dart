// SPDX-License-Identifier: GPL-3.0-or-later
part of 'schermata_budget.dart';

/// Elementi della lista riordinabile: intestazioni di gruppo e categorie.
sealed class _Elemento {
  const _Elemento();
}

class _ElementoGruppo extends _Elemento {
  const _ElementoGruppo(this.gruppo, this.categorie);
  final GruppoCategorie gruppo;
  final List<Categoria> categorie;
}

class _ElementoCategoria extends _Elemento {
  const _ElementoCategoria(this.categoria);
  final Categoria categoria;
}

List<_Elemento> _elementi(DatiBudget dati) => [
  for (final g in dati.gruppi) ...[
    _ElementoGruppo(g.gruppo, g.categorie),
    for (final c in g.categorie) _ElementoCategoria(c),
  ],
];

Key _chiaveElemento(_Elemento e) => switch (e) {
  _ElementoGruppo(:final gruppo) => ValueKey('g-${gruppo.id}'),
  _ElementoCategoria(:final categoria) => ValueKey('c-${categoria.id}'),
};

/// Applica lo spostamento di un elemento (indici già corretti dalla lista,
/// [a] è la posizione finale) e salva il nuovo ordine.
///
/// Una categoria lasciata sotto un altro gruppo passa a quel gruppo. Un
/// gruppo si sposta con tutte le sue categorie e finisce dopo il gruppo in
/// cui è stato lasciato (in cima se lasciato sopra il primo).
Future<void> _spostaElemento(
  BuildContext context,
  List<_Elemento> elementi,
  int da,
  int a,
) async {
  final nuovi = [...elementi];
  final spostato = nuovi.removeAt(da);
  nuovi.insert(a, spostato);
  final db = StatoApp.leggi(context).db;

  if (spostato is _ElementoGruppo) {
    await db.riordinaGruppi([
      for (final e in nuovi)
        if (e is _ElementoGruppo) e.gruppo.id,
    ]);
    return;
  }

  if (nuovi.first is! _ElementoGruppo) return; // sopra il primo gruppo
  final ordine = <({String categoriaId, String gruppoId})>[];
  String? gruppoId;
  for (final e in nuovi) {
    switch (e) {
      case _ElementoGruppo(:final gruppo):
        gruppoId = gruppo.id;
      case _ElementoCategoria(:final categoria):
        ordine.add((categoriaId: categoria.id, gruppoId: gruppoId!));
    }
  }
  await db.riordinaCategorie(ordine);
}

/// Trascinando, l'elemento resta su fondo bianco con un'ombra leggera.
Widget _decoraTrascinamento(
  Widget figlio,
  int indice,
  Animation<double> anim,
) => Material(elevation: 4, color: Colori.superficie, child: figlio);

/// Cifra "Speso" di una categoria: toccandola si vedono le transazioni che
/// la formano. Il tocco non arriva alla riga, che cambia l'assegnato.
class _CifraSpeso extends StatelessWidget {
  const _CifraSpeso({
    required this.testo,
    required this.stile,
    required this.onTap,
  });

  final String testo;
  final TextStyle stile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l.vediLeSpese,
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            testo,
            style: stile.copyWith(
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: Colori.testoTenue,
            ),
          ),
        ),
      ),
    );
  }
}

/// Quota dell'assegnato del gruppo sul totale assegnato del mese, in grigio e
/// più piccola del nome; vuota se non c'è un totale.
Widget _quotaGruppo(
  List<Categoria> categorie,
  DatiBudget dati,
  RiepilogoBudget r,
  double dimensione,
) {
  final testo = quotaAssegnato(
    dati.somma(categorie, (v) => v.assegnato),
    r.totaleAssegnato,
  );
  if (testo == null) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Text(
      testo,
      key: const ValueKey('quota-gruppo'),
      style: stile(
        dimensione: dimensione,
        peso: 500,
        colore: Colori.testoTenue,
        cifre: true,
      ),
    ),
  );
}
