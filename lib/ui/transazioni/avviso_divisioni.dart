/// Avviso per le transazioni divise le cui parti non tornano (di norma dopo
/// la sincronizzazione, se due dispositivi hanno cambiato la stessa).
library;

import 'package:material_ui/material_ui.dart';

import '../../dati/database.dart';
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
              righe.length == 1
                  ? '1 transazione divisa da controllare'
                  : '${righe.length} transazioni divise da controllare',
              style: stile(peso: 700),
            ),
            subtitle: const Text(
              'Le parti non tornano con il totale o sono doppie: può capitare '
              'dopo la sincronizzazione.',
            ),
            trailing: TextButton(
              key: const Key('controlla-divisioni'),
              onPressed: () => _mostra(context),
              child: const Text('Controlla'),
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
        'Divisioni da controllare',
        style: stile(dimensione: 20, peso: 700, titolo: true),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      content: SizedBox(
        width: 520,
        child: Osserva<List<RigaRegistro>>(
          carica: (db) => db.divisioniDaControllare(),
          builder: (context, righe) => righe.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text('Ora tutte le divisioni tornano.'),
                )
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
                        child: Text(
                          'Apri ogni transazione, correggi o togli le parti '
                          'di troppo e salva.',
                        ),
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
          child: const Text('Chiudi'),
        ),
      ],
    ),
  );
}
