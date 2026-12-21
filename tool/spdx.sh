#!/usr/bin/env bash
# Aggiunge «// SPDX-License-Identifier: GPL-3.0-or-later» in cima ai file .dart
# (lib, test, tool; esclusi i file generati *.g.dart e quelli ignorati da git,
# come lib/l10n/app_localizations*.dart di flutter gen-l10n). Idempotente.
# Con --controlla non scrive: elenca i file senza la riga ed esce con 1.
cd "$(dirname "$0")/.."
RIGA='// SPDX-License-Identifier: GPL-3.0-or-later'
mancanti=0
while IFS= read -r f; do
  [ "$(head -n1 "$f")" = "$RIGA" ] && continue
  if [ "$1" = "--controlla" ]; then echo "Senza SPDX: $f"; mancanti=1
  else { echo "$RIGA"; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"; fi
done < <(git ls-files --cached --others --exclude-standard -- \
  'lib/*.dart' 'test/*.dart' 'tool/*.dart' | grep -v '\.g\.dart$' | sort)
exit $mancanti
