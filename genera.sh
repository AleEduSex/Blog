#!/usr/bin/env bash
# Rigenera il sito pubblicato (site/) da sorgente/ e sezioni.py. Non si modifica mai site/ a mano.
set -euo pipefail
cd "$(dirname "$0")"
# Su Windows «python3» spesso è solo un rimando al Microsoft Store: in quel caso si usa «python».
PY=python3; "$PY" -c '' >/dev/null 2>&1 || PY=python
export PYTHONUTF8=1   # senza, Windows legge male le lettere accentate
"$PY" prototipi/NON-TOCCARE/generatore/anteprima.py site
echo "site/ rigenerato"
