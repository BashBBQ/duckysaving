// SPDX-License-Identifier: GPL-3.0-or-later
/// Finestre di dialogo: assegnare, impostare una categoria, creare conti e
/// categorie, riconciliare.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/budget.dart';
import '../core/importo.dart';
import '../core/mese.dart';
import '../dati/database.dart';
import 'barra_operatori.dart';
import '../l10n/app_localizations.dart';
import 'budget/spese_categoria.dart';
import 'formati.dart';
import 'guscio.dart';
import 'stato_app.dart';
import 'tema.dart';
import 'ricorrenti/schermata_ricorrenti.dart' show mostraRicorrentiCategoria;
import 'transazioni/modulo_transazione.dart';
import 'transazioni/schermata_transazioni.dart';

part 'dialoghi/assegna.dart';
part 'dialoghi/categorie.dart';
part 'dialoghi/conti.dart';

/// Validatore per i campi importo. Accetta anche calcoli ("200+50",
/// "12,50*3"); con [base] un operatore iniziale parte dal valore attuale.
String? validaImporto(
  BuildContext context,
  String? testo, {
  bool ammettiZero = true,
  bool facoltativo = false,
  int? base,
}) {
  if (testo == null || testo.trim().isEmpty) {
    return facoltativo ? null : AppLocalizations.of(context).scriviImporto;
  }
  try {
    final c = calcolaImporto(testo, base: base);
    if (!ammettiZero && c == 0) {
      return AppLocalizations.of(context).importoNonZero;
    }
  } on ImportoNonValido {
    return AppLocalizations.of(context).importoNonValido;
  }
  return null;
}

/// Centesimi di un importo facoltativo: un campo vuoto vale zero, cioè una
/// transazione senza importo (un promemoria).
int importoFacoltativo(String testo) =>
    testo.trim().isEmpty ? 0 : calcolaImporto(testo);

/// Struttura comune: titolo, contenuto con form, Annulla e un'azione.
Future<void> _dialogo(
  BuildContext context, {
  required String titolo,
  required Widget Function(BuildContext, StateSetter) contenuto,
  required String azione,
  required Future<void> Function() conferma,
  Widget? altraAzione,
}) {
  final chiaveForm = GlobalKey<FormState>();
  var inCorso = false;
  return showDialog<void>(
    context: context,
    builder: (contesto) {
      Future<void> salva() async {
        if (inCorso || !chiaveForm.currentState!.validate()) return;
        inCorso = true;
        try {
          await conferma();
        } catch (e) {
          if (contesto.mounted) {
            // Un rifiuto spiegato dal database si mostra così com'è.
            _avviso(
              contesto,
              e is OperazioneNonConsentita
                  ? e.testo(AppLocalizations.of(contesto))
                  : AppLocalizations.of(contesto).operazioneNonRiuscita('$e'),
            );
          }
          return;
        } finally {
          inCorso = false;
        }
        if (contesto.mounted) Navigator.of(contesto).pop();
      }

      return _Salvataggio(
        salva: salva,
        child: StatefulBuilder(
          builder: (contesto, aggiorna) => AlertDialog(
            title: Text(
              titolo,
              style: stile(dimensione: 20, peso: 700, titolo: true),
            ),
            content: SizedBox(
              width: 400,
              child: Form(
                key: chiaveForm,
                child: SingleChildScrollView(
                  // Spazio per l'etichetta del primo campo, che sporge sopra
                  // il bordo e altrimenti viene tagliata dallo scorrimento.
                  padding: const EdgeInsets.only(top: 8),
                  child: contenuto(contesto, aggiorna),
                ),
              ),
            ),
            actions: [
              ?altraAzione,
              TextButton(
                onPressed: () => Navigator.of(contesto).pop(),
                child: Text(AppLocalizations.of(contesto).annulla),
              ),
              FilledButton(onPressed: salva, child: Text(azione)),
            ],
          ),
        ),
      );
    },
  );
}

/// Rende il salvataggio di [_dialogo] raggiungibile dai campi (per Invio).
class _Salvataggio extends InheritedWidget {
  const _Salvataggio({required this.salva, required super.child});

  final Future<void> Function() salva;

  static Future<void> Function()? di(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Salvataggio>()?.salva;

  @override
  bool updateShouldNotify(_Salvataggio vecchio) => false;
}

/// Invio in un campo importo: se nel campo c'è un calcolo da fare
/// (`100 + 100`, o `+50` che parte da [base]) mostra il risultato e resta nel
/// campo; altrimenti salva il dialogo, come il pulsante ([salva] se dato,
/// altrimenti il salvataggio di [_dialogo]).
void invioImporto(
  BuildContext context,
  TextEditingController controller, {
  int? base,
  VoidCallback? salva,
}) {
  final testo = controller.text.trim();
  final operatore = RegExp(r'[+\-−*/×÷x:()]');
  final calcolo =
      operatore.hasMatch(testo.replaceFirst(RegExp(r'^[-−]'), '')) ||
      (base != null && RegExp(r'^[+*/×÷x:]').hasMatch(testo));
  if (calcolo) {
    try {
      final risultato = formattaImporto(calcolaImporto(testo, base: base));
      controller.value = TextEditingValue(
        text: risultato,
        selection: TextSelection.collapsed(offset: risultato.length),
      );
      return;
    } on ImportoNonValido {
      // Il validatore mostra l'errore al salvataggio.
    } on FormatException {
      // Come sopra.
    }
  }
  if (salva != null) {
    salva();
  } else {
    _Salvataggio.di(context)?.call();
  }
}

const _spazio = SizedBox(height: 16);

void _avviso(BuildContext context, String testo) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo)));

/// Apre il modulo per una nuova transazione, o per modificare [esistente]:
/// a tutto schermo sul telefono, in una finestra su desktop.
Future<void> apriNuovaTransazione(
  BuildContext context, {
  String? contoId,
  Transazione? esistente,
  bool dividi = false,
}) {
  final desktop = MediaQuery.sizeOf(context).width >= larghezzaDesktop;
  if (desktop) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 440,
          height: 720,
          child: ModuloTransazione(
            contoId: contoId,
            esistente: esistente,
            dividi: dividi,
          ),
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ModuloTransazione(
        contoId: contoId,
        esistente: esistente,
        dividi: dividi,
      ),
    ),
  );
}
