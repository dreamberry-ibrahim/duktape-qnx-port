# Test Results — Duktape 2.7.0 on QNX 8.0 (real target runs)

All numbers below come from actual runs on a QNX 8.0 target, not from
host-side simulation. Raw logs are in `tests/evidence/`.

## Environment

| Item | Value |
|---|---|
| Date of run | 2026-12-04 |
| OS on target | QNX 8.0.0 (`QNX noname 8.0.0 2026/10/30-09:10:05EDT x86pc x86_64`) |
| Target | QEMU 8.2.2, x86_64, 1 vCPU, 1 GB RAM, image built with `mkqnximage` (QNX SDP 8.0) |
| Emulation | TCG software emulation (no KVM on the build host) — timing figures are therefore pessimistic vs. real hardware |
| Toolchain | QNX SDP 8.0, `qcc` (GCC 12.2.0), target `gcc_ntox86_64` |
| Engine self-report | `Duktape.env` → `ll u nl p2 a8 x64 qnx gcc` (OS string **qnx**) |

## Build

`sh qnx/build-qnx.sh x86_64` and `sh qnx/build-qnx.sh aarch64le` both
complete with **zero compiler warnings** (`-Os -std=c99 -Wall
-fstrict-aliasing`), producing `libduktape.a`, `duk` and `dukqnx-demo`
for both architectures.

## Smoke test (`tests/evidence/smoke-test.log`)

```
./duk -e 'print("smoke:", 1+2, Duktape.env)'
smoke: 3 ll u nl p2 a8 x64 qnx gcc        (exit 0)
```

## ECMAScript test suite (`tests/evidence/test-suite.log`)

Run on target with `sh run-tests.sh ./duk ./tests/js`:

| File | Checks | Passed | Failed |
|---|---|---|---|
| `test-core.js` (language core: numbers, strings, arrays, JSON, closures, prototypes, errors, RegExp) | 27 | 27 | 0 |
| `test-date.js` (Date profile: parse/format/UTC — exercises the QNX gettimeofday/strptime/gmtime_r paths) | 11 | 11 | 0 |
| `test-host.js` (duk CLI extras: print/alert, console, Duktape.Logger, typed arrays, `Duktape.env` = qnx) | 11 | 11 | 0 |
| **Total** | **49** | **49** | **0** |

Suite exit code: 0.

## Demo application (`tests/evidence/demo-run.log`)

`./dukqnx-demo rules.js 30` — 30 ticks at a 100 ms period, exit code 0.
All three rule outcomes fired, including the tick-20 heat spike:

```
20    88.5     99.0     1044       ALARM  overtemperature shutdown
SUMMARY ticks=30 period_ms=100 jitter_avg_us=1026 jitter_max_us=1563
```

Scheduling jitter of ~1.0 ms average / ~1.6 ms max is the TCG-emulated
figure; the same absolute-time sleep pattern on real QNX hardware is
typically in the microsecond range.
