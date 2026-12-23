---
kind: configuration_system
name: Prime OS Configuration System — Key=Value Files, Build Configs & Runtime Layering
category: configuration_system
scope:
    - '**'
source_files:
    - config/prime-os.conf
    - system/lib/config.c
    - system/include/prime/config.h
    - system/etc/prime/prime.conf
    - system/etc/prime/permissions.conf
    - system/etc/prime/sandbox.conf
    - system/etc/prime/drivers.conf
    - system/daemons/primed.c
---

## Overview

Prime Harmattan OS uses a **hand-rolled C key=value configuration library** (`libprime-config`) plus several plain-text config files at well-known paths. There is no external config framework (no YAML/TOML/JSON parser for runtime settings). Configuration is layered across three scopes: build-time defaults, platform/runtime defaults, and per-feature policy manifests.

## Core Library: `system/lib/config.c` / `system/include/prime/config.h`

The public API is small and deliberately simple:

- `prime_config_load(path)` — reads a file into memory; a missing file returns an **empty** config rather than an error (line 147–148).
- `prime_config_get` / `prime_config_get_def` — string lookup with fallback.
- `prime_config_get_int` / `prime_config_get_bool` — typed accessors. Booleans accept `1|true|yes|on` and `0|false|no|off` (lines 233–239).
- `prime_config_set` — mutates the in-memory table only.
- `prime_config_save` — rewrites the file via `open_memstream` + `prime_write_atomic(..., 0644)` (line 314), preserving comments and blank lines by storing each parsed line's raw text.
- `prime_config_count` / `prime_config_key_at` / `prime_config_value_at` — iteration helpers used to dump all keys/values (e.g. `prime-ctl status`).

Parsing rules implemented in `add_line` / `parse_value`:
- Lines starting with `#` or empty lines are stored as non-KV entries and preserved verbatim on save.
- Inline comments are stripped by finding the first ` #` (space + hash) inside a value (line 53–57).
- Values may be wrapped in matching single or double quotes; quotes are stripped on read and re-emitted on write when the value contains spaces/tabs/hash.
- Keys are trimmed via `prime_trim`; values are trimmed before comment stripping.

This design means config files are **human-editable, round-trippable, and idempotent**: editing a value and saving it back does not reorder or mangle comments.

## Configuration File Locations & Roles

### 1. Build-time defaults — `config/prime-os.conf`

A shell-style `KEY="value"` file sourced by the top-level `Makefile` and `scripts/*.sh`. It defines:

- Identity: `OS_NAME`, `OS_ID`, `OS_VERSION`, `OS_CODENAME`.
- Target: `TARGET_ARCH`, `KERNEL_CHANNEL`, `KERNEL_CONFIG_FRAGMENT`.
- Rootfs: `BUILDROOT_VERSION`.
- Firewall defaults: `PRIME_FIREWALL_MODE`, `PRIME_DNS_RESOLVER`, `PRIME_DNS_LISTEN`, `PRIME_DNS_PORT`.
- UI shell: `PRIME_UI_SHELL`, `PRIME_UI_STYLE`.

These values flow into the Buildroot rootfs and kernel fragments under `config/kernel/prime-arm64-android.fragment` and `prime-x86_64.fragment`.

### 2. Platform runtime config — `system/etc/prime/prime.conf`

The primary runtime config consumed by the `primed` daemon. Every value is surfaced through `prime-ctl status`. Categories include:

- Device identity & shell: `PRIME_DEVICE_NAME`, `PRIME_SHELL_CMD`, `PRIME_POWER_SAVE`, `PRIME_QUIT_BACKGROUND_APPS`.
- Android runtime: `PRIME_ANDROID_RUNTIME`.
- Networking: `PRIME_AOS_INTERNET`, `PRIME_NET_TIMEOUT_MS`.
- Offline TTS voices: `PRIME_VOICE_EN`, `PRIME_VOICE_TW`, `PRIME_VOICE_DEFAULT_LANG`, `PRIME_VOICE_RUNTIME_DIR`, `PRIME_VOICE_PIPER_BIN`, `PRIME_VOICE_SHERPA_BIN`, versions.
- Prime-E cyberface: `PRIME_E_ENABLED`, `PRIME_E_FUSION`, camera/mic/speak flags, avatar paths.
- Security: `PRIME_PERMISSIONS_CONF`, `PRIME_SANDBOX_CONF`, `PRIME_SANDBOX_BIN`, `PRIME_ENCRYPT_BIN`.
- Encryption: `PRIME_ENCRYPTION=luks2`, `PRIME_ENCRYPTION_VOLUME=/dev/root`, `PRIME_ENCRYPTION_CIPHER=aes-256-xts`, `PRIME_ENCRYPTION_KDF=argon2id`, `PRIME_ENCRYPTED_DNS=on`.
- Firewall: `PRIME_FIREWALL_PROMPT`, `PRIME_FIREWALL_BLOCK_APP_PACKETS`.
- AI models: `PRIME_MODELS`, `PRIME_MODEL_DEFAULT`, `PRIME_MODEL_MANIFEST`, per-model `*_NAME/*_SOURCE/*_FILE/*_ACCESS/*_VOICE_RUNTIMES`, `PRIME_MODEL_SWITCH_COMMAND`, `PRIME_AOS_RUNNER`, `PRIME_AOS_RUNNER_NAME`.
- Prime-1: `PRIME1_GENERATORS`, `PRIME1_TRAINING_DATA`.

