#!/usr/bin/env bash
# Builds dist/DAoCED-Windows-x64.zip (portable folder with its own JRE).
# Runs on Linux -- Launch4j produces the EXE platform-independently.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"
WINDIR="${ROOT}/packaging/DAoCED-Windows"
OUT="${ROOT}/dist/DAoCED-Windows-x64.zip"

[ -d "${DL}/jre-windows" ] || { echo "ERROR: Windows JRE missing, run build/fetch-deps.sh first" >&2; exit 1; }
[ -f "${DL}/launch4j/launch4j.jar" ] || { echo "ERROR: Launch4j missing, run build/fetch-deps.sh first" >&2; exit 1; }
command -v java >/dev/null || { echo "ERROR: java is required to run Launch4j" >&2; exit 1; }
command -v zip  >/dev/null || { echo "ERROR: zip is required" >&2; exit 1; }

echo "Building Windows package"

"${ROOT}/build/patch-jar.sh" >/dev/null
echo "  JAR patched"

rm -rf "${WINDIR}"
mkdir -p "${WINDIR}"

# --- Program data -----------------------------------------------------------
# Without ui/ here as well -- see the comment in build-appimage.sh.
install -m 644 "${ROOT}/build/out/daoced-patched.jar" "${WINDIR}/daoced.jar"
install -m 644 "${ROOT}/bounds.dat"                   "${WINDIR}/bounds.dat"
install -m 644 "${ROOT}/packaging/daoced.ico"         "${WINDIR}/daoced.ico"
install -m 644 "${ROOT}/packaging/DAoCED.bat"         "${WINDIR}/DAoCED.bat"
install -m 644 "${ROOT}/packaging/README.txt"         "${WINDIR}/README.txt"
cp -r "${ROOT}/data" "${ROOT}/help" "${ROOT}/icons" "${ROOT}/images" "${WINDIR}/"
echo "  program data copied"

# --- Java runtime -----------------------------------------------------------
cp -a "${DL}/jre-windows" "${WINDIR}/jre"
echo "  JRE embedded ($(grep -o 'Temurin-[0-9.+]*' "${WINDIR}/jre/release" || echo unknown))"

# --- EXE via Launch4j -------------------------------------------------------
# Launch4j needs absolute paths in its configuration, hence the template.
CFG="$(mktemp --suffix=.xml)"
trap 'rm -f "${CFG}"' EXIT
sed -e "s#@OUTFILE@#${WINDIR}/DAoCED.exe#" \
    -e "s#@ICON@#${WINDIR}/daoced.ico#" \
    "${ROOT}/packaging/launch4j-daoced.xml.in" > "${CFG}"
java -jar "${DL}/launch4j/launch4j.jar" "${CFG}"
[ -f "${WINDIR}/DAoCED.exe" ] || { echo "ERROR: Launch4j did not produce an EXE" >&2; exit 1; }
echo "  DAoCED.exe created"

# --- Packing ----------------------------------------------------------------
mkdir -p "${ROOT}/dist"
rm -f "${OUT}"
( cd "${ROOT}/packaging" && zip -qr "${OUT}" DAoCED-Windows )

echo "  done: ${OUT} ($(du -h "${OUT}" | cut -f1))"
