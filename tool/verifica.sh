#!/usr/bin/env bash
# Verifiche locali da eseguire prima di ogni merge.
set -e
cd "$(dirname "$0")/.."
if ! command -v flutter >/dev/null; then
  export PATH="$HOME/development/flutter/bin:$PATH"
fi
tool/spdx.sh --controlla
dart format --output=none --set-exit-if-changed lib test
# pub get rigenera anche app_localizations*.dart (generati, ignorati da git).
flutter pub get
flutter analyze
flutter test
