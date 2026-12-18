# DuckySaving

**[English](#english) · [Italiano](#italiano)**

<a id="english"></a>

## English

Personal zero-based budgeting app (the envelope method): every euro you have gets assigned to a category before it is spent. Windows, Linux and Android, one codebase (Flutter). Italian and English.

<table>
<tr>
<td align="center"><img src="docs/immagini/en/budget.png" alt="Budget" width="420"><br>Budget</td>
<td align="center"><img src="docs/immagini/en/transazioni.png" alt="Transactions" width="420"><br>Transactions</td>
</tr>
</table>

### Download

Latest version: **0.1.28**. Get it from the [download page](https://bashbbq.github.io/duckysaving/) or the [Releases page](https://github.com/BashBBQ/bashbbq.github.io/releases/latest).

1. **Linux:** AppImage or archive.
2. **Windows:** zip, unsigned. If SmartScreen warns you: right-click the zip, **Properties**, tick **Unblock**, then extract; or **More info → Run anyway**.
3. **Android:** APK (allow installation from this source).

### The zero-based method

You only budget the money you actually have. Every euro is given a job (rent, food, savings…) until **To assign** reaches zero; when you spend, the amount comes out of that category's envelope. See the [guide](docs/en/GUIDE.md).

### Your data stays yours

Everything is stored on your device, the app works offline and has no account or server of ours. Optional sync goes through a folder in your own Dropbox. See [PRIVACY.md](PRIVACY.md).

### Banks (optional)

You can download bank transactions through [Enable Banking](https://enablebanking.com/). It uses **your own** Enable Banking application (the project's one is restricted to personal use): create an application in PRODUCTION with redirect `https://bashbbq.github.io/duckysaving/callback`, download its `.pem` key, then enter the Application ID and import the key in the app's **Banks** section. Steps in the [guide](docs/en/GUIDE.md#banks). Available on Windows, Linux and Android.

1. **Tried and working:** HYPE, Webank, N26, ING.
2. **Other banks** depend on Enable Banking and are **not verified**. To try one: connect it; read balance and transactions; check amounts, dates and payees against your bank; renew the session when it expires. Please report the outcome in an [issue](https://github.com/BashBBQ/duckysaving/issues).

### License

Free software under the [GNU GPL version 3 or later](LICENSE) (GPL-3.0-or-later). Dependency licenses: [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES) and the in-app **Licenses** page. To contribute see [CONTRIBUTING.en.md](CONTRIBUTING.en.md). Developer docs: [docs/](docs/).

---

<a id="italiano"></a>

## Italiano

App di budget personale a base zero (metodo delle buste): ogni euro disponibile viene assegnato a una categoria prima di essere speso. Windows, Linux e Android, un'unica base di codice (Flutter). In italiano e in inglese.

<table>
<tr>
<td align="center"><img src="docs/immagini/budget.png" alt="Budget" width="420"><br>Budget</td>
<td align="center"><img src="docs/immagini/transazioni.png" alt="Transazioni" width="420"><br>Transazioni</td>
</tr>
</table>

### Scaricare

Ultima versione: **0.1.28**. Dalla [pagina dei download](https://bashbbq.github.io/duckysaving/) o dalle [release](https://github.com/BashBBQ/bashbbq.github.io/releases/latest).

1. **Linux:** AppImage o archivio.
2. **Windows:** zip, non firmato. Se SmartScreen avvisa: tasto destro sullo zip, **Proprietà**, spunta **Sblocca**, poi estrai; oppure **Ulteriori informazioni → Esegui comunque**.
3. **Android:** APK (consenti l'installazione da questa fonte).

### Il metodo a base zero

Fai il budget solo del denaro che hai davvero. Ogni euro riceve un compito (affitto, spesa, risparmi…) finché **Da assegnare** arriva a zero; quando spendi, l'importo esce dalla busta di quella categoria. Vedi la [guida](docs/GUIDA.md).

### I dati restano tuoi

Tutto è sul tuo dispositivo, l'app funziona senza rete e non ha account né server nostri. La sincronizzazione, facoltativa, passa da una cartella del *tuo* Dropbox. Vedi [PRIVACY.md](PRIVACY.md).

### Banche (facoltativo)

I movimenti delle banche si scaricano tramite [Enable Banking](https://enablebanking.com/), con **la tua** applicazione (quella del progetto è limitata all'uso personale): crea un'applicazione in PRODUCTION con redirect `https://bashbbq.github.io/duckysaving/callback`, scarica la chiave `.pem`, poi in **Banche** inserisci l'Application ID e importa la chiave. Passi nella [guida](docs/GUIDA.md#banche). Disponibili su Windows, Linux e Android.

1. **Provate e funzionanti:** HYPE, Webank, N26, ING.
2. **Le altre banche** dipendono da Enable Banking e **non sono verificate**. Per provarne una: collegala; leggi saldo e movimenti; controlla importi, date e beneficiari confrontandoli con la banca; rinnova la sessione alla scadenza. Segnala l'esito con una [issue](https://github.com/BashBBQ/duckysaving/issues).

### Licenza

Software libero con licenza [GNU GPL versione 3 o successive](LICENSE) (GPL-3.0-or-later). Licenze delle dipendenze: [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES) e pagina **Licenze** nell'app. Per contribuire vedi [CONTRIBUTING.md](CONTRIBUTING.md). Documentazione per chi sviluppa: [docs/](docs/).
