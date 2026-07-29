#!/usr/bin/env bash
# Erzeugt aus dem unveraenderten daoced.jar eine Linux-taugliche Fassung.
#
# Hintergrund: Die App von 2011 ist reines Windows und benutzt an sieben
# Stellen einen Backslash als Pfadtrenner. Unter Linux ist "\" kein Trenner,
# sondern ein normales Zeichen im Dateinamen -- entsprechend schlagen dort
# Pfadpruefungen fehl (z.B. "Hintergrundbild muss einen korrekten Dateinamen
# beinhalten", weil images\background.jpg nicht gefunden wird).
#
# Der Patch ist minimal: sieben einzelne Bytes 0x5C ("\") werden zu 0x2F ("/").
# Forward-Slashes funktionieren unter Windows genauso, die JAR bleibt also
# plattformuebergreifend brauchbar. Ausserdem wird die verwaiste JAR-Signatur
# entfernt, sonst verweigert die JVM die geaenderten Klassen.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_JAR="${1:-${ROOT}/daoced.jar}"
OUT_JAR="${2:-${ROOT}/build/out/daoced-patched.jar}"

# Bekannte Pruefsumme des Originals (daoced.jar v1.80, 16.12.2011).
EXPECTED_SHA256="427550bd243b3d0f879842bcddb17f16e789c32ce586e234b6a4e2c0b313837b"

# Zu patchende Stellen: <Klassendatei>:<Byte-Offset ab 0>
# Die Offsets zeigen jeweils auf ein "\" in einem Konstanten-Pool-Eintrag.
PATCHES=(
    "daoc/editor/model/Settings.class:989"             # "ui\"            -> "ui/"
    "daoc/editor/model/Settings.class:2177"            # "images\bg.jpg"  -> "images/..."
    "daoc/editor/ui/actions/LoadProjectAction.class:2277"
    "daoc/editor/ui/actions/SaveAsAction.class:1527"
    "daoc/editor/ui/dialogs/CreateProject.class:2499"  # "\custom"        -> "/custom"
    "daoc/editor/ui/dialogs/CreateProject.class:2593"
    "daoc/editor/ui/editors/FileEditor.class:2001"     # endsWith("\")   -> endsWith("/")
)

log() { printf '  %s\n' "$*"; }
die() { printf 'FEHLER: %s\n' "$*" >&2; exit 1; }

[ -f "${SRC_JAR}" ] || die "Original-JAR nicht gefunden: ${SRC_JAR}"
command -v unzip >/dev/null || die "unzip wird benoetigt"
command -v zip   >/dev/null || die "zip wird benoetigt"

echo "JAR patchen: ${SRC_JAR}"

actual_sha="$(sha256sum "${SRC_JAR}" | cut -d' ' -f1)"
if [ "${actual_sha}" != "${EXPECTED_SHA256}" ]; then
    die "Unerwartete Pruefsumme.
       erwartet: ${EXPECTED_SHA256}
       gefunden: ${actual_sha}
       Die Byte-Offsets unten gelten nur fuer daoced.jar v1.80 (16.12.2011)."
fi
log "Pruefsumme des Originals stimmt"

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

unzip -qo "${SRC_JAR}" -d "${WORK}/jar"

# --- 1. Backslashes zu Forward-Slashes -------------------------------------
for entry in "${PATCHES[@]}"; do
    file="${WORK}/jar/${entry%:*}"
    offset="${entry##*:}"
    [ -f "${file}" ] || die "Klasse fehlt im JAR: ${entry%:*}"

    # Vor dem Schreiben pruefen, dass dort wirklich ein "\" steht.
    current="$(dd if="${file}" bs=1 skip="${offset}" count=1 2>/dev/null | od -An -tx1 | tr -d ' \n')"
    [ "${current}" = "5c" ] || die "An ${entry} steht 0x${current} statt 0x5c (Backslash)."

    # Zeitstempel merken: dd wuerde ihn auf "jetzt" setzen, was spaeter als
    # abweichender DOS-Zeitstempel im ZIP landet und den Build unreproduzierbar
    # macht.
    stamp="$(stat -c %y "${file}")"
    printf '/' | dd of="${file}" bs=1 seek="${offset}" count=1 conv=notrunc status=none
    touch -d "${stamp}" "${file}"
done
log "${#PATCHES[@]} Bytes 0x5c -> 0x2f ersetzt"

# --- 2. JAR-Signatur entfernen ---------------------------------------------
# Die Signatur deckt die alten Klassen-Digests ab. Bleibt sie drin, bricht die
# JVM mit SecurityException ab. Das Manifest wird auf das Noetige reduziert.
rm -f "${WORK}/jar/META-INF/"*.RSA "${WORK}/jar/META-INF/"*.DSA "${WORK}/jar/META-INF/"*.SF
# Zeilenenden CRLF und abschliessende Leerzeile -- so schreibt es die JAR-Spec
# vor, und so stand es auch im Original.
printf 'Manifest-Version: 1.0\r\nClass-Path: .\r\nMain-Class: daoc.editor.Main\r\n\r\n' \
    > "${WORK}/jar/META-INF/MANIFEST.MF"
# Zeitstempel vom Original uebernehmen, sonst ist die erzeugte JAR bei jedem
# Lauf ein anderes Byte-Muster (stoert Pruefsummen in Releases).
touch -r "${SRC_JAR}" "${WORK}/jar/META-INF/MANIFEST.MF"
log "Signatur entfernt, Manifest neu geschrieben"

# --- 3. Neu packen ----------------------------------------------------------
# Reproduzierbar packen, damit zwei Laeufe dieselbe Pruefsumme ergeben:
#  * Verzeichniseintraege bekommen beim Entpacken die aktuelle Uhrzeit. Im ZIP
#    landet die mit 2-Sekunden-Aufloesung -- ohne Normierung unterscheiden sich
#    sonst zwei Builds. Dateien behalten ihre Original-Zeitstempel von 2011.
#  * Die Eintragsreihenfolge kommt sonst aus readdir(); sortiert ist sie fest.
find "${WORK}/jar" -type d -exec touch -r "${SRC_JAR}" {} +

mkdir -p "$(dirname "${OUT_JAR}")"
rm -f "${OUT_JAR}"
( cd "${WORK}/jar" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort | zip -qX -@ "${OUT_JAR}" )

log "geschrieben: ${OUT_JAR} (sha256 $(sha256sum "${OUT_JAR}" | cut -c1-16)...)"
