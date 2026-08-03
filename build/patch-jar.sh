#!/usr/bin/env bash
# Turns the unmodified daoced.jar into a Linux-capable version.
#
# Background: the 2011 app is Windows-only and uses a backslash as the path
# separator in seven places. On Linux, "\" is not a separator but an ordinary
# character in a file name -- so path checks fail there (e.g. "Background image
# must contain a valid file name", because images\background.jpg is not found).
#
# The patch is minimal: seven single bytes 0x5C ("\") become 0x2F ("/").
# Forward slashes work just as well on Windows, so the JAR stays usable across
# platforms. In addition the orphaned JAR signature is removed, otherwise the
# JVM refuses the modified classes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_JAR="${1:-${ROOT}/daoced.jar}"
OUT_JAR="${2:-${ROOT}/build/out/daoced-patched.jar}"

# Known checksum of the original (daoced.jar v1.80, 2011-12-16).
EXPECTED_SHA256="427550bd243b3d0f879842bcddb17f16e789c32ce586e234b6a4e2c0b313837b"

# Places to patch: <class file>:<byte offset from 0>
# Each offset points at a "\" inside a constant pool entry.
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
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[ -f "${SRC_JAR}" ] || die "original JAR not found: ${SRC_JAR}"
command -v unzip >/dev/null || die "unzip is required"
command -v zip   >/dev/null || die "zip is required"

echo "Patching JAR: ${SRC_JAR}"

actual_sha="$(sha256sum "${SRC_JAR}" | cut -d' ' -f1)"
if [ "${actual_sha}" != "${EXPECTED_SHA256}" ]; then
    die "Unexpected checksum.
       expected: ${EXPECTED_SHA256}
       found:    ${actual_sha}
       The byte offsets below only apply to daoced.jar v1.80 (2011-12-16)."
fi
log "checksum of the original matches"

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

unzip -qo "${SRC_JAR}" -d "${WORK}/jar"

# --- 1. Backslashes to forward slashes -------------------------------------
for entry in "${PATCHES[@]}"; do
    file="${WORK}/jar/${entry%:*}"
    offset="${entry##*:}"
    [ -f "${file}" ] || die "class missing from the JAR: ${entry%:*}"

    # Before writing, check that there really is a "\" at that spot.
    current="$(dd if="${file}" bs=1 skip="${offset}" count=1 2>/dev/null | od -An -tx1 | tr -d ' \n')"
    [ "${current}" = "5c" ] || die "At ${entry} there is 0x${current} instead of 0x5c (backslash)."

    # Remember the timestamp: dd would set it to "now", which later ends up as a
    # differing DOS timestamp in the ZIP and makes the build unreproducible.
    stamp="$(stat -c %y "${file}")"
    printf '/' | dd of="${file}" bs=1 seek="${offset}" count=1 conv=notrunc status=none
    touch -d "${stamp}" "${file}"
done
log "${#PATCHES[@]} bytes 0x5c -> 0x2f replaced"

# --- 2. Remove the JAR signature -------------------------------------------
# The signature covers the old class digests. If it stays in, the JVM aborts
# with a SecurityException. The manifest is reduced to the essentials.
rm -f "${WORK}/jar/META-INF/"*.RSA "${WORK}/jar/META-INF/"*.DSA "${WORK}/jar/META-INF/"*.SF
# CRLF line endings and a trailing blank line -- that is what the JAR spec
# requires, and that is how it was in the original too.
printf 'Manifest-Version: 1.0\r\nClass-Path: .\r\nMain-Class: daoc.editor.Main\r\n\r\n' \
    > "${WORK}/jar/META-INF/MANIFEST.MF"
# Take the timestamp from the original, otherwise the generated JAR is a
# different byte pattern on every run (which upsets checksums in releases).
touch -r "${SRC_JAR}" "${WORK}/jar/META-INF/MANIFEST.MF"
log "signature removed, manifest rewritten"

# --- 3. Repack --------------------------------------------------------------
# Pack reproducibly so that two runs produce the same checksum:
#  * Directory entries get the current time when unpacking. That lands in the
#    ZIP with 2-second resolution -- without normalising it, two builds would
#    differ. Files keep their original 2011 timestamps.
#  * Otherwise the entry order comes from readdir(); sorted, it is fixed.
find "${WORK}/jar" -type d -exec touch -r "${SRC_JAR}" {} +

mkdir -p "$(dirname "${OUT_JAR}")"
rm -f "${OUT_JAR}"
( cd "${WORK}/jar" && find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort | zip -qX -@ "${OUT_JAR}" )

log "written: ${OUT_JAR} (sha256 $(sha256sum "${OUT_JAR}" | cut -c1-16)...)"
