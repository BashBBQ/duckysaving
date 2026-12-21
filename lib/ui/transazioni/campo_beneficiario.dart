// SPDX-License-Identifier: GPL-3.0-or-later
part of 'modulo_transazione.dart';

extension _CampoBeneficiario on _ModuloTransazioneState {
  /// Scegliendo un beneficiario già usato si propone la sua ultima
  /// categoria, se esiste ancora tra quelle visibili.
  void _sceltoBeneficiario(BeneficiarioNoto b, _DatiModulo dati) {
    _beneficiario.text = b.nome;
    _sceltoCategoria(b, dati);
  }

  void _sceltoCategoria(BeneficiarioNoto b, _DatiModulo dati) {
    final c = b.categoriaId;
    if (_parti != null) return;
    if (c == null || !dati.categorie.any((r) => r.$2.id == c)) return;
    _aggiorna(() {
      _categoriaId = c;
      _meseSuccessivo = false;
      _versioneCategoria++;
    });
  }

  Widget _campoBeneficiario(_DatiModulo dati, DatabaseDuckySaving db) {
    return RawAutocomplete<BeneficiarioNoto>(
      textEditingController: _beneficiario,
      focusNode: _fuocoBeneficiario,
      displayStringForOption: (b) => b.nome,
      optionsBuilder: (valore) {
        final q = valore.text.trim().toLowerCase();
        if (q.isEmpty) return const [];
        // Prima i nomi che cominciano con il testo, poi quelli che lo
        // contengono; ognuno dal più usato.
        final inizio = <BeneficiarioNoto>[];
        final dentro = <BeneficiarioNoto>[];
        for (final b in dati.beneficiari) {
          final nome = b.nome.toLowerCase();
          if (nome == q) continue;
          if (nome.startsWith(q)) {
            inizio.add(b);
          } else if (nome.contains(q)) {
            dentro.add(b);
          }
        }
        return [...inizio, ...dentro].take(8);
      },
      onSelected: (b) => _sceltoBeneficiario(b, dati),
      fieldViewBuilder: (context, controller, fuoco, invia) => TextFormField(
        key: const Key('beneficiario'),
        controller: controller,
        focusNode: fuoco,
        decoration: InputDecoration(labelText: context.l.beneficiario),
        onEditingComplete: () {},
        // Primo Invio: sceglie il suggerimento evidenziato, se c'è, oppure
        // conferma il nome; solo il secondo Invio salva.
        onFieldSubmitted: (_) {
          final prima = controller.text;
          invia();
          if (controller.text != prima) {
            _ultimoInvio[controller] = controller.text;
          } else {
            _invioTesto(controller, () => _salva(db));
          }
        },
        // Scritto per intero un nome già usato, senza sceglierlo
        // dall'elenco: la categoria si propone lo stesso, se manca.
        onChanged: (testo) {
          if (_categoriaId != null) return;
          final chiave = chiaveBeneficiario(testo);
          for (final b in dati.beneficiari) {
            if (chiaveBeneficiario(b.nome) == chiave) {
              _sceltoCategoria(b, dati);
              return;
            }
          }
        },
      ),
      optionsViewBuilder: (context, scegli, opzioni) {
        final nomiCategorie = {
          for (final (_, c) in dati.categorie) c.id: c.nome,
        };
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(Colori.raggio),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280, maxWidth: 400),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final (i, b) in opzioni.indexed)
                    Builder(
                      builder: (context) {
                        final evidenziata =
                            AutocompleteHighlightedOption.of(context) == i;
                        final categoria = nomiCategorie[b.categoriaId];
                        return ListTile(
                          key: Key('proposta-${chiaveBeneficiario(b.nome)}'),
                          dense: true,
                          selected: evidenziata,
                          title: Text(b.nome),
                          subtitle: categoria == null ? null : Text(categoria),
                          onTap: () => scegli(b),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Il mese successivo vale solo per un'entrata da assegnare.
  bool get _meseSuccessivoScelto =>
      _parti == null &&
      _meseSuccessivo &&
      _tipo == TipoTransazione.entrata &&
      _categoriaId == null;
}
