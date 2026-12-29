# Release

[English version](en/RELEASE.md)

Le note delle release devono già includere Windows (zip `windows-x64`): pubblicare le release con tutti e tre i file, non aggiungerli dopo.

**Automatico (al momento sospeso: Actions fermo per la quota minuti, usare i passi manuali sotto):** il workflow `Release` (`.github/workflows/release.yml`) esegue prima `tool/verifica.sh`, poi compila e pubblica da solo a ogni tag `vX.Y.Z` (il tag deve coincidere con `version:` in `pubspec.yaml`). Dopo aver alzato la versione e unito in `main`: `git tag vX.Y.Z && git push origin vX.Y.Z`. La release parte solo se Linux, Android e Windows riescono tutti e tre. Produce `duckysaving-X.Y.Z-linux-x64.tar.gz` (senza cartella `bundle`), `DuckySaving-X.Y.Z-x86_64.AppImage`, `duckysaving-X.Y.Z.apk` (firmato, controllato con `apksigner`, rifiutato se firmato in debug) e `duckysaving-X.Y.Z-windows-x64.zip`. La release `vX.Y.Z` nel repository del codice usa `GITHUB_TOKEN`; le note sono quelle di `docs/NOTE_RELEASE.md`, da scrivere prima del tag (la release fallisce se il file manca, è vuoto o non nomina la versione `X.Y.Z` esatta, così non escono le note della precedente); `versione.json` (passo 5) usa lo stesso testo in breve. Avvio a mano o PR che toccano il workflow: compila e carica solo artefatti, nessuna release. Non tocca `versione.json` (passo 5, a mano).

Prima di ogni merge (e prima di alzare la versione) eseguire `tool/verifica.sh`: format, analyze e test, perché Actions è fermo.

Segreti del repository (Settings → Secrets → Actions) che il workflow si aspetta:

- `ANDROID_KEYSTORE_BASE64` (keystore in base64: `base64 -w0 release.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`: senza, l'APK è solo di prova (`PROVA-NON-FIRMATO-…`, artefatto, mai nella release) e il job di release fallisce.
- `PUBBLICA_TOKEN`: token con permesso di scrittura sui contenuti di `BashBBQ/bashbbq.github.io`. Senza, la release pubblica (passo 4) resta manuale.

AppImage: `tool/crea_appimage.sh <versione>` dopo `flutter build linux --release` (anche in locale; scarica `appimagetool` se manca). Contiene il bundle in `usr/bin`, icona `assets/icona/icona.png` e voce di menu `tool/linux/duckysaving.desktop` (Office/Finanza). Usa le librerie GTK del sistema, come il tar.gz. Se la voce di menu non compare, `Integra e esegui` (AppImageLauncher) o `chmod +x` e doppio clic.

Passi manuali per pubblicare una nuova versione (regole in `DECISIONI.md`, voci 30 e 36). Il repository del codice è privato: i file da scaricare vanno anche in una release del repository pubblico `BashBBQ/bashbbq.github.io`, che è la pagina aperta da «Scarica».

1. Alzare `version:` in `pubspec.yaml` (es. `0.1.3+4`) e la «Versione attuale» nel README (due volte: inglese e italiano), con `flutter analyze` e `flutter test` puliti.
2. Compilare: APK firmato e bundle Linux sul Linux, zip Windows sul PC Windows (`duckysaving-<versione>-windows-x64.zip`, con `sqlite3mc.dll`). Su Windows: `flutter clean`, `flutter pub get`, `flutter build windows --release`, poi zippare il contenuto di `build\windows\x64\runner\Release`. Senza `flutter clean` restano file vecchi (`sqlite3.dll`, `native_assets.json`), che non servono.
   Pacchetto Linux: l'archivio deve contenere i file **direttamente** in `duckysaving-<versione>/` (senza la cartella `bundle`). Dal bundle appena compilato:

   ```
   V=0.1.14
   rm -rf /tmp/pacchetto && mkdir -p /tmp/pacchetto/duckysaving-$V
   cp -a build/linux/x64/release/bundle/. /tmp/pacchetto/duckysaving-$V/
   tar -czf duckysaving-$V-linux-x64.tar.gz -C /tmp/pacchetto duckysaving-$V
   tar -tzf duckysaving-$V-linux-x64.tar.gz | head -3
   ```

   Il controllo finale deve mostrare `duckysaving-$V/duckysaving` e `duckysaving-$V/lib/…`, mai `bundle`. Non usare `cp -r bundle duckysaving-$V` se la destinazione esiste già: crea `duckysaving-$V/bundle`.

   L'APK vuole `android/key.properties`: senza, la build di release fallisce (`-P accettaFirmaDebug=true` solo per prove, mai da pubblicare). **Prima di caricarlo**, controllare la firma:

   ```
   ~/Android/Sdk/build-tools/<versione>/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```

   Il certificato deve essere quello del keystore di release, non `CN=Android Debug`.

3. Release nel repository del codice: tag `v<versione>` e file caricati.

   ```
   gh release create v0.1.3 --repo BashBBQ/duckysaving-dev --title "DuckySaving 0.1.3" --notes "Novità in breve" <file…>
   ```

4. Release pubblica per i download, con gli stessi file, tag `duckysaving-v<versione>`:

   ```
   gh release create duckysaving-v0.1.3 --repo BashBBQ/bashbbq.github.io --title "DuckySaving 0.1.3" --notes "Novità in breve" <file…>
   ```

   Per aggiungere un file in seguito (es. lo zip Windows): `gh release upload duckysaving-v0.1.3 <file> --repo BashBBQ/bashbbq.github.io`.

5. **Avvisare le app installate**, solo dopo che la release pubblica esiste:

   ```
   dart run tool/versione_json.dart --note "Novità in breve" --pubblica
   ```

   Lo script legge la versione da `pubspec.yaml`, scrive `build/dist/versione.json` e lo carica con `gh` in `BashBBQ/bashbbq.github.io` (`duckysaving/versione.json`, servito da https://bashbbq.github.io/duckysaving/versione.json). Senza `--pubblica` scrive solo il file. `pagina` è di norma la release pubblica `duckysaving-v<versione>`; `--pagina URL` la cambia.

6. **Allineare il repository pubblico** `BashBBQ/duckysaving` (solo a ogni release): `git fetch --tags` (il tag del passo 3 esiste solo su GitHub) e poi `tool/allinea_pubblico.sh v<versione>` (cerca nome ed email del proprietario con l'espressione in `~/.duckysaving-firma/dati_personali.txt`, fuori dal repository; senza quel file si ferma) crea in `../duckysaving-pubblico` un commit anonimo da controllare con `git show`; solo dopo, e solo se si decide di pubblicarlo, rieseguire con `--push`.

## Formato di `versione.json`

```json
{
  "versione": "0.1.3",
  "pagina": "https://github.com/BashBBQ/bashbbq.github.io/releases/tag/duckysaving-v0.1.3",
  "note": "Novità in breve"
}
```

Le app con una versione più vecchia mostrano «È disponibile la versione 0.1.3» con «Scarica» (apre `pagina`) e «Più tardi». Il file e la release pubblica sono visibili a tutti: niente dati personali né segreti.
