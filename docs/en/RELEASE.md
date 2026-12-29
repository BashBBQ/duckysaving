# Release

[Versione italiana](../RELEASE.md)

Release notes must already include Windows (`windows-x64` zip): publish releases with all three files, do not add them later.

**Automatic (currently suspended: Actions is stopped because the minutes quota is used up, use the manual steps below):** the `Release` workflow (`.github/workflows/release.yml`) first runs `tool/verifica.sh`, then builds and publishes by itself on every `vX.Y.Z` tag (the tag must match `version:` in `pubspec.yaml`). After bumping the version and merging into `main`: `git tag vX.Y.Z && git push origin vX.Y.Z`. The release only starts if Linux, Android and Windows all succeed. It produces `duckysaving-X.Y.Z-linux-x64.tar.gz` (without the `bundle` folder), `DuckySaving-X.Y.Z-x86_64.AppImage`, `duckysaving-X.Y.Z.apk` (signed, checked with `apksigner`, rejected if debug-signed) and `duckysaving-X.Y.Z-windows-x64.zip`. The `vX.Y.Z` release in the code repository uses `GITHUB_TOKEN`; the notes come from `docs/NOTE_RELEASE.md`, to be written before the tag (the release fails if the file is missing, empty or does not name the exact version `X.Y.Z`, so the previous notes cannot go out); `versione.json` (step 5) uses the same text in short. Manual runs or PRs that touch the workflow: build and upload artifacts only, no release. It does not touch `versione.json` (step 5, by hand).

Repository secrets (Settings → Secrets → Actions) the workflow expects:

- `ANDROID_KEYSTORE_BASE64` (keystore in base64: `base64 -w0 release.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`: without them the APK is a test one only (`PROVA-NON-FIRMATO-…`, artifact, never in the release) and the release job fails.
- `PUBBLICA_TOKEN`: token with write access to the contents of `BashBBQ/bashbbq.github.io`. Without it, the public release (step 4) stays manual.

AppImage: `tool/crea_appimage.sh <version>` after `flutter build linux --release` (also locally; downloads `appimagetool` if missing). It contains the bundle in `usr/bin`, the icon `assets/icona/icona.png` and the menu entry `tool/linux/duckysaving.desktop` (Office/Finance). It uses the system GTK libraries, like the tar.gz. If the menu entry does not appear, `Integrate and run` (AppImageLauncher) or `chmod +x` and double click.

Manual steps to publish a new version (rules in `DECISIONS.md`, entries 30 and 36). The code repository is private: the files to download must also go in a release of the public repository `BashBBQ/bashbbq.github.io`, which is the page opened by «Download».

1. Bump `version:` in `pubspec.yaml` (e.g. `0.1.3+4`) and the current version in the README (twice: English and Italian), with clean `flutter analyze` and `flutter test`.
2. Build: signed APK and Linux bundle on Linux, Windows zip on the Windows PC (`duckysaving-<version>-windows-x64.zip`, with `sqlite3mc.dll`). On Windows: `flutter clean`, `flutter pub get`, `flutter build windows --release`, then zip the content of `build\windows\x64\runner\Release`. Without `flutter clean` old files remain (`sqlite3.dll`, `native_assets.json`), which are not needed.
   Linux package: the archive must contain the files **directly** in `duckysaving-<version>/` (without the `bundle` folder). From the freshly built bundle:

   ```
   V=0.1.14
   rm -rf /tmp/pacchetto && mkdir -p /tmp/pacchetto/duckysaving-$V
   cp -a build/linux/x64/release/bundle/. /tmp/pacchetto/duckysaving-$V/
   tar -czf duckysaving-$V-linux-x64.tar.gz -C /tmp/pacchetto duckysaving-$V
   tar -tzf duckysaving-$V-linux-x64.tar.gz | head -3
   ```

   The final check must show `duckysaving-$V/duckysaving` and `duckysaving-$V/lib/…`, never `bundle`. Do not use `cp -r bundle duckysaving-$V` if the destination already exists: it creates `duckysaving-$V/bundle`.

   The APK needs `android/key.properties`: without it the release build fails (`-P accettaFirmaDebug=true` only for tests, never to publish). **Before uploading it**, check the signature:

   ```
   ~/Android/Sdk/build-tools/<version>/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```

   The certificate must be that of the release keystore, not `CN=Android Debug`.

3. Release in the code repository: tag `v<version>` and files uploaded.

   ```
   gh release create v0.1.3 --repo BashBBQ/duckysaving-dev --title "DuckySaving 0.1.3" --notes "What's new" <files…>
   ```

4. Public release for downloads, with the same files, tag `duckysaving-v<version>`:

   ```
   gh release create duckysaving-v0.1.3 --repo BashBBQ/bashbbq.github.io --title "DuckySaving 0.1.3" --notes "What's new" <files…>
   ```

   To add a file later (e.g. the Windows zip): `gh release upload duckysaving-v0.1.3 <file> --repo BashBBQ/bashbbq.github.io`.

5. **Notify the installed apps**, only after the public release exists:

   ```
   dart run tool/versione_json.dart --note "What's new" --pubblica
   ```

   The script reads the version from `pubspec.yaml`, writes `build/dist/versione.json` and uploads it with `gh` to `BashBBQ/bashbbq.github.io` (`duckysaving/versione.json`, served from https://bashbbq.github.io/duckysaving/versione.json). Without `--pubblica` it only writes the file. `pagina` is normally the public release `duckysaving-v<version>`; `--pagina URL` changes it.

6. **Align the public repository** `BashBBQ/duckysaving` (only at each release): `git fetch --tags` (the step 3 tag exists only on GitHub) and then `tool/allinea_pubblico.sh v<version>` (it looks for the owner's name and email with the expression in `~/.duckysaving-firma/dati_personali.txt`, outside the repository; it stops without that file) creates an anonymous commit in `../duckysaving-pubblico` to check with `git show`; only afterwards, and only if you decide to publish it, run it again with `--push`.

## `versione.json` format

```json
{
  "versione": "0.1.3",
  "pagina": "https://github.com/BashBBQ/bashbbq.github.io/releases/tag/duckysaving-v0.1.3",
  "note": "What's new"
}
```

Apps with an older version show «Version 0.1.3 is available» with «Download» (opens `pagina`) and «Later». The file and the public release are visible to everyone: no personal data or secrets.
