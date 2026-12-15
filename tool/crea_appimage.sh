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
  TOOL=/tmp/appimagetool-x86_64.AppImage
  [ -x "$TOOL" ] || {
    curl -fsSL -o "$TOOL" \
      https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
    chmod +x "$TOOL"
  }
fi

FILE="$USCITA/DuckySaving-$V-x86_64.AppImage"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$TOOL" "$APPDIR" "$FILE"
echo "Creato $FILE"
