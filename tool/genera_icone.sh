#!/usr/bin/env bash
# Rigenera le icone dell'app dai sorgenti SVG in assets/icona.
# Serve: rsvg-convert (librsvg) e magick (ImageMagick).
set -euo pipefail
cd "$(dirname "$0")/.."

svg=assets/icona/papera.svg
primo=assets/icona/papera-primo-piano.svg
res=android/app/src/main/res

# Linux: icona della finestra, inclusa come asset.
rsvg-convert -w 256 -h 256 "$svg" -o assets/icona/icona.png

# Android: icona classica (48 dp) e primo piano adattivo (108 dp).
for voce in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  cartella=${voce%%:*}
  fattore=${voce##*:}
  classica=$(awk "BEGIN{print int(48*$fattore)}")
  adattiva=$(awk "BEGIN{print int(108*$fattore)}")
  rsvg-convert -w "$classica" -h "$classica" "$svg" -o "$res/mipmap-$cartella/ic_launcher.png"
  rsvg-convert -w "$adattiva" -h "$adattiva" "$primo" -o "$res/mipmap-$cartella/ic_launcher_foreground.png"
done

# Windows: file .ico con più dimensioni.
tmp=$(mktemp -d)
for lato in 16 24 32 48 64 128 256; do
  rsvg-convert -w "$lato" -h "$lato" "$svg" -o "$tmp/$lato.png"
done
magick "$tmp"/16.png "$tmp"/24.png "$tmp"/32.png "$tmp"/48.png "$tmp"/64.png "$tmp"/128.png "$tmp"/256.png windows/runner/resources/app_icon.ico
rm -r "$tmp"
