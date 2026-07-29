#!/usr/bin/env bash
# Baut beide Pakete und legt die Anleitung dazu.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

"${ROOT}/build/fetch-deps.sh"
echo
"${ROOT}/build/build-appimage.sh"
echo
"${ROOT}/build/build-windows.sh"
echo

install -m 644 "${ROOT}/packaging/LIESMICH.md" "${ROOT}/dist/LIESMICH.md"

echo "Alles fertig:"
ls -lh "${ROOT}/dist"
