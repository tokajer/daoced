#!/usr/bin/env bash
# Baut dist/DAoCED-Windows-x64.zip (portabler Ordner mit eigener JRE).
# Laeuft unter Linux -- Launch4j erzeugt die EXE plattformunabhaengig.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"
WINDIR="${ROOT}/packaging/DAoCED-Windows"
OUT="${ROOT}/dist/DAoCED-Windows-x64.zip"

[ -d "${DL}/jre-windows" ] || { echo "FEHLER: Windows-JRE fehlt, erst build/fetch-deps.sh laufen lassen" >&2; exit 1; }
[ -f "${DL}/launch4j/launch4j.jar" ] || { echo "FEHLER: Launch4j fehlt, erst build/fetch-deps.sh laufen lassen" >&2; exit 1; }
command -v java >/dev/null || { echo "FEHLER: java wird zum Ausfuehren von Launch4j benoetigt" >&2; exit 1; }
command -v zip  >/dev/null || { echo "FEHLER: zip wird benoetigt" >&2; exit 1; }

echo "Windows-Paket bauen"

"${ROOT}/build/patch-jar.sh" >/dev/null
echo "  JAR gepatcht"

rm -rf "${WINDIR}"
mkdir -p "${WINDIR}"

# --- Programmdaten ----------------------------------------------------------
# Auch hier ohne ui/ -- siehe Kommentar in build-appimage.sh.
install -m 644 "${ROOT}/build/out/daoced-patched.jar" "${WINDIR}/daoced.jar"
install -m 644 "${ROOT}/bounds.dat"                   "${WINDIR}/bounds.dat"
install -m 644 "${ROOT}/packaging/daoced.ico"         "${WINDIR}/daoced.ico"
install -m 644 "${ROOT}/packaging/DAoCED.bat"         "${WINDIR}/DAoCED.bat"
install -m 644 "${ROOT}/packaging/LIESMICH.txt"       "${WINDIR}/LIESMICH.txt"
cp -r "${ROOT}/data" "${ROOT}/help" "${ROOT}/icons" "${ROOT}/images" "${WINDIR}/"
echo "  Programmdaten kopiert"

# --- Java-Runtime -----------------------------------------------------------
cp -a "${DL}/jre-windows" "${WINDIR}/jre"
echo "  JRE eingebettet ($(grep -o 'Temurin-[0-9.+]*' "${WINDIR}/jre/release" || echo unbekannt))"

# --- EXE ueber Launch4j -----------------------------------------------------
# Launch4j braucht absolute Pfade in der Konfiguration, deshalb das Template.
CFG="$(mktemp --suffix=.xml)"
trap 'rm -f "${CFG}"' EXIT
sed -e "s#@OUTFILE@#${WINDIR}/DAoCED.exe#" \
    -e "s#@ICON@#${WINDIR}/daoced.ico#" \
    "${ROOT}/packaging/launch4j-daoced.xml.in" > "${CFG}"
java -jar "${DL}/launch4j/launch4j.jar" "${CFG}"
[ -f "${WINDIR}/DAoCED.exe" ] || { echo "FEHLER: Launch4j hat keine EXE erzeugt" >&2; exit 1; }
echo "  DAoCED.exe erzeugt"

# --- Packen -----------------------------------------------------------------
mkdir -p "${ROOT}/dist"
rm -f "${OUT}"
( cd "${ROOT}/packaging" && zip -qr "${OUT}" DAoCED-Windows )

echo "  fertig: ${OUT} ($(du -h "${OUT}" | cut -f1))"
