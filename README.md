# Duktape for QNX 8.0 — an ECMAScript engine port

A port of **Duktape 2.7.0**, the embeddable ECMAScript (JavaScript)
engine, to **QNX 8.0** — with a validated configuration profile, a `qcc`
build system, an on-target test suite, and a QNX-native demo
application.

Duktape lets embedded products take their behaviour from **scripts
instead of firmware**: device rules, automation logic and policies can
be updated in the field by replacing a text file, without rebuilding or
reflashing the system image. That pattern matters exactly where QNX is
deployed — vehicles, robots, medical and industrial devices — where
reflashing is expensive and downtime is not an option. Duktape's own
configuration header contained a QNX branch written for **QNX 6.5**
(2010-era); it had never been validated on QNX 8.0. This port pins that
configuration down, proves it on a real QNX 8.0 target, and adds the
build/test/demo tooling around it.

> **This repository is a porting layer, not a fork.** Upstream sources
> are fetched at build time from duktape.org and verified by SHA-256;
> the fetched tree is never modified. See `PORTING-NOTES.md` for every
> change and finding.

## Upstream

| | |
|---|---|
| Project | [duktape.org](https://duktape.org/) · [github.com/svaarala/duktape](https://github.com/svaarala/duktape) |
| Version | 2.7.0 (release tarball) |
| SHA-256 | `90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890` |
| License | MIT (see upstream `LICENSE.txt`; this port's own work is MIT too, see `LICENSE`) |

## Requirements

* **QNX SDP 8.0** (free non-commercial license via
  [QNX Everywhere](https://www.qnx.com/getqnx)), environment loaded:
  `source <sdp>/qnxsdp-env.sh`
* **Toolchain:** `qcc` (GCC 12.2.0) — targets `gcc_ntox86_64`,
  `gcc_ntoaarch64le`
* **Target:** QNX 8.0 on QEMU x86_64 (any QNX 8.0 x86_64/aarch64le
  target works)
* Host tools: `curl` or `wget`, `sha256sum`, `tar` (xz)

## Build

```sh
sh scripts/fetch-upstream.sh     # download + checksum-verify Duktape 2.7.0
sh qnx/build-qnx.sh x86_64       # or: aarch64le   (or simply: make build)
```

Outputs in `build/<arch>/`:

| Artifact | What it is |
|---|---|
| `libduktape.a` | The embeddable engine library |
| `duk` | The Duktape command-line tool (print/alert, console, logging and module extras enabled, as in upstream `Makefile.cmdline`) |
| `dukqnx-demo` | Demo app: scripted device-logic rules engine (below) |

Both architectures build with **zero warnings**. The build stages the
amalgamation into `build/<arch>/src/` and overlays this port's pinned
QNX configuration header (`qnx/include/duk_config.h`) — a full POSIX
profile: `gettimeofday()` clock, `strptime()` parsing, `gmtime_r()`
timezone handling, `setjmp` error handling, `DUK_USE_OS_STRING "qnx"`.

## Run on the QNX 8.0 QEMU target

Build a target image with `mkqnximage` and boot it (user-mode
networking, SSH forwarded to host port 2222):

```sh
sh qnx/run-qemu.sh ./qnx-image        # builds the image if needed, then boots
```

At the guest console, start SSH (one environment variable works around
a TCG/OpenSSL quirk of the stock image — see `PORTING-NOTES.md`):

```
export OPENSSL_ia32cap=0
/system/bin/sshd -f /system/etc/ssh/sshd_config
```

Copy the build over and run it:

```sh
scp -P 2222 build/x86_64/duk build/x86_64/dukqnx-demo demo/rules.js \
            tests/run-tests.sh root@localhost:/data/duktape/
scp -P 2222 tests/js/*.js root@localhost:/data/duktape/tests/js/
ssh -p 2222 root@localhost
cd /data/duktape
./duk -e 'print("smoke:", 1+2, Duktape.env)'
# smoke: 3 ll u nl p2 a8 x64 qnx gcc
```

## Tests

Deterministic, self-checking ECMAScript tests live in `tests/js/`
(the upstream release tarball ships no test suites — see
`PORTING-NOTES.md`). Run them **on the target**:

```sh
sh run-tests.sh ./duk ./tests/js
# TOTAL pass=49 fail=0 files_failed=0
```

Latest results — **49/49 checks pass** on QNX 8.0 (QEMU x86_64),
including the Date profile checks that exercise the QNX
`gettimeofday`/`strptime`/`gmtime_r` code paths. Full numbers and raw
logs: [`tests/RESULTS.md`](tests/RESULTS.md) and `tests/evidence/`.

## Demo: field-replaceable device logic

`dukqnx-demo` embeds Duktape in a C application that behaves like a
small piece of device firmware: a worker thread wakes every 100 ms
(absolute-time `clock_nanosleep` on `CLOCK_MONOTONIC` — the standard
QNX periodic pattern), reads a simulated sensor, and asks a
**JavaScript rules file** (`demo/rules.js`, loaded at runtime) what to
do:

```
$ ./dukqnx-demo rules.js 30
dukqnx-demo: Duktape 2.7.0 (DUK_VERSION 20700) on QNX (rules: rules.js, ticks: 30)
tick  tempC    press    jitter_us  action reason
0     58.0     101.0    1423       OK     all readings nominal
3     70.5     98.0     1624       WARN   temperature high, start cooling
13    47.0     88.0     1445       WARN   pressure low, inspect seals
20    88.5     99.0     1044       ALARM  overtemperature shutdown
SUMMARY ticks=30 period_ms=100 jitter_avg_us=1026 jitter_max_us=1563
```

Change the thresholds in `rules.js` and the device's behaviour changes
— no recompilation, no reflash. Jitter figures are from the
TCG-emulated guest and are pessimistic versus real hardware.

## Repository layout

```
scripts/fetch-upstream.sh   download + SHA-256-verify the upstream release
qnx/build-qnx.sh            qcc build (libduktape.a, duk, dukqnx-demo)
qnx/include/duk_config.h    pinned QNX 8.0 configuration profile
qnx/run-qemu.sh             build + boot the QEMU x86_64 target
demo/                       dukqnx_demo.c + rules.js
tests/js/                   ECMAScript test files (49 checks)
tests/run-tests.sh          on-target test runner
tests/RESULTS.md            results from real target runs
tests/evidence/             raw target-run logs
PORTING-NOTES.md            every change, finding and workaround
```

## License

MIT — see `LICENSE`. Duktape itself is MIT-licensed
(Copyright © 2013–present by the Duktape authors, principally
Sami Vaarala); its full license ships in the upstream tarball
(`LICENSE.txt`) fetched by the build.

---

*Created for the QNX Global Hackathon (Devpost), Category 5:
Open-Source Contribution & Ports. QNX version: **8.0** · Target:
**QEMU x86_64** (also builds for aarch64le) · Toolchain: **qcc /
QNX SDP 8.0**.*
