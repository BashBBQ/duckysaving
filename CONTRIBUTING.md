# Come contribuire

[English version](CONTRIBUTING.en.md)

Segnalazioni e proposte sono benvenute, tramite le issue del repository.

Per una modifica al codice:

1. Prepara l'ambiente come in [docs/SETUP.md](docs/SETUP.md).
2. Leggi [docs/DECISIONI.md](docs/DECISIONI.md): contiene le scelte già prese e le regole del progetto (importi in centesimi interi, dati locali senza obbligo di rete, aspetto originale).
3. Prima di aprire una pull request esegui `dart format lib test`, `flutter analyze` e `flutter test`: devono passare senza errori.
4. Se cambi le tabelle in `lib/dati/database_tabelle.dart`, esegui `dart run build_runner build`.
5. Nei test e negli esempi usa solo dati inventati: mai nomi, importi, IBAN, carte, email o chiavi reali.

Inviando una modifica accetti che sia distribuita con la licenza del progetto, GPL-3.0 o successive.