### 3. Feature policy manifests

- `system/etc/prime/permissions.conf` — per-app device/hardware permission manifest. Format: `APP <id> storage=<rw|ro|scoped|none> camera=<allow|deny> mic=<allow|deny> location=<ask|allow|deny>`.
- `system/etc/prime/sandbox.conf` — sandbox policy: `SANDBOX_ENABLED`, `SANDBOX_BACKEND` (`auto | landlock | bubblewrap | unshare`), `SANDBOX_PLAYSTORE_REQUIRED`, `SANDBOX_SECCOMP_DEFAULT` (`strict | balanced`), `SANDBOX_READONLY_ROOT`, `SANDBOX_SHARED_DIR`, `SANDBOX_PRIVATE_TMP`, `SANDBOX_NO_NEW_PRIVS`, `SANDBOX_MEMORY_HIGH_MB`, `SANDBOX_CPU_WEIGHT`, `SANDBOX_PIDS_MAX`, `SANDBOX_STRIP_ENV`.
- `system/etc/prime/drivers.conf` — driver/filesystem/class manifest. Format: `DRIVER <kind> <name> <required|optional> <description>`, where kind is `fs`, `module`, or `class`. Consumed by `prime-drivers` (`prime-drivers list` prints JSON, `prime-drivers check` exits 1 if required entries are missing).

### 4. Firewall config — `firewall/etc/prime-firewall.conf`

Loaded by `primed` from `/etc/prime-firewall/prime-firewall.conf` (hardcoded path in `primed.c` line 52) and written back via `prime_config_set(firewall_cfg, "PRIME_FW_MODE", ...)` when `prime-ctl firewall mode` is invoked. The `PRIME_FW_MODE` value is validated against `strict|balanced|audit|panic` (line 189–193).

## Runtime Loading & Layering in `primed`

`primed` (the platform state daemon) loads two configs at startup:

- Platform config: `PRIME_CONF_PATH` (default `/etc/prime/prime.conf`), stored in `platform_cfg`.
- Firewall config: `/etc/prime-firewall/prime-firewall.conf`, stored in `firewall_cfg`.

Both are loaded via `prime_config_load` (lines 227–228). On `SIGHUP`, `reload_configs()` frees both and reloads them (lines 223–230), enabling live updates without restart.

Default values are supplied inline via `prime_config_get_def(..., "<key>", "<fallback>")` throughout `status_json` (e.g. `PRIME_SHELL_CMD` → `/usr/bin/prime-shell`, `PRIME_POWER_SAVE` → `balanced`, `PRIME_FW_MODE` → `strict`). This establishes the layering rule: **compile-time defaults in `primed.c` → runtime overrides in `prime.conf` / `prime-firewall.conf`**.

Command-line overrides are also supported: `-c PATH` sets `platform_path`, `-a DIR` sets `apps_root`, `-w DIR` sets `voices_dir`, `-s PATH` sets `socket_path` (lines 588–592).

## Conventions Observed

- All runtime keys use the `PRIME_*` or `SANDBOX_*` prefix and are uppercase with underscores.
- Boolean values are normalized to `on/off` (and `1/0`, `true/false`, `yes/no`) by the accessor; `prime_config_save` re-emits quoted strings only when they contain whitespace or `#`.
- Comments and blank lines are preserved verbatim on save because each parsed line stores its original `raw` text.
- Missing config files are treated as empty configs (not fatal), so daemons start with compile-time defaults.
- Config files are written atomically with mode `0644` via `prime_write_atomic`.
- Policy manifests (`permissions.conf`, `drivers.conf`) use their own domain-specific formats (not the generic K/V parser) and are documented with header comments describing the format.
- Build-time vs runtime separation is strict: `config/prime-os.conf` is never loaded at runtime by `primed`; it is consumed only by the build scripts.