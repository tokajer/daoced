#!/usr/bin/env bash
# Laedt die Bau-Werkzeuge nach packaging/downloads/ (nicht im Repo, ~440 MB).
# Ueberspringt, was schon da ist -- mehrfaches Aufrufen ist unschaedlich.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"

# Eclipse Temurin 21 (LTS). Die API liefert immer das aktuelle GA-Release,
# damit Sicherheitsupdates ohne Anpassung hier ankommen.
JRE_LINUX_URL="https://api.adoptium.net/v3/binary/latest/21/ga/linux/x64/jre/hotspot/normal/eclipse"
JRE_WINDOWS_URL="https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jre/hotspot/normal/eclipse"
APPIMAGETOOL_URL="https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
LAUNCH4J_URL="https://sourceforge.net/projects/launch4j/files/launch4j-3/3.50/launch4j-3.50-linux-x64.tgz/download"

mkdir -p "${DL}"

fetch() {
    local url="$1" out="$2"
    if [ -s "${DL}/${out}" ]; then
        echo "  vorhanden: ${out}"
        return 0
    fi
    echo "  lade: ${out}"
    curl -fsSL --retry 3 --retry-delay 5 -o "${DL}/${out}.part" "${url}"
    mv "${DL}/${out}.part" "${DL}/${out}"
}

echo "Bau-Werkzeuge holen nach ${DL}"
fetch "${JRE_LINUX_URL}"    "jre-linux.tar.gz"
fetch "${JRE_WINDOWS_URL}"  "jre-windows.zip"
fetch "${APPIMAGETOOL_URL}" "appimagetool.AppImage"
fetch "${LAUNCH4J_URL}"     "launch4j.tgz"

chmod +x "${DL}/appimagetool.AppImage"

# Entpacken, wo die Bau-Skripte es erwarten.
if [ ! -d "${DL}/jre-linux" ]; then
    echo "  entpacke: jre-linux"
    mkdir -p "${DL}/jre-linux"
    tar -xzf "${DL}/jre-linux.tar.gz" -C "${DL}/jre-linux" --strip-components=1
fi

if [ ! -d "${DL}/jre-windows" ]; then
    echo "  entpacke: jre-windows"
    tmp="$(mktemp -d)"
    unzip -qo "${DL}/jre-windows.zip" -d "${tmp}"
    # Das ZIP enthaelt genau einen Ordner jdk-21.x.x-jre/
    mv "${tmp}"/*/ "${DL}/jre-windows"
    rm -rf "${tmp}"
fi

if [ ! -d "${DL}/launch4j" ]; then
    echo "  entpacke: launch4j"
    tar -xzf "${DL}/launch4j.tgz" -C "${DL}"
fi

echo "fertig."
