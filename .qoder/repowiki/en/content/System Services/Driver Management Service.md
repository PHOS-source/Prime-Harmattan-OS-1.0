# Driver Management Service

<cite>
**Referenced Files in This Document**
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [Makefile](file://system/Makefile)
- [compile-all.sh](file://scripts/compile-all.sh)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
- [README.md](file://system/README.md)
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
9. [Security Considerations](#security-considerations)
10. [Conclusion](#conclusion)

## Introduction
The prime-drivers service is a lightweight, read-only driver and file system auditor for Prime Harmattan OS. It does not load or unload kernel modules itself; instead, it validates the presence of required drivers and file systems by inspecting kernel interfaces such as /sys/module, /proc/filesystems, and /sys/class. Its primary role is to ensure that the running kernel configuration matches the expected manifest so that boot scripts and tests can fail fast when critical components are missing.

This document explains:
- The drivers.conf configuration format and supported driver kinds
- How the service enumerates and validates drivers
- How it integrates with build and runtime tooling
- Practical troubleshooting, performance tips, and security considerations

## Project Structure
The driver management capability centers around a single C utility and a declarative configuration file:
- Configuration: system/etc/prime/drivers.conf
- Implementation: system/daemons/prime-drivers.c
- Build integration: system/Makefile and scripts/compile-all.sh
- Related platform configuration files: system/etc/prime/prime.conf and system/etc/prime/permissions.conf

```mermaid
graph TB
A["drivers.conf<br/>Declarative driver manifest"] --> B["prime-drivers.c<br/>Driver auditor CLI"]
B --> C["/proc/filesystems<br/>File system support"]
B --> D["/sys/module<br/>Kernel module presence"]
B --> E["/sys/class<br/>Device class presence"]
B --> F["/proc/modules<br/>Loaded modules listing"]
G["system/Makefile<br/>Build prime-drivers"] --> B
H["scripts/compile-all.sh<br/>Cross-build orchestration"] --> G
I["system/etc/prime/prime.conf<br/>Platform config"] -.-> B
J["system/etc/prime/permissions.conf<br/>App permissions"] -.-> B
```

**Diagram sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

## Core Components
- drivers.conf: Declarative manifest describing required and optional drivers and file systems. Each entry declares kind (fs, module, class), name, requirement level, and description.
- prime-drivers.c: Command-line utility that reads drivers.conf and checks kernel state via /proc and /sys. Supports list, check, and modules commands.
- Makefile and compile-all.sh: Build entries that compile prime-drivers into the target rootfs and integrate it into cross-compilation workflows.

Key responsibilities:
- Parse drivers.conf safely and robustly
- Validate presence of file systems, kernel modules, and device classes
- Provide machine-readable JSON output for automation
- Exit non-zero on missing required drivers to signal boot/test failures

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-drivers.c:61-116](file://system/daemons/prime-drivers.c#L61-L116)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

## Architecture Overview
The service follows a simple audit architecture:
- Input: drivers.conf manifest
- Kernel inspection: /proc/filesystems, /sys/module, /sys/class, /proc/modules
- Output: human-readable status or JSON for automation
- Exit code: 0 if all required drivers present, 1 otherwise

```mermaid
sequenceDiagram
participant User as "User or Script"
participant CLI as "prime-drivers"
participant Conf as "drivers.conf"
participant ProcFS as "/proc/filesystems"
participant SysMod as "/sys/module"
participant SysClass as "/sys/class"
participant ProcMods as "/proc/modules"
User->>CLI : run command (list|check|modules)
CLI->>Conf : load_config()
alt list or check
loop For each driver entry
CLI->>ProcFS : file_has_word(name)
CLI->>SysMod : path_exists(name)
CLI->>SysClass : path_exists(name)
end
CLI-->>User : print status or JSON
else modules
CLI->>ProcMods : enumerate loaded modules
CLI-->>User : print module names
end
alt check mode
CLI-->>User : exit 0 if all required present, else exit 1
end
```

**Diagram sources**
- [prime-drivers.c:61-116](file://system/daemons/prime-drivers.c#L61-L116)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

## Detailed Component Analysis

### Configuration Format: drivers.conf
The manifest uses a simple line-based format:
- DRIVER <kind> <name> <required|optional> <description>
- Supported kinds:
  - fs: File system support checked in /proc/filesystems and optionally /sys/module/<name>
  - module: Kernel module presence checked in /sys/module/<name>
  - class: Device class presence checked in /sys/class/<name>

Examples include storage controllers, graphics stacks, input devices, networking, audio, and power supply classes. Optional entries allow flexibility across hardware profiles.

```mermaid
flowchart TD
Start(["Read drivers.conf"]) --> Parse["Parse each line:<br/>DRIVER kind name required desc"]
Parse --> Kind{"Kind?"}
Kind --> |fs| CheckFS["Check /proc/filesystems for name"]
CheckFS --> FSModule["Optionally check /sys/module/name"]
FSModule --> Done(["Mark present if found"])
Kind --> |module| CheckMod["Check /sys/module/name"]
CheckMod --> Done
Kind --> |class| CheckClass["Check /sys/class/name"]
CheckClass --> Done
```

**Diagram sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-drivers.c:61-116](file://system/daemons/prime-drivers.c#L61-L116)

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-drivers.c:61-116](file://system/daemons/prime-drivers.c#L61-L116)

### Command-Line Interface and Control Flow
The utility supports three commands:
- list: Print JSON including loaded_modules count, missing_required count, and per-driver details
- check: Print per-entry status and exit 1 if any required driver is missing
- modules: Enumerate currently loaded kernel modules from /proc/modules

```mermaid
flowchart TD
Entry(["main(argc, argv)"]) --> ParseOpts["Parse options:<br/>-c conf -m moddir -f fsfile<br/>-k classdir -p modules"]
ParseOpts --> HasCmd{"Command provided?"}
HasCmd --> |No| Usage["Print usage and exit 2"]
HasCmd --> |Yes| LoadConf["load_config(conf)"]
LoadConf --> ConfOK{"Config loaded?"}
ConfOK --> |No| HandleErr{"Command?"}
HandleErr --> |list| ListErr["Print error JSON and exit 1"]
HandleErr --> |check| CheckErr["Print error and exit 1"]
HandleErr --> |modules| ModulesErr["Print error and exit 1"]
ConfOK --> |Yes| Iterate["For each driver: check_one()"]
Iterate --> CountMissing["Count missing required"]
CountMissing --> SwitchCmd{"Command?"}
SwitchCmd --> |list| PrintJSON["Print JSON with ok, loaded_modules,<br/>missing_required, drivers[]"]
SwitchCmd --> |check| PrintStatus["Print OK/MISSING per entry,<br/>exit 0 or 1"]
SwitchCmd --> |modules| PrintModules["Enumerate /proc/modules,<br/>print names"]
PrintJSON --> End(["Exit 0"])
PrintStatus --> End
PrintModules --> End
```

**Diagram sources**
- [prime-drivers.c:132-140](file://system/daemons/prime-drivers.c#L132-L140)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

**Section sources**
- [prime-drivers.c:132-140](file://system/daemons/prime-drivers.c#L132-L140)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

### Data Structures and Validation Logic
- struct driver holds kind, name, required flag, description, and present flag
- load_config parses lines, skipping comments and blank lines, and enforces minimum fields
- check_one determines presence based on kind:
  - fs: search /proc/filesystems for exact word match; also check /sys/module/<name>
  - module: check /sys/module/<name>
  - class: check /sys/class/<name>
- Missing required drivers increment a counter used by check mode

Complexity:
- Parsing: O(N) where N is number of lines in drivers.conf
- Per-driver check: O(L) for file_has_word scanning lines in /proc/filesystems; constant-time stat for sys paths
- Overall: O(N + M*L) where M is number of fs entries and L is lines in /proc/filesystems

Optimization opportunities:
- Cache /proc/filesystems content once per invocation
- Use grep-like matching with early exit
- Avoid repeated stat calls by grouping checks

Error handling:
- Config read failure returns appropriate error messages and exit codes depending on command
- Module enumeration failure prints an error and exits non-zero

**Section sources**
- [prime-drivers.c:20-29](file://system/daemons/prime-drivers.c#L20-L29)
- [prime-drivers.c:31-59](file://system/daemons/prime-drivers.c#L31-L59)
- [prime-drivers.c:61-116](file://system/daemons/prime-drivers.c#L61-L116)
- [prime-drivers.c:118-130](file://system/daemons/prime-drivers.c#L118-L130)
- [prime-drivers.c:172-186](file://system/daemons/prime-drivers.c#L172-L186)
- [prime-drivers.c:223-245](file://system/daemons/prime-drivers.c#L223-L245)

### Build Integration and Deployment
- system/Makefile compiles prime-drivers from daemons/prime-drivers.c and links against standard libraries only
- scripts/compile-all.sh orchestrates cross-compilation and includes prime-drivers in the daemon set
- The binary is intended to be installed into the target rootfs and invoked by setup scripts and tests

```mermaid
graph LR
Src["daemons/prime-drivers.c"] --> Build["system/Makefile"]
Build --> Bin["build/prime-drivers"]
Cross["scripts/compile-all.sh"] --> Build
Bin --> RootFS["Target rootfs"]
RootFS --> Runtime["Runtime invocation by scripts/tests"]
```

**Diagram sources**
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

**Section sources**
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

### Interaction With Kernel Interfaces and Hardware Abstraction
- File systems: Verified via /proc/filesystems and optionally /sys/module/<name>
- Kernel modules: Presence verified via /sys/module/<name>; loaded modules enumerated via /proc/modules
- Device classes: Presence verified via /sys/class/<name>
- No direct loading/unloading of modules occurs; the service is strictly auditive

This design ensures safe operation without requiring elevated privileges beyond reading kernel pseudo-files.

**Section sources**
- [prime-drivers.c:31-59](file://system/daemons/prime-drivers.c#L31-L59)
- [prime-drivers.c:95-116](file://system/daemons/prime-drivers.c#L95-L116)
- [prime-drivers.c:118-130](file://system/daemons/prime-drivers.c#L118-L130)
- [prime-drivers.c:223-245](file://system/daemons/prime-drivers.c#L223-L245)

## Dependency Analysis
- Internal dependencies: None beyond standard POSIX headers and libc
- External dependencies: Read-only access to kernel pseudo-filesystems (/proc, /sys)
- Build dependencies: Standard C compiler and linker flags defined in Makefile
- Runtime dependencies: drivers.conf must exist at the configured path; kernel must expose expected entries

```mermaid
graph TB
PDC["prime-drivers.c"] --> PF["/proc/filesystems"]
PDC --> SM["/sys/module"]
PDC --> SC["/sys/class"]
PDC --> PM["/proc/modules"]
PDC --> DC["drivers.conf"]
MK["system/Makefile"] --> PDC
CA["scripts/compile-all.sh"] --> MK
```

**Diagram sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [Makefile:28-68](file://system/Makefile#L28-L68)
- [compile-all.sh:39-66](file://scripts/compile-all.sh#L39-L66)

## Performance Considerations
- Minimal overhead: The utility performs simple file reads and stat calls
- I/O patterns:
  - /proc/filesystems is scanned per fs-kind entry; consider caching within a single run
  - /sys/module and /sys/class checks are constant-time stat operations
- Scalability: MAX_DRIVERS limits configuration size; current implementation is efficient for typical manifests
- Optimization suggestions:
  - Pre-read /proc/filesystems once and reuse results
  - Short-circuit checks for already-present drivers
  - Batch sysfs checks to reduce syscall overhead

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing required drivers:
  - Run `prime-drivers check` to see which required entries are MISSING
  - Verify kernel configuration includes the corresponding features or modules
  - Ensure /proc/filesystems, /sys/module, and /sys/class are mounted and readable
- Configuration errors:
  - If drivers.conf cannot be read, the utility prints an error and exits non-zero
  - Confirm the path passed via -c exists and is readable
- Module enumeration:
  - `prime-drivers modules` lists loaded modules; if empty, drivers may be built into the kernel
- Integration notes:
  - Setup scripts may invoke `prime-drivers check`; failures will halt further steps
  - Documentation references indicate checking shared-kernel firewall requirements via `prime-drivers check` or kernel config

Practical commands:
- `prime-drivers list` for JSON overview
- `prime-drivers check` for validation
- `prime-drivers modules` for loaded modules

**Section sources**
- [prime-drivers.c:132-140](file://system/daemons/prime-drivers.c#L132-L140)
- [prime-drivers.c:172-186](file://system/daemons/prime-drivers.c#L172-L186)
- [prime-drivers.c:223-245](file://system/daemons/prime-drivers.c#L223-L245)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:173-193](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L173-L193)
- [README.md:31-120](file://system/README.md#L31-L120)

## Security Considerations
- Read-only auditing: The service does not load or modify kernel modules, reducing risk surface
- Privilege requirements: Only requires read access to /proc and /sys; no elevation needed
- Safe update procedures:
  - Update drivers.conf to reflect new hardware profiles
  - Rebuild and deploy the updated binary via the same build pipeline
  - Validate changes using `prime-drivers check` before enabling in production
- Prevention of privilege escalation:
  - Avoid granting write access to /sys/module or /proc unless absolutely necessary
  - Keep drivers.conf immutable in production environments
- Related configurations:
  - prime.conf defines platform settings but does not affect driver auditing
  - permissions.conf governs app-level device access and is separate from driver auditing

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Conclusion
The prime-drivers service provides a concise, safe, and effective mechanism to validate that Prime Harmattan OS runs with the expected file systems, kernel modules, and device classes. By relying on a declarative manifest and read-only kernel introspection, it enables reliable boot-time checks and automated testing without introducing additional attack surface. Operators should maintain drivers.conf aligned with their hardware profiles, use the provided commands for diagnostics, and follow the outlined security practices to keep driver auditing both robust and secure.

[No sources needed since this section summarizes without analyzing specific files]