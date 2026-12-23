# Voice Package Management

<cite>
**Referenced Files in This Document**
- [voices.json](file://system/share/prime/voices/voices.json)
- [voice.conf (en-male)](file://system/share/prime/voices/en-male/voice.conf)
- [voice.conf (tw-asante)](file://system/share/prime/voices/tw-asante/voice.conf)
- [tts.c](file://system/lib/tts.c)
- [tts.h](file://system/include/prime/tts.h)
- [primed.c](file://system/daemons/primed.c)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [Makefile](file://system/Makefile)
- [onnx.json (Piper config)](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json)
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
This document explains how voice packages are managed and installed in Prime Harmattan OS. It covers the on-disk voice directory layout, the per-voice configuration format, the manifest system for package metadata, discovery and readiness checks, and the scripts used to fetch and install voices and runtimes. It also provides step-by-step guides for installing new voices, creating custom voices, managing language packs, updating installations, and distributing packages with versioning and compatibility guidance across architectures and OS versions.

## Project Structure
Voice packages live under a single registry directory. Each voice is a subdirectory containing:
- A human-readable configuration file named voice.conf
- One or more model files referenced by the configuration
- Optional engine-specific metadata (for example, Piper’s JSON config)

The runtime binaries for each supported architecture are stored separately and referenced by both the manifest and the runtime registry.

```mermaid
graph TB
VOICES["/usr/share/prime/voices"] --> EN["en-male/<br/>voice.conf<br/>en_US-ryan-high.onnx<br/>en_US-ryan-high.onnx.json"]
VOICES --> TW["tw-asante/<br/>voice.conf<br/>twi_ep045_steps2.onnx<br/>vocos-22khz-univ.onnx<br/>tokens.txt"]
RUNTIMES["/usr/lib/prime/voice-runtime"] --> PIPER_X64["x86_64/piper/piper"]
RUNTIMES --> PIPER_ARM["aarch64/piper/piper"]
RUNTIMES --> SHERPA_X64["x86_64/sherpa-onnx/sherpa-onnx-offline-tts"]
RUNTIMES --> SHERPA_ARM["aarch64/sherpa-onnx/sherpa-onnx-offline-tts"]
MANIFEST["voices.json"] --> VOICES
RTJSON["runtime.json"] --> RUNTIMES
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

## Core Components
- Voice registry directory: /usr/share/prime/voices
- Per-voice configuration: voice.conf with fields such as NAME, LANG, GENDER, ENGINE, MODEL
- Manifest: voices.json describing available voices, sizes, hashes, engines, runtimes, and wrappers
- Runtime registry: runtime.json describing available TTS runtimes and their binaries per architecture
- Discovery and validation: C library functions that parse voice.conf, check model presence and size, and expose JSON listing and lookup APIs
- Installation and fetching: shell scripts to download voices and runtimes, verify checksums, and integrate into the build/install flow

Key responsibilities:
- voices.json acts as the authoritative package manifest for distribution and verification
- voice.conf describes a single voice’s identity and model references
- tts.c implements discovery, readiness checks, and JSON enumeration
- primed.c exposes voice listing and lookup via the platform daemon
- Makefile installs voices, wrappers, and runtimes into the target rootfs

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [Makefile:75-124](file://system/Makefile#L75-L124)

## Architecture Overview
The voice subsystem consists of:
- A static registry of voices (voices.json)
- On-disk voice directories with voice.conf and model files
- A runtime registry (runtime.json) for TTS engines
- A discovery/validation layer implemented in C
- Scripts to fetch and verify assets
- Build/install integration to place everything under standard paths

```mermaid
graph TB
subgraph "Package Metadata"
VJ["voices.json"]
RJ["runtime.json"]
end
subgraph "On-Disk Voices"
VD["/usr/share/prime/voices/<id>/"]
VC["voice.conf"]
VM["Model files (.onnx, tokens, etc.)"]
end
subgraph "Runtimes"
RX64["x86_64/binaries"]
RARM["aarch64/binaries"]
end
subgraph "Discovery Layer"
TTS["libprime-tts (tts.c)<br/>prime_voice_find()<br/>prime_voice_list_json()"]
end
subgraph "Platform Daemon"
PRIMED["primed.c<br/>-w VOICES_DIR"]
end
subgraph "Install Flow"
FV["fetch-voices.sh"]
FR["fetch-voice-runtimes.sh"]
MK["system/Makefile install"]
end
VJ --> VD
RJ --> RX64
RJ --> RARM
VD --> VC
VD --> VM
TTS --> PRIMED
FV --> VD
FR --> RX64
FR --> RARM
MK --> VD
MK --> RX64
MK --> RARM
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:75-124](file://system/Makefile#L75-L124)

## Detailed Component Analysis

### Voice Directory Layout and voice.conf Format
Each voice directory contains:
- voice.conf: KEY=VALUE lines defining identity and model references
  - Required fields: ID, NAME, LANG, GENDER, ENGINE, MODEL
  - Additional fields may include CONFIG, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE
- Model files referenced by MODEL (and optionally VOCODER/TOKENS)
- Engine-specific metadata (e.g., Piper’s .onnx.json)

Example references:
- English (Male) uses Piper engine with an ONNX model and a Piper JSON config
- Asante Twi uses sherpa-onnx with acoustic model, vocoder, and token list

**Section sources**
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [onnx.json (Piper config):1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)

### Manifest System: voices.json
voices.json is the package manifest for offline voices. It includes:
- ok, offline flags and dir pointing to the voice registry
- voices array with entries containing:
  - id, name, lang, gender
  - engine, model, optional config/vocoder/tokens
  - bytes, sha256, source URL
  - runtime and runtime_aarch64 binary paths
  - wrapper script path
  - runtime_version and usage notes

This manifest enables:
- Distribution packaging with integrity checks
- Mapping from voice to required runtime binaries and wrappers
- Version tracking for runtimes

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Runtime Registry: runtime.json
runtime.json documents available TTS runtimes:
- Supported architectures (x86_64, aarch64)
- For each runtime: id, name, version, engine, bin paths per arch, wrapper, source, and usage notes

This complements voices.json by declaring the exact binaries needed to execute each engine.

**Section sources**
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Voice Discovery and Readiness Checking
The C library libprime-tts implements:
- Parsing of voice.conf fields (NAME, LANG, GENDER, ENGINE, MODEL)
- Validation that the model file exists and is larger than a minimal threshold to mark ready
- Listing all discovered voices as JSON
- Finding a specific voice by language and optional gender

```mermaid
flowchart TD
Start(["Start"]) --> OpenDir["Open voice registry directory"]
OpenDir --> LoopEntries{"For each entry"}
LoopEntries --> ParseConf["Parse voice.conf"]
ParseConf --> CheckModel{"MODEL file exists<br/>and size > 1KB?"}
CheckModel --> |Yes| MarkReady["Set ready=true<br/>record bytes"]
CheckModel --> |No| SkipEntry["Skip or mark not ready"]
MarkReady --> Collect["Collect voice info"]
SkipEntry --> Collect
Collect --> NextEntry{"More entries?"}
NextEntry --> |Yes| LoopEntries
NextEntry --> |No| Output["Return JSON list or matched voice"]
Output --> End(["End"])
```

**Diagram sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

**Section sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)

### Platform Daemon Integration
The platform daemon accepts a configurable voice directory via -w and exposes:
- JSON listing of voices
- Lookup by language and optional gender

This allows applications to query available voices without direct filesystem access.

**Section sources**
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)

### Installation and Fetching Workflow
- fetch-voices.sh downloads voice assets into system/share/prime/voices and verifies SHA256 hashes
- fetch-voice-runtimes.sh downloads x86_64 and aarch64 binaries for Piper and sherpa-onnx into system/usr/lib/prime/voice-runtime
- system/Makefile install copies voices, wrappers, and runtimes into the target rootfs

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant FV as "fetch-voices.sh"
participant FR as "fetch-voice-runtimes.sh"
participant MK as "system/Makefile install"
participant FS as "Target Rootfs"
Dev->>FV : Run to download voices
FV-->>FS : Place voices under /usr/share/prime/voices
Dev->>FR : Run to download runtimes
FR-->>FS : Place runtimes under /usr/lib/prime/voice-runtime
Dev->>MK : make -C system install
MK-->>FS : Install voices, wrappers, runtimes
```

**Diagram sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:75-124](file://system/Makefile#L75-L124)

**Section sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:75-124](file://system/Makefile#L75-L124)

## Dependency Analysis
- voices.json maps each voice to:
  - engine and model files
  - runtime binaries per architecture
  - wrapper scripts
  - runtime versions and source URLs
- runtime.json declares the exact binaries required for each engine
- The discovery layer depends on voice.conf and model files being present and valid
- The daemon depends on the discovery API and the configured voice directory

```mermaid
graph LR
VJ["voices.json"] --> ENG["Engine/Runtimes"]
VJ --> WRAP["Wrapper Scripts"]
VJ --> MODELS["Model Files"]
RJ["runtime.json"] --> BINS["Binaries per Arch"]
TTS["tts.c"] --> CONF["voice.conf"]
TTS --> MODELS
PRIMED["primed.c"] --> TTS
MK["Makefile install"] --> MODELS
MK --> BINS
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [Makefile:75-124](file://system/Makefile#L75-L124)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [Makefile:75-124](file://system/Makefile#L75-L124)

## Performance Considerations
- Discovery scans the voice directory once per request; caching results at the application layer can reduce repeated scans
- Readiness checks use stat calls; ensure model files are present and non-empty to avoid unnecessary failures
- Large models increase memory footprint at runtime; choose appropriate quality settings (as indicated in engine configs)
- Using the correct runtime binary for the target architecture avoids fallbacks and ensures optimal performance

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing model files: Ensure MODEL points to a valid file within the voice directory; discovery marks the voice not ready if missing or too small
- Incorrect voice.conf keys: Only recognized keys (NAME, LANG, GENDER, ENGINE, MODEL) are parsed; extra keys are ignored
- Mismatched runtimes: Verify runtime.json and voices.json point to existing binaries for the current architecture
- Checksum mismatches: Re-run fetch scripts to re-download and verify SHA256 hashes
- Daemon configuration: Confirm -w VOICES_DIR matches the installed voice directory

**Section sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [fetch-voices.sh:29-40](file://scripts/fetch-voices.sh#L29-L40)
- [fetch-voice-runtimes.sh:32-47](file://scripts/fetch-voice-runtimes.sh#L32-L47)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)

## Conclusion
Prime Harmattan OS manages offline voices through a clear separation of concerns:
- Manifests describe packages and dependencies
- Per-voice configurations define identity and model references
- A lightweight discovery layer validates readiness and enumerates voices
- Scripts and Makefile integrate fetching and installation into the build process
Following the procedures here ensures reliable installation, distribution, and maintenance of voice packages across architectures and OS versions.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Step-by-Step Guides

#### Installing New Voice Packages
1. Prepare the voice directory:
   - Create a folder under system/share/prime/voices/<id>
   - Add voice.conf with required fields (ID, NAME, LANG, GENDER, ENGINE, MODEL)
   - Add model files referenced by MODEL (and VOCODER/TOKENS if applicable)
2. Update the manifest:
   - Add an entry to voices.json including id, name, lang, gender, engine, model, bytes, sha256, source, runtime paths, wrapper, and runtime_version
3. Ensure runtimes are present:
   - Run fetch-voice-runtimes.sh to download x86_64 and aarch64 binaries
   - Verify runtime.json lists the required binaries
4. Install into the image:
   - Run make -C system install to copy voices, wrappers, and runtimes into the target rootfs

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:75-124](file://system/Makefile#L75-L124)

#### Creating Custom Voices
- Follow the same structure as existing voices:
  - voice.conf must include ID, NAME, LANG, GENDER, ENGINE, MODEL
  - Provide model files and any engine-specific metadata (e.g., Piper’s .onnx.json)
- Validate readiness:
  - Ensure MODEL file exists and exceeds the minimal size threshold
- Integrate with the manifest:
  - Add an entry to voices.json with accurate bytes and sha256
- Install and test:
  - Use make -C system install and confirm discovery via the daemon

**Section sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [Makefile:75-124](file://system/Makefile#L75-L124)

#### Managing Language Packs
- Group voices by language code in LANG field
- Maintain separate directories per voice id
- Keep voices.json updated with language codes and metadata
- Use the discovery API to list voices filtered by language

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

#### Updating Existing Installations
- Replace model files and update voice.conf if needed
- Recompute bytes and sha256 and update voices.json
- Re-run fetch scripts if downloading updated assets
- Reinstall using make -C system install

**Section sources**
- [fetch-voices.sh:29-40](file://scripts/fetch-voices.sh#L29-L40)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [Makefile:75-124](file://system/Makefile#L75-L124)

### Distribution, Versioning, and Compatibility
- Distribution:
  - Include voices.json and runtime.json in your package
  - Provide voice directories and model files
  - Ensure wrapper scripts and runtimes are included
- Versioning:
  - Track runtime_version in voices.json and runtime.json
  - Pin model files with sha256 to ensure reproducibility
- Compatibility:
  - Provide binaries for both x86_64 and aarch64
  - Align ENGINE values with available runtimes
  - Ensure PRIME_VOICE_DIR matches the installed location

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)