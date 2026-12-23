---
kind: logging_system
name: Prime OS C Logging via libprime-common (syslog + stderr, structured fields)
category: logging_system
scope:
    - '**'
source_files:
    - system/include/prime/common.h
    - system/lib/common.c
    - system/daemons/primed.c
    - system/daemons/prime-dnsguard.c
    - system/daemons/prime-ctl.c
    - system/daemons/prime-drivers.c
    - buildroot/package/prime-system/Config.in
---

## What system/approach is used

Prime Harmattan OS uses a small, self-contained C logging library in `system/lib/common.c`, declared in `system/include/prime/common.h`. It is not a third-party framework — it is a hand-rolled wrapper around POSIX `syslog(3)` plus direct `fprintf(stderr, …)`, with a four-level severity enum and convenience macros.

The library provides:
- `enum prime_log_level` with values `PRIME_LOG_DEBUG = 0`, `PRIME_LOG_INFO`, `PRIME_LOG_WARN`, `PRIME_LOG_ERROR` (`common.h:16–21`).
- `prime_log_open(ident, to_stderr)` which sets the syslog identity and opens/closes the syslog facility when `to_stderr == 0`; when `to_stderr == 1` it stays on `stderr` (`common.c:20–34`).
- `prime_log_set_level(level)` for runtime level filtering (`common.c:36–39`).
- `prime_log_msg(level, fmt, ...)` which formats into a 1024-byte buffer, maps the Prime level onto `LOG_DEBUG/INFO/WARNING/ERR`, and either prints to `stderr` or calls `syslog()` (`common.c:41–69`).
- Convenience macros `prime_debug(...)`, `prime_info(...)`, `prime_warn(...)`, `prime_error(...)` that expand to `prime_log_msg(...)` with the corresponding level (`common.h:30–33`).

Log output format (when going to stderr) is:
```
<ISO-8601 UTC timestamp> <ident>[<pid>] <level>: <message>
```
The timestamp comes from `prime_iso8601(time(NULL), …)` which produces `%Y-%m-%dT%H:%M:%SZ` (`common.c:302–313`).

When `to_stderr == 0`, messages are routed through `openlog(log_ident, LOG_PID | LOG_NDELAY, LOG_DAEMON)` and emitted via `syslog(priority, "%s", msg)` — so they land in the system journal/syslog stack rather than a file managed by this code.

## Key files and packages

- `system/include/prime/common.h` — public API: log level enum, `prime_log_open/close/set_level/msg`, and the `prime_debug/info/warn/error` macros. Also declares shared constants like `PRIME_RUN_DIR "/run/prime"` and `PRIME_CONF_PATH "/etc/prime/prime.conf"`.
- `system/lib/common.c` — implementation of the logging helpers plus file I/O and JSON escaping utilities.
- `system/daemons/primed.c` — main platform daemon; calls `prime_log_open("primed", 1)`, supports `-v` to enable debug logging via `prime_log_set_level(PRIME_LOG_DEBUG)`, and logs lifecycle events (`listening on …`, `stopping`, config reload).
- `system/daemons/prime-dnsguard.c` — DNS guard daemon; calls `prime_log_open("prime-dnsguard", 1)`, also toggles debug mode via `-v`, and emits `prime_debug`/`prime_info`/`prime_warn`/`prime_error` throughout its resolv.conf watcher loop.
- `system/daemons/prime-ctl.c` — CLI client; uses bare `fprintf(stderr, …)` directly rather than the common logger.
- `system/daemons/prime-drivers.c` — driver checker; also uses bare `fprintf(stderr, …)`.
- `buildroot/package/prime-system/Config.in` — Buildroot packaging entry that installs the compiled libraries/services under the `prime` group and `/run/prime` runtime directory.

## Architecture and conventions

- **Single shared logger.** All daemons link against `libprime-common` and use the same `prime_*` API. There is no per-daemon logging subsystem.
- **Two sinks selected at startup.** `prime_log_open(ident, to_stderr)` is the single switch point: tools pass `to_stderr = 1` (e.g. `prime-dnsguard`, `primed` both pass `1`) so their logs appear on the process's stderr; daemons intended to be run as services would pass `0` to route through `syslog(LOG_DAEMON)`.
- **Global mutable state.** The current level, sink flag, and ident are module-static variables in `common.c` (`log_level`, `log_to_stderr`, `log_ident`). Every call site relies on calling `prime_log_open` before emitting anything.
- **Level filtering is early-return.** `prime_log_msg` returns immediately if `level < log_level`, so lower-priority messages never reach `vsnprintf` formatting beyond the initial check.
- **Severity mapping is fixed.** The internal array `{ LOG_DEBUG, LOG_INFO, LOG_WARNING, LOG_ERR }` maps `PRIME_LOG_DEBUG/INFO/WARN/ERROR` one-to-one; out-of-range indices clamp to `PRIME_LOG_INFO`.
- **Daemon bootstrap pattern.** Daemons open logging first, then optionally set debug level from a command-line flag, then emit startup/shutdown messages. Example flow in `primed.c`: parse args → `prime_log_set_level(PRIME_LOG_DEBUG)` on `-v` → `prime_log_open("primed", 1)` → create socket → event loop → `prime_log_close()` on exit.
- **CLI clients diverge.** `prime-ctl.c` and `prime-drivers.c` do not include `prime/common.h` and instead write directly to `stderr` with `fprintf(stderr, "…")`, bypassing the structured logger entirely.

## Conventions and constraints

Observed conventions (descriptive):
- Log messages are plain human-readable strings produced via `printf`-style `fmt` arguments; there is no structured field object model — fields are embedded as text inside the message string.
- Timestamps are always UTC ISO-8601 (`%Y-%m-%dT%H:%M:%SZ`) when printed to stderr.
- Each stderr line carries the process identity (`ident` passed to `prime_log_open`) and PID.
- Daemon identities are short lowercase names matching the binary name (`"primed"`, `"prime-dnsguard"`).
- Debug-level logging is opt-in at runtime via `-v` in `primed` and `prime-dnsguard`.

Constraints enforced by the code:
- Message buffers are capped at 1024 bytes inside `prime_log_msg` (`char msg[1024]`); longer formatted messages are truncated by `vsnprintf`.
- `prime_log_msg` ignores any call whose level is below the configured `log_level`.
- When `to_stderr == 0`, `openlog` is called with `LOG_PID | LOG_NDELAY` and facility `LOG_DAEMON`, so syslog consumers see the PID and the daemon facility.
- `prime_log_close` only closes syslog when `log_to_stderr == 0`; otherwise it is a no-op.
- The header comment in `common.h` documents the contract: `to_stderr = 1` for tools, `0` for daemons (uses syslog).