// SPDX-License-Identifier: GPL-3.0-or-later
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
    title: Text(context.l.bnIncollaCodice),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l.bnIncollaCodiceSpiega(widget.banca)),
          const SizedBox(height: 12),
          TextField(
            controller: _campo,
            autofocus: true,
            decoration: InputDecoration(labelText: context.l.bnCodice),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l.annulla),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _campo.text),
        child: Text(context.l.bnContinua),
      ),
    ],
  );
}
