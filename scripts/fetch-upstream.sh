#!/bin/sh
# Fetch and verify the upstream Duktape 2.7.0 release tarball.
#
# This repository intentionally does NOT vendor upstream sources: it is a
# porting layer for QNX 8.0. The upstream project is referenced by URL:
#   Project:  https://duktape.org/  (GitHub: https://github.com/svaarala/duktape)
#   Release:  https://duktape.org/duktape-2.7.0.tar.xz
#   SHA-256:  90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890
#
# Usage:  sh scripts/fetch-upstream.sh
# Result: upstream/duktape-2.7.0/  (extracted, checksum-verified)
set -eu

VERSION="2.7.0"
TARBALL="duktape-${VERSION}.tar.xz"
URL="https://duktape.org/${TARBALL}"
SHA256="90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890"

cd "$(dirname "$0")/.."
mkdir -p upstream
cd upstream

if [ -d "duktape-${VERSION}/src" ]; then
    echo "Upstream duktape-${VERSION} already extracted, skipping download."
    exit 0
fi

if [ ! -f "${TARBALL}" ]; then
    echo "Downloading ${URL} ..."
    if command -v curl >/dev/null 2>&1; then
        curl -fL -o "${TARBALL}" "${URL}"
    else
        wget -O "${TARBALL}" "${URL}"
    fi
fi

echo "Verifying SHA-256 ..."
if command -v sha256sum >/dev/null 2>&1; then
    echo "${SHA256}  ${TARBALL}" | sha256sum -c -
else
    # QNX/BusyBox-style fallback: compare manually.
    ACTUAL=$(sha256sum "${TARBALL}" 2>/dev/null | awk '{print $1}' || true)
    [ "${ACTUAL}" = "${SHA256}" ] || { echo "CHECKSUM MISMATCH"; exit 1; }
fi

echo "Extracting ..."
tar -xJf "${TARBALL}"
echo "Done: upstream/duktape-${VERSION}/"
