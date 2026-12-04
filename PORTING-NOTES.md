# Porting Notes — Duktape 2.7.0 → QNX 8.0

Every change this port makes relative to upstream Duktape 2.7.0, and every
finding from validating it on QNX 8.0. Upstream sources are **never
modified**: the build stages them into `build/<arch>/src/` and overlays
only the configuration header (see Change 1).

Upstream: https://duktape.org/ ·
Release: `duktape-2.7.0.tar.xz`, SHA-256
`90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890`
(verified by `scripts/fetch-upstream.sh` on every fetch).

Toolchain used for validation: QNX SDP 8.0, `qcc` (GCC 12.2.0),
targets `gcc_ntox86_64` and `gcc_ntoaarch64le`.

---

## Finding 0 — upstream already knows QNX, but only QNX 6.5

`duk_config.h` contains a dedicated platform branch for QNX
(`DUK_F_QNX`, selected via `__QNX__`), written against the QNX 6.5 SDP
(its comments reference `/opt/qnx650/...` paths). It had never been
validated on QNX 8.0 / SDP 8.0. This port validates it and pins the
resulting configuration.

Effective profile selected on QNX 8.0 (verified with `qcc -E -dM`):

| Setting | Value on QNX 8.0 |
|---|---|
| `DUK_USE_OS_STRING` | `"qnx"` |
| Date now | `gettimeofday()` (`DUK_USE_DATE_NOW_GETTIMEOFDAY`) |
| Date parse | `strptime()` (`DUK_USE_DATE_PRS_STRPTIME`) |
| Timezone offset | `gmtime_r()` (`DUK_USE_DATE_TZO_GMTIME_R`) |
| Date format | `strftime()` (`DUK_USE_DATE_FMT_STRFTIME`) |
| Error handling | `setjmp()`/`longjmp()` (`DUK_SETJMP`) |
| Byte order | little-endian on x86_64/aarch64le, from qcc macros |

## Change 1 — pinned configuration header (the only overlay)

* **What:** `qnx/include/duk_config.h` is the Duktape 2.7.0 release
  configuration header, pinned verbatim (with an explanatory comment
  block prepended). `qnx/build-qnx.sh` copies it over the staged build
  sources; the fetched upstream tree is left untouched.
* **Why:** an RTOS port must not let target behaviour drift if the
  upstream tree is regenerated with different defaults. Pinning makes
  the QNX 8.0 configuration reproducible and reviewable.
* **Source patches to `duktape.c`/`duktape.h`: none.** The amalgamation
  compiles with **zero warnings** under `qcc -Os -std=c99 -Wall
  -fstrict-aliasing` for both x86_64 and aarch64le. The `duk` command
  line tool (with the same extras as upstream `Makefile.cmdline`:
  print/alert, console, logging, module support) also compiles with
  zero warnings.

## Change 2 — demo program: POSIX feature-test macro (demo code only)

* **What:** `demo/dukqnx_demo.c` defines `_POSIX_C_SOURCE 200809L`
  before any includes.
* **Why:** QNX libc hides the POSIX clock APIs (`clock_gettime`,
  `clock_nanosleep`, `CLOCK_MONOTONIC`, `TIMER_ABSTIME`) when compiling
  with strict `-std=c99`; without the macro the demo fails with
  "implicit declaration" / "undeclared identifier" errors. This is a
  QNX libc header-gating behaviour, not an upstream Duktape issue.

## Change 3 — build system (new files, no upstream equivalent)

* `scripts/fetch-upstream.sh` — downloads the release tarball from
  duktape.org and verifies its SHA-256 before extracting.
* `qnx/build-qnx.sh` — qcc build for `libduktape.a`, the `duk` CLI and
  the demo, for x86_64 and aarch64le.
* `Makefile` — convenience wrapper (`make fetch build`).

## Change 4 — test suite (new; upstream tarball ships none)

The 2.7.0 *release tarball* contains no test suites (upstream's C API
and ECMAScript test cases live only in the git repository). This port
therefore ships its own deterministic, self-checking ECMAScript tests
in `tests/js/` (core language, Date profile, host/CLI features) plus a
POSIX shell runner (`tests/run-tests.sh`) designed to run on the QNX
target. Results from real target runs are recorded in
`tests/RESULTS.md`.

## Change 5 — demo application (new)

`demo/dukqnx_demo.c` + `demo/rules.js`: a QNX-native demo that embeds
Duktape, loads device rules from a script file at runtime, and evaluates
them on a fixed-period (100 ms) thread using `clock_nanosleep`
(`TIMER_ABSTIME` on `CLOCK_MONOTONIC`), printing per-tick decisions and
measured scheduling jitter — the "field-replaceable logic on a
deterministic RTOS" use case scripting engines serve on QNX.

## Development environment notes (QEMU host quirks, not port issues)

Validation ran on a QEMU 8.2.2 guest under TCG software emulation (the
build host has no KVM). Two quirks of that environment, documented so
others can reproduce the setup:

1. **CPU model:** the stock `mkqnximage` run script uses bridge
   networking, which is unusable in our sandbox, so we boot QEMU
   directly with user-mode networking (`qnx/run-qemu.sh`). The image
   boots reliably with `-cpu max`; with `-cpu qemu64` or `-cpu
   Westmere` the guest produced no console output in our testing.
2. **sshd segfault under TCG:** the QNX 8.0 image's stock `sshd`
   crashes immediately (`sshd -t` → SIGSEGV, core in
   `/data/var/dumper/sshd.core`) because its OpenSSL initialises
   hardware crypto paths that TCG emulation mishandles. Starting it
   with `OPENSSL_ia32cap=0` in the environment makes it run normally
   (`sshd -t` exit 0, SSH sessions stable). This affects only remote
   access to the *development* VM; it is unrelated to Duktape, which
   contains no OpenSSL code and ran without any workaround.

## Validation summary (2026-12-04, QEMU x86_64 target)

* Smoke test: `duk` runs; `Duktape.env` reports `... x64 qnx gcc`.
* Test suite: **49/49 checks pass** on target (see `tests/RESULTS.md`).
* Demo: 30/30 ticks completed, all rule outcomes (OK/WARN/ALARM)
  exercised, average scheduling jitter ~1.0 ms under TCG emulation.

---

*Test evidence and target-run logs: see `tests/RESULTS.md`.*
