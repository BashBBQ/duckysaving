part of 'schermata_banche.dart';

/// Chiede il codice (o l'indirizzo) della pagina di ritorno dopo
/// l'autorizzazione in [banca]; `null` se si annulla.
///
/// Il campo vive in un widget con stato: il suo controller si libera solo
/// quando il dialogo esce davvero dall'albero, non appena si preme un
/// pulsante (durante l'animazione di chiusura il campo lo usa ancora).
Future<String?> chiediCodiceBanca(BuildContext context, String banca) =>
    showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DialogoCodice(banca: banca),
    );

class _DialogoCodice extends StatefulWidget {
  const _DialogoCodice({required this.banca});

  final String banca;

  @override
  State<_DialogoCodice> createState() => _DialogoCodiceState();
}

class _DialogoCodiceState extends State<_DialogoCodice> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Incolla il codice'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nel browser accedi a ${widget.banca} e autorizza. Alla fine si '
            'apre una pagina di DuckySaving con un codice: copialo e '
            'incollalo qui (va bene anche l\'indirizzo intero della pagina).',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _campo,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Codice'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annulla'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _campo.text),
        child: const Text('Continua'),
      ),
    ],
  );
}
