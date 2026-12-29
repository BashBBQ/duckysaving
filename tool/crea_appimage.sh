#!/usr/bin/env bash
# Crea DuckySaving-<versione>-x86_64.AppImage dal bundle Linux di Flutter.
# Uso: tool/crea_appimage.sh <versione> [cartella-bundle] [cartella-uscita]
# Predefiniti: bundle in build/linux/x64/release/bundle, uscita nella cartella corrente.
# Serve appimagetool (nel PATH o scaricato in /tmp); senza FUSE usa l'estrazione.
set -euo pipefail

V="${1:?versione mancante (es. 0.1.14)}"
RADICE="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE="$(cd "${2:-$RADICE/build/linux/x64/release/bundle}" && pwd)"
USCITA="$(mkdir -p "${3:-.}" && cd "${3:-.}" && pwd)"
LAVORO="$(mktemp -d)"
trap 'rm -rf "$LAVORO"' EXIT

APPDIR="$LAVORO/DuckySaving.AppDir"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/share/icons/hicolor/256x256/apps" \
  "$APPDIR/usr/share/applications"

# Il programma cerca lib/ e data/ accanto all'eseguibile: tutto il bundle in usr/bin.
cp -a "$BUNDLE/." "$APPDIR/usr/bin/"
cp "$RADICE/assets/icona/icona.png" "$APPDIR/duckysaving.png"
cp "$RADICE/assets/icona/icona.png" \
  "$APPDIR/usr/share/icons/hicolor/256x256/apps/duckysaving.png"
cp "$RADICE/tool/linux/duckysaving.desktop" "$APPDIR/duckysaving.desktop"
cp "$RADICE/tool/linux/duckysaving.desktop" "$APPDIR/usr/share/applications/"

cat > "$APPDIR/AppRun" <<'RUN'
#!/bin/sh
QUI="$(dirname "$(readlink -f "$0")")"
exec "$QUI/usr/bin/duckysaving" "$@"
RUN
chmod +x "$APPDIR/AppRun"

TOOL="$(command -v appimagetool || true)"
if [ -z "$TOOL" ]; then
  # Versione fissata e controllata (SHA-256 della release 1.9.1): per
  # aggiornarla, cambiare versione e hash insieme.
  VERSIONE_TOOL=1.9.1
  SHA_TOOL=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
  TOOL="/tmp/appimagetool-$VERSIONE_TOOL-x86_64.AppImage"
  if ! { [ -x "$TOOL" ] && echo "$SHA_TOOL  $TOOL" | sha256sum -c --status; }; then
    curl -fsSL -o "$TOOL" \
      "https://github.com/AppImage/appimagetool/releases/download/$VERSIONE_TOOL/appimagetool-x86_64.AppImage"
    echo "$SHA_TOOL  $TOOL" | sha256sum -c --status || {
      rm -f "$TOOL"
      echo "appimagetool: SHA-256 diverso dall'atteso, scaricamento scartato" >&2
      exit 1
    }
    chmod +x "$TOOL"
  fi
fi

FILE="$USCITA/DuckySaving-$V-x86_64.AppImage"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$TOOL" "$APPDIR" "$FILE"
echo "Creato $FILE"
