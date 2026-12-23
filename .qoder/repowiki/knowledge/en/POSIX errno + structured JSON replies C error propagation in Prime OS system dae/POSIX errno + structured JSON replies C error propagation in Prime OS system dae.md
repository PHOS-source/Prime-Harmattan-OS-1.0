---
kind: error_handling
name: 'POSIX errno + structured JSON replies: C error propagation in Prime OS system daemons'
category: error_handling
scope:
    - '**'
source_files:
    - system/include/prime/common.h
    - system/lib/common.c
    - system/include/prime/ipc.h
    - system/lib/ipc.c
    - system/include/prime/net.h
    - system/lib/net.c
    - system/daemons/primed.c
    - system/daemons/prime-dnsguard.c
    - system/daemons/prime-drivers.c
    - system/daemons/prime-ctl.c
    - scripts/check-errors.mjs
---

## What system/approach is used

Prime Harmattan OS uses a **two-tier error model** for its C-based core:

1. **POSIX `errno`-based return codes** for library functions (`system/lib/*.c`, `system/include/prime/*.h`). Every function returns `0` on success and `-1` on failure, setting `errno` to a standard POSIX code (`EINVAL`, `ENOMEM`, `ENAMETOOLONG`, `EMSGSIZE`, `EPROTO`, `ENETUNREACH`, `EHOSTUNREACH`, `EIO`, `ENOSYS`, `ETIMEDOUT`). Callers inspect `errno` (often via `strerror(errno)`) or the boolean return value.
2. **Structured JSON reply lines** for the IPC protocol between daemons and clients. The daemon `primed` responds with one-line JSON such as `{"ok":false,"error":"..."}` or `{"ok":true,...}`, so callers distinguish success from failure by the `ok` field rather than an exit code.

There is **no custom error type hierarchy**, no `Result<T>`-style wrapper, and no `panic`/`recover`. Failures are reported through `errno`, `fprintf(stderr, ...)` for CLI tools, and the `prime_error(...)` / `prime_debug(...)` logging macros defined in `system/include/prime/common.h`.

## Key files and packages

- `system/include/prime/common.h` — defines `enum prime_log_level` (`PRIME_LOG_DEBUG|INFO|WARN|ERROR`) and the `prime_debug/info/warn/error` macros that wrap `prime_log_msg(...)`. Logging goes to `stderr` when `to_stderr=1` (tools) or to `syslog(LOG_DAEMON)` when `to_stderr=0` (daemons).
- `system/lib/common.c` — implements `prime_mkdir_p`, `prime_write_atomic` (atomic write via temp file + `rename`), `prime_read_all`, `prime_json_escape`, `prime_now_ms`, `prime_iso8601`. All set `errno` and return `-1` on failure; `prime_write_atomic` loops on `EINTR`.
- `system/include/prime/ipc.h` + `system/lib/ipc.c` — UNIX socket helpers. `prime_ipc_listen`, `prime_ipc_accept`, `prime_ipc_connect`, `prime_ipc_send_all`, `prime_ipc_recv_line`, `prime_ipc_request` all return `-1` on error and set `errno` (`EINVAL`, `ENAMETOOLONG`, `ETIMEDOUT`, `EMSGSIZE`). `wait_fd` retries on `EINTR`.
- `system/include/prime/net.h` + `system/lib/net.c` — HTTP client. `prime_url_parse`, `prime_http_get`, `prime_net_is_online`, `prime_net_last_error_offline`. Offline detection sets `last_offline = 1` and `errno = ENETUNREACH`; HTTPS failures via `curl` map exit code 127 to `ENOSYS`, others to `EIO`; malformed responses set `EPROTO`.
- `system/daemons/primed.c` — request dispatcher. Every command handler sends `{"ok":false,"error":"..."}` on failure (e.g. `fetch needs a URL`, `out of memory`, `mode must be strict, balanced, audit or panic`, `notify needs a message`, `contacts add needs Name|Phone`, `thread not found`).
- `system/daemons/prime-dnsguard.c`, `prime-drivers.c`, `prime-ctl.c` — use `prime_error(...)`, `prime_debug(...)`, `fprintf(stderr, ...)`, and `strerror(errno)` for diagnostics.
- `scripts/check-errors.mjs` — static pre-commit check that walks `system/**/*.c/.h` and `dualboot/*.c`, strips comments/strings, asserts balanced `{}`, `()`, `[]`, rejects any remaining `TODO`/`FIXME` markers, then validates QML brace balance, JSON payloads, and embedded `<script>` blocks in `preview/index.html`. Exits non-zero on any failure.

## Architecture and conventions

- **Return-code convention**: every public function in `libprime-*` returns `int`: `0` means success, `-1` means failure. Optional output parameters are zeroed before a failed path (e.g. `*body = NULL; *len = 0` in `prime_http_get`; `*out = NULL; *len = 0` in `prime_read_all`).
- **`errno` discipline**: errors propagate via `errno` rather than custom codes. Callers typically do not log `errno` themselves but rely on the caller higher up (e.g. `prime-ctl.c` prints `strerror(errno)`). `EINTR` is explicitly retried in loops around `poll`/`read`/`write`/`accept4`/`recv`.
- **IPC contract**: the daemon protocol is "one request line, one JSON reply line per connection" (documented in `ipc.h`). Success replies carry `{"ok":true,...}`; failure replies carry `{"ok":false,"error":"<human message>"}` and sometimes extra fields like `offline` or `bytes`. This is the primary way errors cross process boundaries.
- **Logging vs. error reporting**: `prime_error(...)` / `prime_warn(...)` / `prime_debug(...)` are for diagnostic output only and do NOT signal failure to callers. Actual failure signaling is done via return values + `errno`.
- **Atomicity as error-prevention**: `prime_write_atomic` avoids partial writes by writing to a temp file and `rename`ing it; callers treat a `-1` return as a hard failure.
- **No panics**: there is no `abort()`/`exit()` in normal paths and no `setjmp`/`longjmp`. Fatal conditions (e.g. `fork` failure in `https_get`) simply return `-1` after closing pipes.

## Conventions and constraints observed

- Library functions return `0`/`-1` and set `errno`; callers must check the return value. This is enforced structurally by the header contracts in `system/include/prime/*.h`.
- `prime_json_escape` returns `-1` with `errno = ENOSPC` when the output buffer is too small; callers must handle this (see `primed.c` where it falls back to truncating the escaped string).
- `prime_ipc_recv_line` returns `-1` with `errno = EMSGSIZE` if a received line exceeds the buffer; `prime_ipc_request` treats any negative return as a protocol error.
- Network errors are classified: offline → `ENETUNREACH` + `last_offline = 1`; DNS failure → `EHOSTUNREACH`; malformed HTTP → `EPROTO`; curl missing → `ENOSYS`; other I/O → `EIO`. Callers can query `prime_net_last_error_offline()` to distinguish offline from blocked requests.
- Daemon command handlers always emit a JSON object with an `ok` field; there is no bare text response on the wire.
- Static checks in `scripts/check-errors.mjs` enforce: balanced braces/parens/brackets in all C/QML sources, no leftover `TODO`/`FIXME` tokens, valid JSON in `voices.json` and `en_US-ryan-high.onnx.json`, and syntactically executable `<script>` blocks in `preview/index.html`. The script exits with status 1 on any failure, making these checks CI-enforced.
- `prime_write_atomic` and `prime_read_all` retry on `EINTR`; `prime_ipc_*` and `net.c`'s `wait_fd` also loop on `EINTR`, establishing a consistent interrupt-handling convention across the stack.