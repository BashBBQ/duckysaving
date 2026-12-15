# DuckySaving

[English](README.en.md)

App di budget personale a base zero (metodo delle buste): ogni euro disponibile viene assegnato a una categoria prima di essere speso.

- **Piattaforme:** Windows, Linux, Android, da un'unica base di codice.
- **Tecnologia:** Flutter (Dart) con database SQLite locale.
- **Dati:** locali su ogni dispositivo, sincronizzati tramite una cartella su Google Drive o Dropbox.
- **Importazione:** transazioni e budget da fogli Google e file `.xlsx`.

## Stato


## Installare su Windows

L'eseguibile non è firmato, quindi Windows può mostrare l'avviso di SmartScreen. Il modo più semplice per evitarlo:

1. Prima di estrarre lo zip, tasto destro sul file e **Proprietà**.
2. Spunta **Sblocca** e premi **Applica**.
3. Estrai lo zip in una cartella e avvia `duckysaving.exe`.

Se l'avviso compare lo stesso, premi **Ulteriori informazioni** e poi **Esegui comunque**.

## Collegamento alle banche (facoltativo)

L'app funziona senza collegare nessuna banca. Su Windows e Linux si possono scaricare i movimenti di ING, Webank, N26 e HYPE tramite Enable Banking; **HYPE** e **Webank** sono in beta, provate ma non garantite. **Su Android le banche non sono supportate.**

L'app Enable Banking del progetto è «restricted», solo per uso personale del proprietario, quindi ognuno usa la propria:

1. Registrati su [enablebanking.com](https://enablebanking.com/sign-in/) (gratis per uso personale).
2. Crea una tua applicazione in ambiente PRODUCTION, con redirect `https://bashbbq.github.io/duckysaving/callback`, e scarica la chiave `.pem` che ti viene data.
3. Attiva l'applicazione con «Activate by linking accounts».
4. In DuckySaving, sezione **Banche**, inserisci l'Application ID e premi **Importa chiave .pem**.

La chiave resta nel portachiavi del tuo computer. Dettagli nella [guida](docs/GUIDA.md#banche).

## Come si usa

La [guida all'uso](docs/GUIDA.md) spiega in breve il metodo a base zero e le schermate dell'app.

## Documentazione

| File | Contenuto |
|---|---|
| [docs/GUIDA.md](docs/GUIDA.md) | Guida all'uso: il metodo e come si usa l'app, con le immagini |
| [docs/DECISIONI.md](docs/DECISIONI.md) | Scelte tecniche e relative motivazioni |
| [docs/FUNZIONI.md](docs/FUNZIONI.md) | Funzioni previste, schermate e dati di esempio |
| [docs/SETUP.md](docs/SETUP.md) | Cosa installare per compilare su Windows, Linux e Android |

## Licenza

DuckySaving è software libero, distribuito con licenza [GNU GPL versione 3](LICENSE) (solo versione 3). Le licenze delle dipendenze sono elencate in [docs/LICENZE_DIPENDENZE.md](docs/LICENZE_DIPENDENZE.md); i font Inter e Space Grotesk sono sotto SIL Open Font License (`assets/fonts/OFL-*.txt`). Per contribuire vedi [CONTRIBUTING.md](CONTRIBUTING.md).
