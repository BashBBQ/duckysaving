#!/usr/bin/env bash
# Hook git facoltativo: prima di ogni push lancia le verifiche locali.
# Si attiva a mano (docs/SETUP.md): ln -s ../../tool/hook-pre-push.sh .git/hooks/pre-push
set -e
cd "$(git rev-parse --show-toplevel)"
exec tool/verifica.sh
