#!/bin/sh
# Build Duktape 2.7.0 for QNX 8.0 with the QNX SDP toolchain (qcc).
#
# Prerequisites:
#   1. QNX SDP 8.0 installed (free non-commercial license via QNX Everywhere).
#   2. Environment loaded:   source <sdp>/qnxsdp-env.sh
#   3. Upstream fetched:     sh scripts/fetch-upstream.sh
#
# Usage:
#   sh qnx/build-qnx.sh [x86_64|aarch64le]      (default: x86_64)
#
# Outputs (build/<arch>/):
#   libduktape.a   - the embeddable ECMAScript engine library
#   duk            - the Duktape command-line tool
#   dukqnx-demo    - QNX demo app: scripted device-logic rules engine
#
# How it works: the amalgamation sources are staged into build/<arch>/src/
# with this port's pinned QNX configuration header (qnx/include/duk_config.h)
# overlaid, so the fetched upstream tree is never modified.
set -eu

ARCH="${1:-x86_64}"
case "${ARCH}" in
    x86_64)
        QCC_TARGET="gcc_ntox86_64"
        AR="ntox86_64-ar"
        ;;
    aarch64le)
        QCC_TARGET="gcc_ntoaarch64le"
        AR="ntoaarch64-ar"
        ;;
    *)
        echo "Unknown arch '${ARCH}' (expected x86_64 or aarch64le)" >&2
        exit 1
        ;;
esac

if ! command -v qcc >/dev/null 2>&1; then
    echo "ERROR: qcc not found. Run:  source <sdp>/qnxsdp-env.sh" >&2
    exit 1
fi

cd "$(dirname "$0")/.."
UP="upstream/duktape-2.7.0"
[ -f "${UP}/src/duktape.c" ] || { echo "ERROR: upstream missing. Run scripts/fetch-upstream.sh" >&2; exit 1; }

OUT="build/${ARCH}"
STAGE="${OUT}/src"
mkdir -p "${STAGE}"

# Stage amalgamation sources + pinned QNX config (upstream tree untouched).
cp "${UP}/src/duktape.c" "${UP}/src/duktape.h" "${STAGE}/"
cp qnx/include/duk_config.h "${STAGE}/duk_config.h"

# Flags mirror upstream Makefile.cmdline so the QNX build stays comparable
# to a stock Linux build of the same release.
CCOPTS="-Os -std=c99 -Wall -fstrict-aliasing -fomit-frame-pointer"

echo "== [1/4] libduktape.a (${ARCH}, qcc -V${QCC_TARGET}) =="
qcc -V"${QCC_TARGET}" ${CCOPTS} -I"${STAGE}" \
    -c "${STAGE}/duktape.c" -o "${OUT}/duktape.o"
"${AR}" rcs "${OUT}/libduktape.a" "${OUT}/duktape.o"
echo "   -> ${OUT}/libduktape.a"

echo "== [2/4] duk command-line tool =="
# Same optional extras as upstream Makefile.cmdline.
CMDLINE_DEFS="-DDUK_CMDLINE_PRINTALERT_SUPPORT -DDUK_CMDLINE_CONSOLE_SUPPORT"
CMDLINE_DEFS="${CMDLINE_DEFS} -DDUK_CMDLINE_LOGGING_SUPPORT -DDUK_CMDLINE_MODULE_SUPPORT"
CMDLINE_INC="-I${UP}/examples/cmdline -I${UP}/extras/print-alert -I${UP}/extras/console"
CMDLINE_INC="${CMDLINE_INC} -I${UP}/extras/logging -I${UP}/extras/module-duktape"
qcc -V"${QCC_TARGET}" ${CCOPTS} -I"${STAGE}" ${CMDLINE_INC} ${CMDLINE_DEFS} \
    "${UP}/examples/cmdline/duk_cmdline.c" \
    "${UP}/extras/print-alert/duk_print_alert.c" \
    "${UP}/extras/console/duk_console.c" \
    "${UP}/extras/logging/duk_logging.c" \
    "${UP}/extras/module-duktape/duk_module_duktape.c" \
    "${OUT}/libduktape.a" -lm -o "${OUT}/duk"
echo "   -> ${OUT}/duk"

echo "== [3/4] dukqnx-demo (QNX device-logic demo) =="
qcc -V"${QCC_TARGET}" ${CCOPTS} -I"${STAGE}" \
    demo/dukqnx_demo.c "${OUT}/libduktape.a" -lm -o "${OUT}/dukqnx-demo"
echo "   -> ${OUT}/dukqnx-demo"

echo "== [4/4] File types =="
file "${OUT}/libduktape.a" "${OUT}/duk" "${OUT}/dukqnx-demo" || true
echo "BUILD OK (${ARCH})"
