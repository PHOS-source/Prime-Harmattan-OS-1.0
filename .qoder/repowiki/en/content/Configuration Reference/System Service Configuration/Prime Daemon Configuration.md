# Prime Daemon Configuration

<cite>
**Referenced Files in This Document**
- [prime.conf](file://system/etc/prime/prime.conf)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [primed.c](file://system/daemons/primed.c)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [models.json](file://system/share/prime/models/models.json)
- [voices.json](file://system/share/prime/voices/voices.json)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
</cite>

## Table of Contents
1. [Introduction](#introduction)
2. [Project Structure](#project-structure)
3. [Core Components](#core-components)
4. [Architecture Overview](#architecture-overview)
5. [Detailed Component Analysis](#detailed-component-analysis)
6. [Dependency Analysis](#dependency-analysis)
7. [Performance Considerations](#performance-considerations)
8. [Troubleshooting Guide](#troubleshooting-guide)
9. [Conclusion](#conclusion)

## Introduction
This document explains the Prime daemon configuration file prime.conf and its surrounding configuration ecosystem. It covers device identification, shell command settings, power management, Android runtime integration, internet access controls, network timeouts, firewall interaction parameters, voice system configuration (languages, runtimes, versions), AI model runner and GGUF model configurations, media generator options, permission management, sandboxing, and encryption. Practical examples, validation procedures, and troubleshooting guidance are included to help you configure and operate the Prime platform safely and efficiently.

## Project Structure
The Prime daemon reads a central platform configuration file and integrates with several related configuration files:
- Platform configuration: system/etc/prime/prime.conf
- Permission manifest: system/etc/prime/permissions.conf
- Sandbox policy: system/etc/prime/sandbox.conf
- Firewall configuration: firewall/etc/prime-firewall.conf
- Model manifest: system/share/prime/models/models.json
- Voice manifest: system/share/prime/voices/voices.json
- Runtime manifest: system/usr/lib/prime/voice-runtime/runtime.json
- Daemon implementation: system/daemons/primed.c
- CLI client: system/daemons/prime-ctl.c
- Config library: system/include/prime/config.h and system/lib/config.c

```mermaid
graph TB
A["prime.conf"] --> B["primed daemon"]
C["permissions.conf"] --> B
D["sandbox.conf"] --> B
E["prime-firewall.conf"] --> B
F["models.json"] --> B
G["voices.json"] --> B
H["runtime.json"] --> B
I["prime-ctl CLI"] --> B
```

**Diagram sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Core Components
- Platform configuration loader and writer: key=value parser that preserves comments and order, supports quoted values, inline comments, and typed getters for strings, integers, and booleans.
- Primed daemon: loads platform and firewall configs, exposes an IPC socket API, reports status, manages events, handles web fetches, contacts/messages/mail/weather APIs, and voice discovery.
- CLI tool: prime-ctl sends commands over the IPC socket and prints JSON responses.

Key responsibilities:
- prime.conf defines device identity, shell path, power mode, Android runtime, internet toggles, timeouts, voice defaults and paths, AI model runner, GGUF models, media generators, permissions/sandbox/encryption paths.
- primed reads these keys, exposes them via status, and uses them to control behavior such as networking, firewall mode changes, and voice listing.

**Section sources**
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

## Architecture Overview
The daemon architecture centers on primed, which owns a UNIX domain socket and serves JSON requests from clients like prime-ctl. It loads configuration at startup and on reload, exposing platform state and operational capabilities.

```mermaid
sequenceDiagram
participant Client as "prime-ctl"
participant Socket as "primed IPC socket"
participant Daemon as "primed"
participant Config as "prime_config"
participant FW as "prime-firewall"
participant Net as "Network stack"
Client->>Socket : "status"
Socket->>Daemon : handle_request()
Daemon->>Config : load prime.conf / prime-firewall.conf
Daemon-->>Client : JSON status (shell, power, firewall mode)
Client->>Socket : "firewall-mode balanced"
Daemon->>FW : exec prime-firewall mode balanced
FW-->>Daemon : exit status
Daemon->>Config : save PRIME_FW_MODE
Daemon-->>Client : {"ok" : true,"mode" : "balanced"}
Client->>Socket : "net-get https : //example.com"
Daemon->>Net : HTTP GET with timeout
Net-->>Daemon : body or error
Daemon-->>Client : JSON result or offline/error
```

**Diagram sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [primed.c:391-410](file://system/daemons/primed.c#L391-L410)
- [prime-ctl.c:46-94](file://system/daemons/prime-ctl.c#L46-L94)

## Detailed Component Analysis

### Platform Configuration File (prime.conf)
prime.conf is the central configuration for the Prime platform. It contains:
- Device identification and shell command
- Power management and background app behavior
- Android runtime selection
- Internet access toggle and network timeout
- Offline voice defaults, runtime directory, binaries, and versions
- Prime-E audiovisual assistant toggles and assets
- Paths to permissions, sandbox, and encryption tools
- LUKS2 encryption parameters and encrypted DNS toggle
- Firewall prompt and packet blocking toggles
- AI model list, default model, manifest path, per-model names/sources/files/access/voice runtimes, switch command
- GGUF model runner path and name
- Media generators and training data path for Prime-1

Practical notes:
- Values can be quoted; inline comments after a space and hash are stripped by the config parser.
- Boolean-like values accept multiple forms (e.g., on/off, true/false, yes/no, 1/0).
- The daemon reports most values through the status endpoint.

Common scenarios:
- Enable/disable internet for built-in apps: set PRIME_AOS_INTERNET to on or off.
- Adjust network timeout: set PRIME_NET_TIMEOUT_MS to desired milliseconds.
- Select Android runtime: set PRIME_ANDROID_RUNTIME to your runtime (e.g., waydroid).
- Configure offline voices: set language defaults and runtime directories/binaries/versions.
- Toggle Prime-E features: enable camera/mic access and avatar assets.
- Manage AI models: define models, default, manifest, per-model metadata, and runner.
- Control firewall prompts and packet blocking: set PRIME_FIREWALL_PROMPT and PRIME_FIREWALL_BLOCK_APP_PACKETS.
- Encryption: choose LUKS2 volume, cipher, KDF, and encrypted DNS.

Validation:
- Use prime-ctl status to verify loaded values.
- Reload configs via prime-ctl reload or SIGHUP to primed.

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [config.c:51-70](file://system/lib/config.c#L51-L70)
- [config.c:227-240](file://system/lib/config.c#L227-L240)
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)

### Configuration Library (config.h and config.c)
The config library provides:
- Loading a key=value file while preserving comments and line order
- Quoted value handling and inline comment stripping
- Typed getters: string, integer, boolean with fallbacks
- In-memory set and atomic write-back preserving formatting

Complexity:
- Parsing is O(n) over lines; lookup is O(k) where k is number of keys.
- Memory grows dynamically; capacity doubles when needed.

Error handling:
- Missing file yields empty config without error.
- Invalid inputs return fallbacks for typed getters.

Usage patterns:
- primed loads platform and firewall configs at startup and on reload.
- prime-ctl does not directly use this library but communicates with primed.

**Section sources**
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)

### Primed Daemon (primed.c)
Responsibilities:
- Owns UNIX domain socket and accepts JSON-line requests
- Loads and reloads platform and firewall configs
- Exposes endpoints: ping, version, status, sysinfo, events, notify, firewall-mode, reload, net-check, net-get, web, contacts, messages, mail, weather, voices
- Integrates with network stack for HTTP fetches using configured timeouts
- Writes status.json and pidfile under the run directory

Key behaviors:
- Status includes hostname, uptime, load averages, CPU count, firewall mode, platform shell and power settings, and battery info if available.
- Firewall mode changes call external prime-firewall binary and persist PRIME_FW_MODE in the firewall config.
- Web fetch uses a fixed timeout internally; errors report offline vs network failure.

Security and robustness:
- Validates firewall modes against allowed set.
- Escapes JSON output to prevent injection.
- Ignores SIGPIPE and handles signals for graceful shutdown/reload.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### CLI Tool (prime-ctl.c)
- Accepts arguments and builds a request string sent to primed’s socket.
- Supports -s to specify socket path.
- Prints daemon responses and returns non-zero on errors.

Typical usage:
- Check status and system info
- Change firewall mode
- Fetch web content
- List and find voices

**Section sources**
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

### Permissions Manifest (permissions.conf)
Defines per-app permissions for storage, camera, microphone, and location. Format: APP <id> storage=<rw|ro|scoped|none> camera=<allow|deny|ask> mic=<allow|deny|ask> location=<allow|deny|ask>.

Examples:
- Camera app allows camera and mic, asks for location.
- Browser asks for camera, mic, and location; scoped storage.
- Vault uses scoped storage and denies sensitive access.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Sandbox Policy (sandbox.conf)
Controls app and Android sandboxing:
- Backend selection (auto, landlock, bubblewrap, unshare)
- Play Store requirement enforcement
- Seccomp default profile
- Read-only root, shared/private tmp dirs
- Privilege escalation prevention
- Resource limits: memory high watermark, CPU weight, PID max
- Environment variable stripping

**Section sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

### Firewall Configuration (prime-firewall.conf)
Sets firewall mode and policies:
- Modes: strict, balanced, audit, panic
- Enforce zero third-party DNS and Unbound-only DNS
- Per-company block toggles
- App request prompts and packet blocking
- Encryption integration flags
- Logging prefixes and dropped packet logging

Integration:
- primed can change PRIME_FW_MODE via the firewall-mode command and persists it.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)

### AI Models and GGUF Runner (models.json and prime.conf)
- models.json lists available models with metadata: id, name, maker, params, quantization, context size, RAM, speed, size, file paths, source files, checksums, runner, architecture, access level, voice runtime, and generators.
- prime.conf sets PRIME_MODELS, PRIME_MODEL_DEFAULT, PRIME_MODEL_MANIFEST, per-model names/sources/files/access/voice runtimes, and PRIME_AOS_RUNNER and PRIME_AOS_RUNNER_NAME.

Media generation:
- PRIME1_GENERATORS enumerates supported generators (image, audio, video).
- Training data path for Prime-1 is specified.

Voice runtimes:
- Each model declares voice runtimes used (piper, sherpa-onnx).

**Section sources**
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [prime.conf:53-76](file://system/etc/prime/prime.conf#L53-L76)

### Voice System Configuration (voices.json and runtime.json)
- voices.json describes installed voices: id, name, language, gender, engine, model/vocoder/tokens, sizes, checksums, sources, runtime binaries per arch, wrapper scripts, and runtime versions.
- runtime.json catalogs available runtimes (piper, sherpa-onnx) with versions, binaries per architecture, wrappers, and sources.

prime.conf ties into voice system:
- Default languages and voice ids
- Runtime directory and wrapper binaries
- Runtime versions

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:16-24](file://system/etc/prime/prime.conf#L16-L24)

### Internet Access Controls and Network Timeouts
- PRIME_AOS_INTERNET toggles internet for Prime AOS and built-in apps.
- PRIME_NET_TIMEOUT_MS sets a timeout for network operations.
- primed performs HTTP GET with a fixed internal timeout and reports offline vs network failures.
- Firewall configuration enforces DNS policies and company blocks.

Operational flow:
- Clients request net-get; primed calls network stack and returns JSON with bytes, title, and body preview.

**Section sources**
- [prime.conf:11-14](file://system/etc/prime/prime.conf#L11-L14)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [prime-firewall.conf:10-26](file://firewall/etc/prime-firewall.conf#L10-L26)

### Permission Management, Sandboxing, and Encryption
- Permissions manifest controls per-app hardware and storage access.
- Sandbox policy enforces isolation, resource limits, and environment hardening.
- Encryption settings in prime.conf select LUKS2, volume, cipher, KDF, and encrypted DNS.
- Firewall config mirrors encryption flags and logging.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [prime.conf:36-47](file://system/etc/prime/prime.conf#L36-L47)
- [prime-firewall.conf:27-38](file://firewall/etc/prime-firewall.conf#L27-L38)

## Dependency Analysis
The following diagram shows how components depend on each other during typical operations.

```mermaid
graph LR
PCFG["prime.conf"] --> PIMD["primed"]
FCFG["prime-firewall.conf"] --> PIMD
PERM["permissions.conf"] --> PIMD
SBX["sandbox.conf"] --> PIMD
MJSON["models.json"] --> PIMD
VJSON["voices.json"] --> PIMD
RJSON["runtime.json"] --> PIMD
CTL["prime-ctl"] --> PIMD
PIMD --> NET["Network stack"]
PIMD --> FW["prime-firewall"]
```

**Diagram sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Performance Considerations
- Network timeouts: tune PRIME_NET_TIMEOUT_MS to balance responsiveness and reliability.
- Model selection: larger models increase RAM usage and reduce token throughput; choose quantization and context size appropriate for device capabilities.
- Voice runtimes: ensure correct binaries and versions for target architecture to avoid overhead or failures.
- Firewall mode: strict mode may introduce latency due to operator prompts; balanced or audit modes can improve UX while maintaining security.
- Sandbox limits: adjust SANDBOX_MEMORY_HIGH_MB and SANDBOX_PIDS_MAX to match workload characteristics.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- primed not reachable:
  - Verify socket exists and primed is running.
  - Use prime-ctl with explicit -s path if custom socket.
- Status missing expected fields:
  - Ensure prime.conf has required keys; check quotes and inline comments.
  - Reload configs via prime-ctl reload or send SIGHUP to primed.
- Firewall mode change fails:
  - Confirm prime-firewall binary exists and executable.
  - Validate mode is one of strict, balanced, audit, panic.
- Web fetch offline or blocked:
  - Check PRIME_AOS_INTERNET and firewall policies.
  - Inspect LOG_DROPPED_PACKETS and log prefixes in prime-firewall.conf.
- Voices not found:
  - Verify PRIME_VOICE_RUNTIME_DIR and wrapper binaries exist.
  - Check voices.json entries and runtime.json versions.
- Models not loading:
  - Confirm PRIME_MODEL_MANIFEST points to valid models.json.
  - Ensure model files exist at specified paths and have correct checksums.

Validation steps:
- Run prime-ctl status to inspect platform and firewall state.
- Use prime-ctl sysinfo to confirm system metrics.
- Test network connectivity with prime-ctl net-check and prime-ctl net-get.
- List and find voices with prime-ctl voices list and voices find.

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

## Conclusion
prime.conf is the cornerstone of Prime platform configuration, coordinating device identity, shell integration, power management, Android runtime, internet access, voice systems, AI models, media generation, permissions, sandboxing, and encryption. The primed daemon consumes these settings, exposes them via a stable IPC interface, and orchestrates interactions with the firewall, network stack, and voice/model runtimes. By understanding the relationships among prime.conf, permissions.conf, sandbox.conf, prime-firewall.conf, and the model/voice manifests, operators can tailor the platform for performance, privacy, and user experience while maintaining robust security posture.

[No sources needed since this section summarizes without analyzing specific files]