#!/usr/bin/env bash
# Downloads the build tools into packaging/downloads/ (not in the repo, ~440 MB).
# Skips whatever is already there -- calling it repeatedly is harmless.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL="${ROOT}/packaging/downloads"

# Eclipse Temurin 21 (LTS). The API always serves the current GA release, so
# security updates arrive here without any change.
JRE_LINUX_URL="https://api.adoptium.net/v3/binary/latest/21/ga/linux/x64/jre/hotspot/normal/eclipse"
JRE_WINDOWS_URL="https://api.adoptium.net/v3/binary/latest/21/ga/windows/x64/jre/hotspot/normal/eclipse"
APPIMAGETOOL_URL="https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"
LAUNCH4J_URL="https://sourceforge.net/projects/launch4j/files/launch4j-3/3.50/launch4j-3.50-linux-x64.tgz/download"
# Eclipse compiler: a single JAR that runs on the JRE above, no JDK needed.
# Pinned, so that patch-jar.sh stays reproducible.
ECJ_URL="https://repo1.maven.org/maven2/org/eclipse/jdt/ecj/3.36.0/ecj-3.36.0.jar"
ECJ_SHA256="a9a969911a55ffd7ad04d3ca4caf4f363b7b80a27701289dba3cc713084080c0"

mkdir -p "${DL}"

fetch() {
    local url="$1" out="$2"
    if [ -s "${DL}/${out}" ]; then
        echo "  present: ${out}"
        return 0
    fi
    echo "  downloading: ${out}"
    curl -fsSL --retry 3 --retry-delay 5 -o "${DL}/${out}.part" "${url}"
    mv "${DL}/${out}.part" "${DL}/${out}"
}

echo "Fetching build tools into ${DL}"
fetch "${JRE_LINUX_URL}"    "jre-linux.tar.gz"
fetch "${JRE_WINDOWS_URL}"  "jre-windows.zip"
fetch "${APPIMAGETOOL_URL}" "appimagetool.AppImage"
fetch "${LAUNCH4J_URL}"     "launch4j.tgz"
fetch "${ECJ_URL}"          "ecj.jar"
echo "${ECJ_SHA256}  ${DL}/ecj.jar" | sha256sum -c --quiet

chmod +x "${DL}/appimagetool.AppImage"

# Unpack where the build scripts expect it.
if [ ! -d "${DL}/jre-linux" ]; then
    echo "  unpacking: jre-linux"
    mkdir -p "${DL}/jre-linux"
    tar -xzf "${DL}/jre-linux.tar.gz" -C "${DL}/jre-linux" --strip-components=1
fi

if [ ! -d "${DL}/jre-windows" ]; then
    echo "  unpacking: jre-windows"
    tmp="$(mktemp -d)"
    unzip -qo "${DL}/jre-windows.zip" -d "${tmp}"
    # The ZIP contains exactly one folder jdk-21.x.x-jre/
    mv "${tmp}"/*/ "${DL}/jre-windows"
    rm -rf "${tmp}"
fi

if [ ! -d "${DL}/launch4j" ]; then
    echo "  unpacking: launch4j"
    tar -xzf "${DL}/launch4j.tgz" -C "${DL}"
fi

echo "done."
