#!/usr/bin/env bash
# Builds both packages and drops the manual next to them.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

"${ROOT}/build/fetch-deps.sh"
echo
"${ROOT}/build/build-appimage.sh"
echo
"${ROOT}/build/build-windows.sh"
echo

install -m 644 "${ROOT}/packaging/README.md" "${ROOT}/dist/README.md"

echo "All done:"
ls -lh "${ROOT}/dist"
