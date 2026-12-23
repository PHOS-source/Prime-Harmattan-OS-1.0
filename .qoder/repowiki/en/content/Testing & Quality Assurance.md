# Testing & Quality Assurance

<cite>
**Referenced Files in This Document**
- [tests/test-system.sh](file://tests/test-system.sh)
- [tests/test-firewall.sh](file://tests/test-firewall.sh)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
- [scripts/check-errors.sh](file://scripts/check-errors.sh)
- [scripts/check-errors.mjs](file://scripts/check-errors.mjs)
- [Makefile](file://Makefile)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [firewall/lists/build-lists.sh](file://firewall/lists/build-lists.sh)
- [system/Makefile](file://system/Makefile)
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
This document describes the testing and quality assurance strategy for Prime Harmattan OS. It covers automated system tests, firewall validation, Windows-based verification, static error checking, and guidance for unit, integration, end-to-end, performance, memory leak detection, security validation, continuous integration, debugging, and troubleshooting across platforms and hardware configurations.

## Project Structure
The repository provides a focused test surface:
- System layer tests that build and exercise core daemons over a temporary Unix domain socket.
- Firewall validation that generates and validates Unbound and nftables artifacts.
- A comprehensive PowerShell verification suite that asserts file presence, configuration correctness, UI wiring, and static checks.
- Static error checking for shell scripts, C/QML/JS syntax, JSON validity, and offline voice assets.

```mermaid
graph TB
A["Root Makefile"] --> B["test-system target"]
A --> C["test-firewall target"]
B --> D["tests/test-system.sh"]
C --> E["tests/test-firewall.sh"]
F["tests/verify-prime-os.ps1"] --> G["scripts/check-errors.sh"]
G --> H["scripts/check-errors.mjs"]
E --> I["firewall/lists/build-lists.sh"]
I --> J["firewall/etc/prime-firewall.conf"]
D --> K["system/Makefile"]
```

**Diagram sources**
- [Makefile:37-50](file://Makefile#L37-L50)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)

## Core Components
- System layer test: builds shared libraries and services, starts primed on a temporary socket, exercises prime-ctl commands, validates DNS guard behavior, and ensures clean shutdown.
- Firewall validation: regenerates blocklists from source lists and configuration, verifies generated artifacts, and optionally validates nftables syntax.
- Windows verification suite: asserts required files exist, validates OS identity, kernel fragments, firewall rules, QML brace balance, preview HTML features, app wiring, encryption settings, keyboard behavior, and more; also runs static checks.
- Static error checker: validates shell scripts, then delegates to a Node/Bun script that checks C headers/sources, QML braces, JSON files, preview HTML script syntax, and offline voice asset sizes.

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

## Architecture Overview
The testing architecture is layered:
- Build-time and pre-run validations ensure correct configuration and generated artifacts.
- Runtime tests start real binaries and validate IPC, DNS guard behavior, and lifecycle management.
- Cross-platform verification enforces structural and behavioral contracts across UI, system, and firewall layers.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant MK as "Root Makefile"
participant TS as "tests/test-system.sh"
participant SM as "system/Makefile"
participant PD as "primed daemon"
participant CTL as "prime-ctl client"
participant DG as "prime-dnsguard"
Dev->>MK : make test-system
MK->>TS : bash tests/test-system.sh
TS->>SM : make -C system all
SM-->>TS : built libs and binaries
TS->>PD : start with temp socket + configs
TS->>CTL : status/sysinfo/notify/events
CTL-->>TS : JSON responses
TS->>DG : run with resolv.conf + socket
DG-->>TS : modified resolv.conf + events
TS->>PD : kill process
TS-->>Dev : PASS/FAIL summary
```

**Diagram sources**
- [Makefile:37-38](file://Makefile#L37-L38)
- [tests/test-system.sh:44-118](file://tests/test-system.sh#L44-L118)
- [system/Makefile:36-74](file://system/Makefile#L36-L74)

## Detailed Component Analysis

### System Layer Test (tests/test-system.sh)
Purpose:
- Build system libraries and services.
- Start primed with a temporary Unix domain socket and minimal config.
- Validate primed protocol via prime-ctl: status, sysinfo, notify, events, and error handling.
- Validate DNS guard behavior: loopback resolver restoration, third-party DNS removal, event reporting.
- Ensure clean shutdown removes the socket.

Key behaviors:
- Uses a temporary directory and traps cleanup to remove artifacts and stop processes.
- Builds with an explicit CC and BUILD path, sets LD_LIBRARY_PATH, and writes fw.conf and prime.conf.
- Polls for the socket creation before proceeding.
- Verifies status includes service name, mode, power setting, and that pid/status files are written.
- Validates unknown commands and invalid firewall modes are rejected.
- Runs prime-dnsguard once to modify resolv.conf and verify events.
- Confirms the socket is removed after primed exits.

```mermaid
flowchart TD
Start(["Start test"]) --> Build["Build libs and services"]
Build --> Launch["Launch primed with temp socket + configs"]
Launch --> WaitSock{"Socket exists?"}
WaitSock --> |No| FailSock["Fail: no socket"]
WaitSock --> |Yes| Protocol["Run prime-ctl status/sysinfo/notify/events"]
Protocol --> Errors["Validate error paths"]
Errors --> DNSGuard["Run prime-dnsguard with resolv.conf"]
DNSGuard --> VerifyDNS["Check resolv.conf and events"]
VerifyDNS --> Shutdown["Kill primed and wait"]
Shutdown --> Cleanup["Verify socket removed"]
Cleanup --> End(["Exit with PASS/FAIL"])
FailSock --> End
```

**Diagram sources**
- [tests/test-system.sh:17-118](file://tests/test-system.sh#L17-L118)

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)

### Firewall Validation (tests/test-firewall.sh)
Purpose:
- Generate Unbound and nftables blocklists from source lists and configuration.
- Assert generated files exist and contain expected entries.
- Ensure unbound.conf does not configure third-party forward-zone.
- Optionally validate nftables syntax if nft is available.

Key behaviors:
- Invokes build-lists.sh to produce generated artifacts.
- Checks for specific local-zone entries and CIDR blocks in generated outputs.
- Enforces no forward-zone directives in unbound.conf.
- Uses nft -c to validate syntax when available.

```mermaid
flowchart TD
StartFW(["Start firewall test"]) --> Gen["Generate blocklists"]
Gen --> CheckFiles{"Generated files exist?"}
CheckFiles --> |No| FailGen["Fail: missing generated files"]
CheckFiles --> |Yes| CheckUnbound["Assert no forward-zone in unbound.conf"]
CheckUnbound --> CheckEntries["Assert expected local-zone and CIDR entries"]
CheckEntries --> NftCheck{"nft available?"}
NftCheck --> |Yes| Syntax["nft -c validate syntax"]
NftCheck --> |No| SkipNft["Skip nft check"]
Syntax --> Pass(["PASS"])
SkipNft --> Pass
FailGen --> Exit(["Exit 1"])
```

**Diagram sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Windows Verification Suite (tests/verify-prime-os.ps1)
Purpose:
- Comprehensive cross-cutting verification executed on Windows/PowerShell.
- Asserts required files exist, OS identity, kernel fragments, firewall rules, QML brace balance, preview HTML features, app wiring, encryption settings, keyboard behavior, and more.
- Executes static checks by invoking scripts/check-errors.sh.

Key behaviors:
- Defines an Assert-Check helper that counts pass/fail and prints colored output.
- Validates OS identity in os-release and defconfig.
- Ensures kernel fragments enable required features (nftables, DRM/KMS, touchscreen, hardening).
- Locks resolv.conf to loopback and enforces Unbound direct recursion without forward-zone.
- Validates nftables anti-DNS-leak rules and corporate CIDR drops.
- Parses company and third-party DNS lists, ensuring valid DOMAIN/CIDR entries and minimum counts.
- Simulates list compilation expectations for trackers and allowed domains.
- Checks QML brace balance and preview HTML completeness.
- Verifies Prime AOS integration, ARM64 Android defconfig, dual-boot components, system libraries, voice assets, systemd units, and packaging.
- Validates UI features: lock screen, notch, always-on display control, open applications, browser, terminal, battery saver, shutdown animation, boot animation, media generation, briefing, firewall prompts, encryption, keyboard, zoom gestures, docs, Play Store sandboxing, maps, notifications, theme qmldir.
- Finally runs scripts/check-errors.sh and reports results.

```mermaid
flowchart TD
StartPS(["Start verify-prime-os.ps1"]) --> Files["Assert required files exist"]
Files --> Identity["Assert OS identity and defconfig"]
Identity --> Kernel["Assert kernel fragment features"]
Kernel --> Resolv["Assert resolv.conf locked to loopback"]
Resolv --> Unbound["Assert Unbound direct recursion"]
Unbound --> NFT["Assert nftables rules"]
NFT --> Lists["Parse and validate lists"]
Lists --> QML["Check QML brace balance"]
QML --> Preview["Validate preview HTML features"]
Preview --> Apps["Verify app wiring and features"]
Apps --> Voice["Validate voice assets and manifest"]
Voice --> Static["Run scripts/check-errors.sh"]
Static --> Results["Print PASS/FAIL summary"]
```

**Diagram sources**
- [tests/verify-prime-os.ps1:8-23](file://tests/verify-prime-os.ps1#L8-L23)
- [tests/verify-prime-os.ps1:127-790](file://tests/verify-prime-os.ps1#L127-L790)

**Section sources**
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

### Static Error Checking (scripts/check-errors.sh and scripts/check-errors.mjs)
Purpose:
- Validate shell scripts syntax across scripts, tests, and dualboot directories.
- Delegate to a Node/Bun script for C/QML/JS/JSON and offline voice asset checks.

Key behaviors:
- Iterates shell scripts and uses bash -n to validate syntax.
- Detects Bun runtime and invokes scripts/check-errors.mjs.
- The MJS module walks system and dualboot C/H files, strips comments and literals, and checks bracket balance and TODO/FIXME markers.
- Validates QML brace balance.
- Parses specific JSON files for validity.
- Extracts and compiles <script> blocks from preview/index.html to catch reference errors at parse time.
- Verifies offline voice files exist and meet minimum size thresholds.

```mermaid
flowchart TD
StartSE(["Start check-errors.sh"]) --> Shell["Validate shell scripts"]
Shell --> Bun{"Bun available?"}
Bun --> |Yes| RunMJS["Run check-errors.mjs"]
Bun --> |No| SkipMJS["Skip C/QML/JS/voice checks"]
RunMJS --> CQML["Check C/H and QML braces"]
CQML --> JSON["Validate JSON files"]
JSON --> HTML["Compile preview HTML scripts"]
HTML --> Voices["Check offline voices sizes"]
Voices --> Summary["Report pass/fail"]
SkipMJS --> Summary
```

**Diagram sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

**Section sources**
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

## Dependency Analysis
Testing dependencies and relationships:
- Root Makefile exposes test targets that invoke shell scripts.
- test-system depends on system/Makefile to build libraries and binaries.
- test-firewall depends on firewall/lists/build-lists.sh and optional nft binary.
- verify-prime-os.ps1 orchestrates many assertions and calls scripts/check-errors.sh.
- scripts/check-errors.sh delegates to scripts/check-errors.mjs when Bun is available.
- Firewall configuration influences generated artifacts validated by tests.

```mermaid
graph LR
MK["Makefile"] --> T1["tests/test-system.sh"]
MK --> T2["tests/test-firewall.sh"]
T1 --> SM["system/Makefile"]
T2 --> BL["firewall/lists/build-lists.sh"]
BL --> FC["firewall/etc/prime-firewall.conf"]
VP["tests/verify-prime-os.ps1"] --> CE["scripts/check-errors.sh"]
CE --> CM["scripts/check-errors.mjs"]
```

**Diagram sources**
- [Makefile:37-50](file://Makefile#L37-L50)
- [tests/test-system.sh:44-118](file://tests/test-system.sh#L44-L118)
- [tests/test-firewall.sh:8-29](file://tests/test-firewall.sh#L8-L29)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [tests/verify-prime-os.ps1:452-457](file://tests/verify-prime-os.ps1#L452-L457)
- [scripts/check-errors.sh:23-37](file://scripts/check-errors.sh#L23-L37)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [scripts/check-errors.sh:1-46](file://scripts/check-errors.sh#L1-L46)
- [scripts/check-errors.mjs:1-104](file://scripts/check-errors.mjs#L1-L104)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Performance Considerations
- System layer test performs a bounded poll for socket creation and short sleeps; avoid increasing timeouts excessively to keep CI fast.
- Firewall validation regenerates blocklists; consider caching generated artifacts between runs to reduce I/O.
- Static checks walk large trees; exclude noisy directories (already done for node_modules/out/.freebuff) and consider parallelization for very large repositories.
- For performance regression testing, add benchmarks around network checks, sysinfo collection, and voice model loading where applicable.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing C compiler: test-system.sh skips gracefully when cc is unavailable; install a Linux toolchain or set CC explicitly.
- primed socket not created: inspect primed.log captured in the temp directory; ensure config files are writable and paths are correct.
- DNS guard not modifying resolv.conf: verify resolv.conf contains only loopback nameserver and that the socket path is accessible to prime-dnsguard.
- Firewall validation failures: confirm build-lists.sh ran successfully and generated files exist; check unbound.conf for forbidden forward-zone directives; ensure nft is installed if validating syntax.
- PowerShell verification failures: review the printed assertion messages; ensure required files exist and match expected patterns; run scripts/check-errors.sh manually to isolate static check failures.
- Static check failures due to missing Bun: install Bun or provide FREEBUFF_BUN pointing to a working Bun executable; otherwise the C/QML/JS/voice checks will be skipped and reported as failed groups.

**Section sources**
- [tests/test-system.sh:12-15](file://tests/test-system.sh#L12-L15)
- [tests/test-system.sh:57-68](file://tests/test-system.sh#L57-L68)
- [tests/test-firewall.sh:8-29](file://tests/test-firewall.sh#L8-L29)
- [scripts/check-errors.sh:23-37](file://scripts/check-errors.sh#L23-L37)
- [tests/verify-prime-os.ps1:452-457](file://tests/verify-prime-os.ps1#L452-L457)

## Conclusion
Prime Harmattan OS employs a pragmatic, layered testing approach:
- Build-time and configuration validation ensure correctness early.
- Runtime tests exercise real daemons and IPC pathways.
- Cross-platform verification enforces structural and behavioral contracts across UI, system, and firewall layers.
- Static checks maintain code quality across multiple languages and assets.
Adopting these tests in CI and extending them with performance, memory leak detection, and security validation will strengthen reliability and safety across platforms and hardware configurations.

[No sources needed since this section summarizes without analyzing specific files]