#!/usr/bin/env bash
# Allinea il repository pubblico a una versione del repository di sviluppo:
# copia pulita (solo file tracciati, senza cronologia di sviluppo), esclude i
# file di lavoro, controlla che non restino dati reali e crea UN commit con
# autore anonimo. Da usare a ogni release.
#
#   tool/allinea_pubblico.sh [--push] [riferimento] [cartella-pubblica]
#
# riferimento: tag o ramo da copiare (default HEAD)
# cartella-pubblica: copia locale del repository pubblico (default
#   ../duckysaving-pubblico; se non esiste il comando si ferma)
# Senza --push il commit resta solo in locale, da controllare con git show.
set -euo pipefail

PUSH=0
if [ "${1:-}" = "--push" ]; then PUSH=1; shift; fi
RIF="${1:-HEAD}"
RADICE="$(git rev-parse --show-toplevel)"
PUB="${2:-$RADICE/../duckysaving-pubblico}"
AUTORE_NOME="BashBBQ"
AUTORE_EMAIL="22048202+BashBBQ@users.noreply.github.com"

[ -d "$PUB/.git" ] || { echo "Manca la copia locale del repository pubblico: $PUB" >&2; exit 1; }
[ -z "$(git -C "$PUB" status --porcelain)" ] || { echo "La copia pubblica ha modifiche non salvate." >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Esporta i file tracciati del riferimento.
git -C "$RADICE" archive "$RIF" | tar -x -C "$TMP"

# 2. Toglie i file esclusi.
while IFS= read -r riga; do
  riga="$(printf '%s' "$riga" | tr -d '[:cntrl:]')"
  case "$riga" in ''|'#'*) continue;; esac
  rm -rf "${TMP:?}/${riga%/}"
done < "$RADICE/tool/esclusi_pubblico.txt"

# 3. Toglie dal README le righe che rimandano a file esclusi.
for LEGGIMI in "$TMP/README.md" "$TMP/README.en.md"; do
  [ -f "$LEGGIMI" ] || continue
  grep -vE 'STATO\.md|CLAUDE\.md|LOG\.md|AUDIT\.md|PIANO_DATE|IDEE\.md' "$LEGGIMI" > "$TMP/README.tmp"
  mv "$TMP/README.tmp" "$LEGGIMI"
done

# 4. Controlli: se trova qualcosa, si ferma senza toccare il repository pubblico.
PROBLEMI=0
segnala() { echo "ATTENZIONE: $1" >&2; PROBLEMI=1; }
cerca() { # descrizione, regex esteso, [opzioni grep]
  local d="$1" re="$2"; shift 2
  local trovati
  trovati="$(grep -rIlE "$@" -e "$re" "$TMP" --exclude=pubspec.lock --exclude=LICENSE --exclude=LICENZE_DIPENDENZE.md --exclude=allinea_pubblico.sh --exclude=esclusi_pubblico.txt 2>/dev/null || true)"
  [ -z "$trovati" ] || segnala "$d: $(echo "$trovati" | sed "s|$TMP/||" | tr '\n' ' ')"
}
cerca "token o chiavi" '(sl\.[A-Za-z0-9_-]{30,}|ghp_[A-Za-z0-9]{20,}|github_pat_|api[_-]?key[[:space:]]*[:=][[:space:]]*.[A-Za-z0-9]{16,})'
cerca "IBAN reali (ammessi solo IT00… e quello di esempio IT60X0542811101000000123456)" 'IT(0[1-9]|[1-9][0-9])[A-Z][0-9]{10}[0-9A-Z]{12}' --exclude=enable_banking_test.dart
cerca "email personali" '[A-Za-z0-9._%+-]+@(gmail|outlook|hotmail|yahoo|libero|icloud)\.[a-z]+' -i --exclude=THIRD_PARTY_LICENSES
cerca "riferimenti a Claude o Anthropic" '(claude|anthropic)' -i
# Il nome e l'email del proprietario non stanno nel repository: l'espressione
# regolare è in un file locale (una riga, estesa, senza distinzione di maiuscole).
DATI="${DATI_PERSONALI:-$HOME/.duckysaving-firma/dati_personali.txt}"
if [ -s "$DATI" ]; then
  cerca "nome o email del proprietario" "$(head -n1 "$DATI")" -i
else
  segnala "manca il file con nome ed email da cercare ($DATI): crearlo prima di pubblicare"
fi
# UUID: ammessi solo quelli fittizi dei test
UUID="$(grep -rIhoiE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "$TMP" --exclude=pubspec.lock --exclude=runner.exe.manifest 2>/dev/null | sort -u | grep -vE '^(11111111-1111-4111-8111-111111111111|00000000-0000-4000-8000-000000000000|0f8fad5b-d9cb-469f-a165-70867728950e)$' || true)"
[ -z "$UUID" ] || segnala "UUID da controllare (possibile Application ID): $UUID"
SENSIBILI="$(cd "$TMP" && find . \( -name '*.jks' -o -name '*.keystore' -o -name '*.pem' -o -name 'key.properties' -o -name '.env' -o -name '*.db' -o -name '*.sqlite' \) -print)"
[ -z "$SENSIBILI" ] || segnala "file sensibili: $SENSIBILI"
[ "$PROBLEMI" -eq 0 ] || { echo "Nessuna modifica fatta al repository pubblico." >&2; exit 2; }

# 5. Sostituisce il contenuto della copia pubblica (cronologia pubblica a parte).
find "$PUB" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -a "$TMP"/. "$PUB"/

VERSIONE="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$PUB/pubspec.yaml")"
git -C "$PUB" add -A
if git -C "$PUB" diff --cached --quiet; then echo "Nessuna differenza: nulla da fare."; exit 0; fi
git -C "$PUB" -c user.name="$AUTORE_NOME" -c user.email="$AUTORE_EMAIL" \
  commit -q --author="$AUTORE_NOME <$AUTORE_EMAIL>" -m "Versione $VERSIONE"
echo "Creato il commit «Versione $VERSIONE» in $PUB"
if [ "$PUSH" -eq 1 ]; then
  git -C "$PUB" push origin HEAD
else
  echo "Controlla con: git -C \"$PUB\" show --stat   (poi rilancia con --push o fai git push)"
fi
