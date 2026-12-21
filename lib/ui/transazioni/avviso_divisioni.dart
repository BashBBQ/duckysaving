// SPDX-License-Identifier: GPL-3.0-or-later
/// Avviso per le transazioni divise le cui parti non tornano (di norma dopo
/// la sincronizzazione, se due dispositivi hanno cambiato la stessa).
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/database.dart';
import '../../l10n/contesto.dart';
import '../budget/spese_categoria.dart' show RigaSpesa;
import '../dialoghi.dart' show apriNuovaTransazione;
import '../stato_app.dart';
import '../tema.dart';

/// Non occupa spazio finché tutte le divisioni tornano.
class AvvisoDivisioni extends StatelessWidget {
  const AvvisoDivisioni({super.key});

  @override
  Widget build(BuildContext context) {
    return Osserva<List<RigaRegistro>>(
      carica: (db) => db.divisioniDaControllare(),
      caricamento: const SizedBox.shrink(),
      builder: (context, righe) {
        if (righe.isEmpty) return const SizedBox.shrink();
        return Card(
          key: const Key('avviso-divisioni'),
          margin: const EdgeInsets.only(bottom: 16),
          child: ListTile(
            leading: const Icon(Icons.warning_amber_rounded),
            title: Text(
              context.l.divisioniTitoloAvviso(righe.length),
              style: stile(peso: 700),
            ),
            subtitle: Text(context.l.divisioniSpiega),
            trailing: TextButton(
              key: const Key('controlla-divisioni'),
              onPressed: () => _mostra(context),
              child: Text(context.l.controlla),
            ),
          ),
        );
      },
    );
  }

  Future<void> _mostra(BuildContext context) => showDialog<void>(
    context: context,
    builder: (contesto) => AlertDialog(
      title: Text(
        contesto.l.divisioniDaControllare,
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 520,
        child: Osserva<List<RigaRegistro>>(
          carica: (db) => db.divisioniDaControllare(),
          builder: (context, righe) => righe.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(context.l.divisioniTornano),
                )
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                        child: Text(context.l.divisioniApriOgni),
                      ),
                      for (final r in righe)
                        RigaSpesa(
                          riga: r,
                          conCategoria: true,
                          onTap: () => apriNuovaTransazione(
                            context,
                            esistente: r.transazione,
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contesto).pop(),
          child: Text(contesto.l.chiudi),
        ),
      ],
    ),
  );
}
