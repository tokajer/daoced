#!/usr/bin/env bash
# Baut dist/DAoCED-x86_64.AppImage.
# Das AppDir wird dabei komplett neu aus packaging/ + den Programmdaten im
# Repo-Wurzelverzeichnis zusammengesetzt; nichts darin ist handgepflegt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"
APPDIR="${ROOT}/packaging/AppDir"
PAYLOAD="${APPDIR}/usr/share/daoced"
OUT="${ROOT}/dist/DAoCED-x86_64.AppImage"

[ -d "${DL}/jre-linux" ]            || { echo "FEHLER: JRE fehlt, erst build/fetch-deps.sh laufen lassen" >&2; exit 1; }
[ -x "${DL}/appimagetool.AppImage" ] || { echo "FEHLER: appimagetool fehlt, erst build/fetch-deps.sh laufen lassen" >&2; exit 1; }

echo "AppImage bauen"

# Gepatchte JAR erzeugen (prueft auch die Pruefsumme des Originals).
"${ROOT}/build/patch-jar.sh" >/dev/null
echo "  JAR gepatcht"

rm -rf "${APPDIR}"
mkdir -p "${PAYLOAD}" "${APPDIR}/usr/lib"

# --- AppDir-Grundgeruest ----------------------------------------------------
install -m 755 "${ROOT}/packaging/AppRun"         "${APPDIR}/AppRun"
install -m 644 "${ROOT}/packaging/daoced.desktop" "${APPDIR}/daoced.desktop"
install -m 644 "${ROOT}/packaging/daoced.png"     "${APPDIR}/daoced.png"
ln -sf daoced.png "${APPDIR}/.DirIcon"

# --- Java-Runtime -----------------------------------------------------------
cp -a "${DL}/jre-linux" "${APPDIR}/usr/lib/jre"
echo "  JRE eingebettet ($(grep -o 'Temurin-[0-9.+]*' "${APPDIR}/usr/lib/jre/release" || echo unbekannt))"

# --- Programmdaten ----------------------------------------------------------
# Bewusst OHNE ui/: ein mitgeliefertes ui/ wuerde die App als DAoC-Installation
# missdeuten und ihre Datei-Dialoge in leere Attrappen-Pfade schicken.
install -m 644 "${ROOT}/build/out/daoced-patched.jar" "${PAYLOAD}/daoced.jar"
install -m 644 "${ROOT}/bounds.dat"                   "${PAYLOAD}/bounds.dat"
install -m 644 "${ROOT}/packaging/daoced.png"         "${PAYLOAD}/appicon.png"
cp -r "${ROOT}/data" "${ROOT}/help" "${ROOT}/icons" "${ROOT}/images" "${PAYLOAD}/"
echo "  Programmdaten kopiert"

# --- Packen -----------------------------------------------------------------
mkdir -p "${ROOT}/dist"
rm -f "${OUT}"

# appimagetool braucht FUSE. Wo keins da ist (CI-Container), entpackt es sich
# stattdessen selbst.
if [ ! -r /dev/fuse ]; then
    export APPIMAGE_EXTRACT_AND_RUN=1
fi

ARCH=x86_64 "${DL}/appimagetool.AppImage" "${APPDIR}" "${OUT}"

echo "  fertig: ${OUT} ($(du -h "${OUT}" | cut -f1))"
