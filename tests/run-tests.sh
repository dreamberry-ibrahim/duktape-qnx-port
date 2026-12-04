#!/bin/sh
# Run the Duktape-on-QNX test suite ON THE TARGET (QNX 8.0).
#
# Usage:
#   sh run-tests.sh [path-to-duk] [path-to-tests-js-dir]
#
# Defaults assume this layout on the target:
#   ./duk
#   ./tests/js/test-*.js
#
# Each test file prints "ok"/"not ok" lines and a SUMMARY line; this
# runner aggregates them and exits non-zero if anything failed.
DUK=${1:-./duk}
TESTDIR=${2:-./tests/js}

total_pass=0
total_fail=0
files_failed=0

echo "Duktape on QNX - test suite"
echo "duk binary: $DUK"
"$DUK" -e 'print("engine: " + Duktape.env)' || exit 1

for f in "$TESTDIR"/test-*.js; do
    echo "=== $f ==="
    out=$("$DUK" "$f" 2>&1)
    rc=$?
    echo "$out"
    line=$(echo "$out" | grep '^SUMMARY' | tail -1)
    p=$(echo "$line" | sed -n 's/.*pass=\([0-9][0-9]*\).*/\1/p')
    fl=$(echo "$line" | sed -n 's/.*fail=\([0-9][0-9]*\).*/\1/p')
    total_pass=$((total_pass + ${p:-0}))
    total_fail=$((total_fail + ${fl:-0}))
    if [ $rc -ne 0 ] || [ "${fl:-1}" != "0" ]; then
        files_failed=$((files_failed + 1))
    fi
done

echo "=================================="
echo "TOTAL pass=$total_pass fail=$total_fail files_failed=$files_failed"
[ "$total_fail" -eq 0 ] && [ "$files_failed" -eq 0 ]
