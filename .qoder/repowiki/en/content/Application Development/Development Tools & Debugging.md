# Development Tools & Debugging

<cite>
**Referenced Files in This Document**
- [scripts/check-errors.sh](file://scripts/check-errors.sh)
- [scripts/check-errors.mjs](file://scripts/check-errors.mjs)
- [tests/test-system.sh](file://tests/test-system.sh)
- [tests/test-firewall.sh](file://tests/test-firewall.sh)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
- [scripts/compile-all.sh](file://scripts/compile-all.sh)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/run-qemu.sh](file://scripts/run-qemu.sh)
- [scripts/setup-compiler.ps1](file://scripts/setup-compiler.ps1)
- [system/Makefile](file://system/Makefile)
- [ui/README.md](file://ui/README.md)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
- [system/lib/common.c](file://system/lib/common.c)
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
10. [Appendices](#appendices)

## Introduction
This document provides comprehensive development tools and debugging guidance for Prime OS application development. It explains how to use static analysis and runtime verification scripts, the testing framework for system integration, and practical debugging techniques for QML components, C libraries, and system services. It also covers logging strategies, log analysis methods, performance profiling tips, environment setup, code review practices, and continuous integration workflows across the Prime OS ecosystem.

## Project Structure
Prime OS organizes development utilities under scripts and tests:
- Static checks and error detection are implemented via shell and Node-based scripts.
- System layer tests build and exercise core daemons and IPC behavior.
- Firewall tests validate generated blocklists and nftables syntax.
- A PowerShell verification suite asserts project integrity and feature wiring.
- Build and run scripts support cross-compilation, ISO creation, and QEMU execution.

```mermaid
graph TB
subgraph "Development Scripts"
CE_S["check-errors.sh"]
CE_M["check-errors.mjs"]
CA["compile-all.sh"]
BO["build-os.sh"]
RQ["run-qemu.sh"]
SC["setup-compiler.ps1"]
end
subgraph "Tests"
TS["test-system.sh"]
TF["test-firewall.sh"]
VP["verify-prime-os.ps1"]
end
subgraph "System Build"
SM["system/Makefile"]
end
CE_S --> CE_M
CE_S --> TS
CE_S --> TF
CE_S --> VP
CA --> SM
BO --> SM
RQ --> BO
SC --> CA
```

**Diagram sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

## Core Components
- Error checking pipeline: Shell script orchestrates syntax checks and delegates to a Node-based static analyzer for C, QML, JSON, HTML scripts, and voice assets.
- System integration test: Builds core libraries and daemons, starts primed, validates IPC protocol, DNS guard behavior, and cleanup on shutdown.
- Firewall verification: Generates Unbound and nftables blocklists, validates configuration constraints, and optionally checks nftables syntax.
- Cross-platform verification: PowerShell suite asserts presence and correctness of critical files, kernel fragments, firewall rules, UI wiring, and offline voices.
- Build and run tooling: Portable compiler setup, full cross-compilation, OS image building, and QEMU booting.

**Section sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

## Architecture Overview
The development toolchain integrates static analysis, unit/integration tests, and build/run automation into a cohesive workflow. The shell entrypoint performs shell syntax checks and invokes the Node-based analyzer; tests compile and execute system daemons; build scripts produce images; and QEMU boots them for interactive validation.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Shell as "check-errors.sh"
participant Node as "check-errors.mjs"
participant TestSys as "test-system.sh"
participant TestFW as "test-firewall.sh"
participant Verify as "verify-prime-os.ps1"
participant Build as "build-os.sh / compile-all.sh"
participant QEMU as "run-qemu.sh"
Dev->>Shell : Run static checks
Shell->>Node : Execute C/QML/JSON/voice checks
Node-->>Shell : Exit code (pass/fail)
Shell-->>Dev : Aggregate results
Dev->>TestSys : Build and test system layer
TestSys-->>Dev : Protocol and DNS guard results
Dev->>TestFW : Generate and verify firewall lists
TestFW-->>Dev : Blocklist and nft syntax results
Dev->>Verify : Assert project integrity
Verify-->>Dev : Feature wiring assertions
Dev->>Build : Build OS image or cross-compile
Build-->>Dev : Artifacts (ISO, binaries)
Dev->>QEMU : Boot ISO in emulator
QEMU-->>Dev : Interactive session
```

**Diagram sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

## Detailed Component Analysis

### Static Error Checking with check-errors.sh and check-errors.mjs
- Purpose: Validate shell scripts, C headers/sources, QML files, JSON manifests, preview HTML scripts, and offline voice assets.
- Workflow:
  - Shell script scans scripts/tests/dualboot for shell syntax errors using bash -n.
  - If Bun is available, it runs the Node-based analyzer to perform deeper checks.
  - The Node script walks directories, strips comments/literals for C/QML brace balance, parses JSON, evaluates embedded scripts, and verifies voice file presence and sizes.
- Usage:
  - Run from repository root: `bash scripts/check-errors.sh`
  - Ensure Bun is installed or set FREEBUFF_BUN to a valid Bun executable path.

```mermaid
flowchart TD
Start(["Start check-errors.sh"]) --> ScanShell["Scan shell scripts<br/>bash -n"]
ScanShell --> FoundBun{"Bun available?"}
FoundBun --> |Yes| RunNode["Run check-errors.mjs"]
FoundBun --> |No| SkipNode["Skip C/QML/JS/voice checks"]
RunNode --> AnalyzeC["Strip C comments/literals<br/>Check braces and TODO/FIXME"]
AnalyzeC --> AnalyzeQML["Walk ui/*.qml<br/>Check brace balance"]
AnalyzeQML --> AnalyzeJSON["Parse JSON manifests"]
AnalyzeJSON --> AnalyzeHTML["Extract <script> blocks<br/>Evaluate syntax"]
AnalyzeHTML --> CheckVoices["Verify voice files exist and size thresholds"]
CheckVoices --> Report["Report pass/fail counts"]
SkipNode --> Report
Report --> End(["Exit with status"])
```

**Diagram sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

**Section sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

### System Integration Testing with test-system.sh
- Purpose: Build system libraries and services, start primed, validate IPC protocol, DNS guard behavior, and ensure clean shutdown.
- Key steps:
  - Detects C compiler; builds libs and daemons into a temporary directory.
  - Starts primed with a temporary socket and config files.
  - Verifies primed creates its socket, responds to status/sysinfo, writes pid/status files, handles unknown commands and invalid modes.
  - Exercises prime-dnsguard to restore loopback resolver and report blocked third-party DNS events.
  - Cleans up server process and verifies socket removal.

```mermaid
sequenceDiagram
participant T as "test-system.sh"
participant M as "system/Makefile"
participant P as "primed"
participant C as "prime-ctl"
participant D as "prime-dnsguard"
T->>M : make all (libs + daemons)
T->>P : start with -s sock -c conf -f fwconf
T->>T : wait for socket
T->>C : status -> verify service/mode/power
T->>C : sysinfo -> verify memory/load
T->>C : notify -> verify event ring
T->>C : unknown/bad mode -> verify refusal
T->>D : run dnsguard with resolv.conf
T->>T : verify loopback and blocked DNS entries
T->>P : kill server
T->>T : verify socket removed
```

**Diagram sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

### Firewall Verification with test-firewall.sh
- Purpose: Generate Unbound and nftables blocklists, assert no third-party forward-zone in unbound.conf, and validate generated rule sets.
- Steps:
  - Runs build-lists.sh to generate blocklists.
  - Checks generated files exist and contain expected entries.
  - Optionally validates nftables syntax if nft is available.

```mermaid
flowchart TD
Start(["Start test-firewall.sh"]) --> Gen["Generate blocklists"]
Gen --> Exists{"Generated files exist?"}
Exists --> |No| Fail["Fail: missing generated files"]
Exists --> |Yes| Conf["Assert unbound.conf has no forward-zone"]
Conf --> Rules["Assert expected entries in generated rules"]
Rules --> Nft{"nft available?"}
Nft --> |Yes| Syntax["Validate nft syntax"]
Nft --> |No| Pass["Pass without nft check"]
Syntax --> Pass
Pass --> End(["Exit success"])
Fail --> End
```

**Diagram sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Cross-Platform Verification Suite with verify-prime-os.ps1
- Purpose: Assert presence and correctness of critical project files, kernel fragments, firewall rules, UI wiring, offline voices, and integration points.
- Highlights:
  - Validates required files across UI, system, firewall, dual-boot, and docs.
  - Checks OS identity, kernel features, DNS hardening, and company/DNS list parsing.
  - Ensures QML brace balance, preview HTML completeness, app wiring, encryption settings, keyboard behavior, zoom gestures, and documentation references.
  - Executes check-errors.sh and reports results.

```mermaid
flowchart TD
VStart(["Start verify-prime-os.ps1"]) --> Files["Assert required files exist"]
Files --> Identity["Assert OS identity and defconfig"]
Identity --> Kernel["Assert kernel fragment features"]
Kernel --> DNS["Assert resolv.conf and unbound hardening"]
DNS --> Lists["Assert company/DNS list parsing"]
Lists --> QML["Assert QML brace balance"]
QML --> Preview["Assert preview HTML completeness"]
Preview --> Apps["Assert app wiring and behaviors"]
Apps --> Voices["Assert offline voices and manifests"]
Voices --> Errors["Run check-errors.sh"]
Errors --> VEnd(["Results summary"])
```

**Diagram sources**
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)

**Section sources**
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

### Build and Run Tooling
- Portable compiler setup: Installs Zig locally without admin rights and supports cross-compilation for ARM64 and x86_64 targets.
- Full cross-compilation: Compiles shared libraries and static daemons for both targets, producing ELF artifacts and symlinks.
- OS image builder: Fetches latest kernel, downloads Buildroot if needed, configures defconfigs, injects kernel version, and builds kernel/rootfs/ISO.
- QEMU runner: Boots the generated ISO with sensible defaults for memory, CPU, display, and networking.

```mermaid
flowchart TD
Setup(["setup-compiler.ps1"]) --> Zig["Install Zig locally"]
Zig --> CompileAll["compile-all.sh"]
CompileAll --> Libs["Build libprime-* shared libs"]
Libs --> Daemons["Build primed, prime-ctl, prime-dnsguard, prime-drivers"]
Daemons --> Bootmenu["Build prime-bootmenu"]
Bootmenu --> Artifacts["ELF outputs per target"]
BuildOS["build-os.sh"] --> Kernel["Fetch latest kernel"]
Kernel --> BR["Download/configure Buildroot"]
BR --> Def["Configure defconfigs"]
Def --> Image["Build kernel/rootfs/ISO"]
RunQEMU["run-qemu.sh"] --> Boot["Boot ISO in QEMU"]
```

**Diagram sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

**Section sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

## Dependency Analysis
- check-errors.sh depends on Bash and optionally Bun; it delegates to check-errors.mjs for deep static analysis.
- check-errors.mjs uses Node fs/path/url modules to walk directories and analyze files.
- test-system.sh depends on a C compiler and invokes system/Makefile to build libraries and daemons.
- test-firewall.sh depends on firewall/lists/build-lists.sh and optionally nft.
- verify-prime-os.ps1 asserts many files and runs check-errors.sh.
- compile-all.sh depends on Zig and produces cross-target artifacts.
- build-os.sh depends on curl, tar, sed, and Make to orchestrate Buildroot.
- run-qemu.sh depends on qemu-system-x86_64.

```mermaid
graph LR
CE_S["check-errors.sh"] --> CE_M["check-errors.mjs"]
CE_S --> TS["test-system.sh"]
CE_S --> TF["test-firewall.sh"]
CE_S --> VP["verify-prime-os.ps1"]
TS --> SM["system/Makefile"]
TF --> BL["firewall/lists/build-lists.sh"]
CA["compile-all.sh"] --> Z["Zig"]
BO["build-os.sh"] --> BR["Buildroot"]
RQ["run-qemu.sh"] --> Q["qemu-system-x86_64"]
```

**Diagram sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

**Section sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

## Performance Considerations
- Static analysis:
  - Prefer running check-errors.sh early in CI to catch issues before heavy builds.
  - Use Bun for faster JS execution when available; otherwise, skip non-critical checks to reduce CI time.
- System tests:
  - Build once and reuse artifacts where possible; avoid repeated full rebuilds by caching build directories.
  - Limit parallelism during daemon startup to avoid flaky timing in socket readiness checks.
- Firewall tests:
  - Cache generated blocklists to avoid regenerating large lists on every run.
- Build and run:
  - Use multi-core compilation flags (-j$(nproc)) for faster builds.
  - Keep QEMU resources modest (2 vCPU, 2GB RAM) for quick iteration; increase for heavier workloads.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- No C compiler found in test-system.sh:
  - Install a Linux toolchain or set CC to an available compiler.
- Primed does not create socket:
  - Inspect primed.log output; verify config paths and permissions.
- DNS guard not restoring loopback:
  - Ensure resolv.conf contains only loopback nameserver; verify generated blocklists.
- nft syntax errors:
  - Validate generated nftables rules with nft -c -f; fix CIDR/domain entries in lists.
- Preview HTML script errors:
  - Serve project root folder; ensure JavaScript blocks parse correctly.
- Camera/Mic denied in preview:
  - Use http://127.0.0.1 or https; grant browser permissions.
- Split APK install failures:
  - Use adb install-multiple with base.apk and split_config.*.apk files.
- Dual-boot loops back to Android:
  - Safe mode after 3 failed boots; inspect logs and re-flash stock images.

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Conclusion
Prime OS provides a robust development toolkit that integrates static analysis, system integration tests, firewall verification, and cross-platform assertions. By leveraging check-errors.sh and check-errors.mjs, running test-system.sh and test-firewall.sh, and executing verify-prime-os.ps1, developers can maintain high code quality and system reliability. Build and run scripts streamline cross-compilation, image creation, and emulation, while logging utilities and troubleshooting guides help diagnose issues efficiently. Adopting these practices ensures consistent, secure, and performant development across the Prime OS ecosystem.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Logging Strategies and Log Analysis
- C library logging:
  - Use prime_log_open, prime_log_set_level, and prime_log_msg to emit structured logs to stderr or syslog.
  - Configure log levels (debug/info/warn/error) and identifiers per component.
- Daemon logs:
  - primed writes logs to stdout/stderr when started directly; capture to files for analysis.
  - systemd units can be inspected with journalctl for service-level logs.
- Event ring:
  - Use prime-ctl events to retrieve recent notifications and blocks emitted by primed and dnsguard.

**Section sources**
- [system/lib/common.c:1-115](file://system/lib/common.c#L1-L115)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)

### QML Debugging Techniques
- Browser preview:
  - Serve project root and open preview/index.html in Chrome/Edge for live debugging.
  - Use browser devtools to inspect DOM, network requests, and console errors.
- Qt/QML shell:
  - Run main.qml via PySide6 or Qt6 qmlviewer; enable verbose logging and breakpoints in QML.
- Gesture and UI wiring:
  - Validate launcher, switcher, lock screen, and keyboard components against verify-prime-os.ps1 assertions.

**Section sources**
- [ui/README.md:1-16](file://ui/README.md#L1-L16)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:226-249](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L226-L249)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

### C Library and System Service Debugging
- Build with debug symbols:
  - Ensure -g is included in CFLAGS; inspect binaries with readelf/objdump.
- IPC protocol:
  - Use prime-ctl status/sysinfo/events to validate primed responses and event flow.
- DNS guard:
  - Start prime-dnsguard with a temporary resolv.conf; verify loopback restoration and blocked entries.

**Section sources**
- [system/Makefile:1-128](file://system/Makefile#L1-L128)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)

### Continuous Integration Guidelines
- Pre-commit hooks:
  - Run check-errors.sh to enforce shell/C/QML/JSON/voice checks.
- CI pipeline stages:
  - Stage 1: Static checks (check-errors.sh).
  - Stage 2: System tests (test-system.sh).
  - Stage 3: Firewall tests (test-firewall.sh).
  - Stage 4: Cross-platform verification (verify-prime-os.ps1).
  - Stage 5: Build artifacts (build-os.sh, compile-all.sh).
- Reporting:
  - Capture logs from primed and dnsguard; archive test outputs and generated blocklists.

[No sources needed since this section provides general guidance]