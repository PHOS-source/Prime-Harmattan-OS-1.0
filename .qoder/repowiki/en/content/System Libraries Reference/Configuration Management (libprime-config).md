# Configuration Management (libprime-config)

<cite>
**Referenced Files in This Document**
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [prime-os.conf](file://config/prime-os.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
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
This document describes libprime-config, the configuration management subsystem used by Prime Harmattan OS. It provides a robust KEY=value parser that preserves comments and blank lines, supports typed accessors for strings, integers, and booleans, and offers safe persistence with atomic writes. The system is designed to load global OS-level configuration and service-specific configuration files, enabling consistent defaults, overrides, and secure handling of sensitive values.

## Project Structure
The configuration library consists of:
- Public API header defining the configuration interface
- Implementation providing parsing, accessors, mutation, and save functionality
- Example configuration files demonstrating the supported format and usage patterns

```mermaid
graph TB
subgraph "Library"
H["config.h"]
C["config.c"]
end
subgraph "Global OS Config"
G["config/prime-os.conf"]
end
subgraph "Service Configs"
S1["system/etc/prime/prime.conf"]
S2["system/etc/prime/permissions.conf"]
S3["system/etc/prime/drivers.conf"]
end
H --> C
C --> G
C --> S1
C --> S2
C --> S3
```

**Diagram sources**
- [config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Core Components
- Configuration object model: an opaque handle representing a loaded configuration file, including its path and parsed lines.
- Parser: reads the file line-by-line, preserving comments and blank lines, and extracts key/value pairs.
- Accessors: retrieve raw string values, or parse them into integers and booleans with fallback defaults.
- Mutators: update existing keys or add new ones in memory.
- Persistence: write back to disk atomically while preserving formatting and comments.

Key responsibilities:
- Load configuration from a given path; missing files result in an empty configuration rather than an error.
- Parse KEY=VALUE lines, supporting quoted values and inline comments after a space-hash sequence.
- Provide type-safe getters with sensible defaults.
- Maintain original comment structure on save.

**Section sources**
- [config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [config.c:12-337](file://system/lib/config.c#L12-L337)

## Architecture Overview
The configuration system follows a simple, linear pipeline:
- Load: read the entire file into memory, split into lines, and parse each line.
- Parse: identify key/value pairs, strip quotes when present, and remove inline comments where applicable.
- Access: provide typed getters returning either configured values or fallback defaults.
- Modify: update or append entries in memory.
- Save: serialize back to disk atomically, preserving non-key-value lines such as comments and blank lines.

```mermaid
flowchart TD
Start(["Start"]) --> Load["Load file content"]
Load --> ParseLines{"For each line"}
ParseLines --> |Comment or blank| KeepRaw["Keep raw line"]
ParseLines --> |KEY=VALUE| Extract["Extract key and value"]
Extract --> QuoteCheck{"Value quoted?"}
QuoteCheck --> |Yes| StripQuotes["Strip surrounding quotes"]
QuoteCheck --> |No| InlineComment["Strip inline comment if present"]
StripQuotes --> Store["Store parsed entry"]
InlineComment --> Store
KeepRaw --> NextLine["Next line"]
Store --> NextLine
NextLine --> |More lines| ParseLines
NextLine --> |Done| Ready(["Ready for access"])
Ready --> Getters["Get typed values"]
Getters --> Modifiers["Set or add keys"]
Modifiers --> Save["Save atomically"]
Save --> End(["End"])
```

[No sources needed since this diagram shows conceptual workflow, not actual code structure]

## Detailed Component Analysis

### Configuration File Format and Parsing Rules
- Lines beginning with optional whitespace followed by # are treated as comments and preserved verbatim.
- Blank lines are preserved verbatim.
- Key/value lines must contain =; the first = separates key and value.
- Keys and values are trimmed of leading/trailing whitespace.
- Values may be enclosed in single or double quotes; quotes are stripped during parsing but preserved on save.
- Inline comments are recognized only when preceded by a space before #; otherwise, # is part of the value.

Examples of supported formats:
- Simple unquoted value: KEY=value
- Quoted value: KEY="value with spaces"
- Inline comment: KEY=value # note
- Comment-only line: # comment
- Blank line: (empty)

These rules ensure human-editable files remain readable and maintainable while allowing precise programmatic access.

**Section sources**
- [config.c:51-70](file://system/lib/config.c#L51-L70)
- [config.c:72-124](file://system/lib/config.c#L72-L124)

### Loading and Lifecycle
- prime_config_load(path):
  - Allocates a configuration object and stores the path.
  - Reads the entire file; if the file is missing, returns an empty configuration without error.
  - Iterates over lines, parses each via add_line, and accumulates results.
- prime_config_free(cfg):
  - Releases all allocated resources associated with the configuration object.

Behavioral notes:
- Missing files do not cause errors; services can rely on defaults.
- Memory is managed explicitly; callers must free configurations when done.

**Section sources**
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:179-190](file://system/lib/config.c#L179-L190)

### Data Type Handling and Defaults
- String access:
  - prime_config_get(cfg, key) returns the raw string value or NULL if absent.
  - prime_config_get_def(cfg, key, fallback) returns the configured value or fallback.
- Integer access:
  - prime_config_get_int(cfg, key, fallback) parses decimal integers; invalid or missing values return fallback.
- Boolean access:
  - prime_config_get_bool(cfg, key, fallback) recognizes true-like values ("1", "true", "yes", "on") and false-like values ("0", "false", "no", "off"); unknown values return fallback.

Default strategy:
- Use get_def for strings and get_int/get_bool for typed values to ensure robust behavior even when keys are missing or malformed.

**Section sources**
- [config.c:192-240](file://system/lib/config.c#L192-L240)

### Mutation and Persistence
- prime_config_set(cfg, key, value):
  - Updates an existing key’s value or appends a new key/value pair.
  - Tracks whether the value requires quoting based on presence of spaces, tabs, or #.
- prime_config_save(cfg):
  - Serializes all lines, preserving comments and blank lines.
  - Writes quoted values with surrounding quotes; unquoted values are written plainly.
  - Uses atomic write to avoid partial updates.

Atomicity and safety:
- Atomic writes reduce risk of corruption during concurrent edits or crashes.
- Preserving comments ensures manual edits remain intact across programmatic changes.

**Section sources**
- [config.c:242-277](file://system/lib/config.c#L242-L277)
- [config.c:279-317](file://system/lib/config.c#L279-L317)

### Enumeration and Inspection
- prime_config_count(cfg): returns total number of lines, including non-key-value lines.
- prime_config_key_at(cfg, index): returns key at index if it is a key/value line; otherwise NULL.
- prime_config_value_at(cfg, index): returns value at index if it is a key/value line; otherwise NULL.

Use cases:
- Iterate over known keys for diagnostics or validation.
- Build dynamic UIs or logs showing current configuration state.

**Section sources**
- [config.c:319-336](file://system/lib/config.c#L319-L336)

### Global OS vs Service-Specific Configuration
- Global OS configuration:
  - config/prime-os.conf contains build-time and runtime OS settings such as OS identity, kernel channel, firewall defaults, DNS resolver, and UI shell/style.
- Service-specific configuration:
  - system/etc/prime/prime.conf defines platform-wide service settings like device name, power mode, internet access flags, voice runtimes, encryption options, and AI model paths.
  - system/etc/prime/permissions.conf defines per-app permissions for storage, camera, microphone, and location.
  - system/etc/prime/drivers.conf enumerates required and optional drivers and classes for hardware support checks.

Hierarchy guidance:
- Services should load their own configuration files and use default values for any missing keys.
- Global OS settings can inform service defaults; services may override specific keys locally.
- For sensitive values (e.g., encryption parameters), prefer service-specific files with restricted permissions and avoid embedding secrets in global OS configuration.

**Section sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### Programmatic Access Patterns
Typical usage flow:
- Load configuration from a file path.
- Retrieve values using typed getters with appropriate defaults.
- Optionally mutate values in memory.
- Save changes back to disk atomically.
- Free the configuration object when finished.

Example references:
- Load and access: see loading and accessor functions.
- Mutate and persist: see set and save functions.
- Enumerate keys/values: see count and at-index functions.

**Section sources**
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)
- [config.c:319-336](file://system/lib/config.c#L319-L336)

### Error Handling for Malformed Configurations
- Missing file:
  - Returns an empty configuration; callers should rely on defaults.
- Invalid integer:
  - get_int returns the provided fallback instead of failing.
- Unknown boolean:
  - get_bool returns the provided fallback instead of failing.
- Set failures:
  - set returns -1 on invalid arguments or memory allocation failure; errno may be set to EINVAL for invalid inputs.
- Save failures:
  - save returns -1 on stream or filesystem errors; callers should log and avoid leaving partially written files due to atomic write semantics.

Best practices:
- Always provide fallback defaults for critical settings.
- Check return codes for set and save operations.
- Log warnings for unexpected values while continuing with safe defaults.

**Section sources**
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)

### Security Considerations for Sensitive Values
- Avoid placing secrets in global OS configuration; prefer service-specific files with restrictive permissions.
- Use atomic saves to prevent partial writes that could expose intermediate states.
- Validate and sanitize inputs before setting values programmatically.
- Restrict file permissions for sensitive configuration files (e.g., encryption keys, tokens).
- Do not log raw secret values; mask or omit them in diagnostics.

[No sources needed since this section provides general guidance]

## Dependency Analysis
The configuration library depends on:
- Standard C libraries for string manipulation, memory management, and I/O.
- Internal common utilities for trimming whitespace and reading/writing files atomically.

```mermaid
graph LR
API["config.h"] --> Impl["config.c"]
Impl --> Common["prime/common.h"]
Impl --> StdLib["C standard library"]
```

**Diagram sources**
- [config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [config.c:1-10](file://system/lib/config.c#L1-L10)

**Section sources**
- [config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [config.c:1-10](file://system/lib/config.c#L1-L10)

## Performance Considerations
- Loading:
  - Entire file is read into memory; suitable for typical configuration sizes.
  - Line-by-line parsing avoids excessive allocations beyond necessary.
- Access:
  - Linear search for keys; acceptable for small-to-medium configuration files.
  - Consider caching frequently accessed values in application logic if performance-critical.
- Saving:
  - Atomic write minimizes risk of corruption; buffer-based serialization reduces disk I/O overhead.

Optimization opportunities:
- For very large configuration files, consider building an index (key to line index) to speed up lookups.
- Cache parsed values in application layers to avoid repeated parsing.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Empty configuration returned:
  - Verify file path and existence; missing files yield empty configs by design.
- Unexpected default values:
  - Ensure keys exist in the configuration file; check for typos and case sensitivity.
- Boolean not recognized:
  - Use accepted boolean literals ("1", "true", "yes", "on", "0", "false", "no", "off").
- Save did not persist:
  - Check return code of save; verify filesystem permissions and available disk space.
- Comments lost after save:
  - Comments are preserved; ensure you are saving the same configuration object that was loaded.

Debugging tips:
- Use count and at-index functions to enumerate keys and values for diagnostics.
- Log fallback usage to detect missing or malformed keys.
- Validate configuration files manually to ensure correct quoting and inline comment placement.

**Section sources**
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)
- [config.c:319-336](file://system/lib/config.c#L319-L336)

## Conclusion
libprime-config provides a clear, reliable foundation for managing configuration in Prime Harmattan OS. Its KEY=value parser preserves human-readable formatting while offering typed accessors and safe persistence. By separating global OS settings from service-specific configurations and adhering to security best practices, services can achieve consistent defaults, robust error handling, and maintainable configuration files.

[No sources needed since this section summarizes without analyzing specific files]