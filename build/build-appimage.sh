#!/usr/bin/env bash
# Builds dist/DAoCED-x86_64.AppImage.
# The AppDir is assembled from scratch out of packaging/ plus the program data
# in the repository root; nothing in it is hand-maintained.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"
APPDIR="${ROOT}/packaging/AppDir"
PAYLOAD="${APPDIR}/usr/share/daoced"
OUT="${ROOT}/dist/DAoCED-x86_64.AppImage"

[ -d "${DL}/jre-linux" ]            || { echo "ERROR: JRE missing, run build/fetch-deps.sh first" >&2; exit 1; }
[ -x "${DL}/appimagetool.AppImage" ] || { echo "ERROR: appimagetool missing, run build/fetch-deps.sh first" >&2; exit 1; }

echo "Building AppImage"

# Produce the patched JAR (also verifies the checksum of the original).
"${ROOT}/build/patch-jar.sh" >/dev/null
echo "  JAR patched"

rm -rf "${APPDIR}"
mkdir -p "${PAYLOAD}" "${APPDIR}/usr/lib"

# --- AppDir skeleton --------------------------------------------------------
install -m 755 "${ROOT}/packaging/AppRun"         "${APPDIR}/AppRun"
install -m 644 "${ROOT}/packaging/daoced.desktop" "${APPDIR}/daoced.desktop"
install -m 644 "${ROOT}/packaging/daoced.png"     "${APPDIR}/daoced.png"
ln -sf daoced.png "${APPDIR}/.DirIcon"

# --- Java runtime -----------------------------------------------------------
cp -a "${DL}/jre-linux" "${APPDIR}/usr/lib/jre"
echo "  JRE embedded ($(grep -o 'Temurin-[0-9.+]*' "${APPDIR}/usr/lib/jre/release" || echo unknown))"

# --- Program data -----------------------------------------------------------
# Deliberately WITHOUT ui/: a bundled ui/ would make the app mistake it for a
# DAoC installation and send its file dialogs into empty dummy paths.
install -m 644 "${ROOT}/build/out/daoced-patched.jar" "${PAYLOAD}/daoced.jar"
install -m 644 "${ROOT}/bounds.dat"                   "${PAYLOAD}/bounds.dat"
install -m 644 "${ROOT}/packaging/daoced.png"         "${PAYLOAD}/appicon.png"
cp -r "${ROOT}/data" "${ROOT}/help" "${ROOT}/icons" "${ROOT}/images" "${PAYLOAD}/"
echo "  program data copied"

# --- Packing ----------------------------------------------------------------
mkdir -p "${ROOT}/dist"
rm -f "${OUT}"

# appimagetool needs FUSE. Where there is none (CI containers), it extracts
# itself instead.
if [ ! -r /dev/fuse ]; then
    export APPIMAGE_EXTRACT_AND_RUN=1
fi

ARCH=x86_64 "${DL}/appimagetool.AppImage" "${APPDIR}" "${OUT}"

echo "  done: ${OUT} ($(du -h "${OUT}" | cut -f1))"
