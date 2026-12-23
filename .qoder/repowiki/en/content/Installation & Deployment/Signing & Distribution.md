# Signing & Distribution

<cite>
**Referenced Files in This Document**
- [sign-os.sh](file://scripts/sign-os.sh)
- [build-os.sh](file://scripts/build-os.sh)
- [build-android.sh](file://scripts/build-android.sh)
- [post-image.sh](file://buildroot/board/prime-os/post-image.sh)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [compile-all.sh](file://scripts/compile-all.sh)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
- [prime-os.conf](file://config/prime-os.conf)
- [README.md](file://README.md)
- [system README.md](file://system/README.md)
- [prime.conf](file://system/etc/prime/prime.conf)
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
This document provides comprehensive signing and distribution guidance for Prime Harmattan OS. It explains how the repository builds artifacts, signs images with a detached RSA signature, verifies those signatures using the public certificate, and packages releases for secure distribution. It also covers key management, update security considerations, verification procedures for end users, and operational best practices for community and official release channels.

## Project Structure
The signing and distribution workflow is centered around:
- Build scripts that produce ISOs and Android artifacts.
- A post-image hook that copies the final ISO into the output directory.
- A dedicated signing script that creates a detached RSA-4096 SHA-256 signature and prints the corresponding verification command.
- Configuration files that define OS identity, kernel selection, and runtime security defaults.

```mermaid
flowchart TD
A["Developer workstation"] --> B["Build scripts<br/>build-os.sh / build-android.sh"]
B --> C["Buildroot image generation"]
C --> D["Post-image hook<br/>post-image.sh"]
D --> E["Output ISO or Android artifacts"]
E --> F["Signing script<br/>sign-os.sh"]
F --> G["Detached signature file (.sig)"]
G --> H["Distribution package<br/>ISO + .sig + checksums"]
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

## Core Components
- Image builder: Produces a bootable ISO for x86_64 and an ARM64 Android artifact set.
- Post-image hook: Copies the generated ISO to the output directory for signing and packaging.
- Signing tool: Creates a detached RSA-4096 SHA-256 signature and prints the exact OpenSSL verification command.
- Verification suite: Validates required source files and configuration integrity before release.

Key responsibilities:
- Build reproducibility via Buildroot and kernel version pinning.
- Secure artifact creation with deterministic outputs.
- Cryptographic signing with a private key stored outside the default tree when needed.
- Public certificate-based verification for end users.

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)
- [verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Architecture Overview
The signing and distribution architecture connects build outputs to cryptographic signing and release packaging. The signing step uses a private key and produces a detached signature; verification uses the matching public certificate.

```mermaid
graph TB
subgraph "Build"
BO["build-os.sh"]
BA["build-android.sh"]
PI["post-image.sh"]
end
subgraph "Signing"
SO["sign-os.sh"]
PK["Private Key<br/>system/keys/...key"]
PC["Public Certificate<br/>system/keys/...crt"]
end
subgraph "Distribution"
ISO["prime-os.iso"]
SIG["prime-os.iso.sig"]
CHK["Checksums (SHA-256)"]
REL["Release Package"]
end
BO --> PI
BA --> PI
PI --> ISO
ISO --> SO
PK --> SO
SO --> SIG
SIG --> REL
ISO --> CHK
CHK --> REL
PC --> REL
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

## Detailed Component Analysis

### Signing Script: sign-os.sh
Purpose:
- Accepts an image path and optional signature output path.
- Resolves the private key from environment or default location.
- Validates inputs and generates a detached RSA-4096 SHA-256 signature.
- Prints the exact OpenSSL verification command using the public certificate.

Operational notes:
- Uses strict shell options for safety.
- Exits with clear error codes on missing arguments or missing key.
- Signature filename defaults to `<image>.sig` if not provided.

Verification command:
- The script prints a ready-to-run OpenSSL verification command that extracts the public key from the certificate and validates the detached signature against the original image.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Script as "sign-os.sh"
participant FS as "Filesystem"
participant OpenSSL as "OpenSSL"
Dev->>Script : Run with <image-file> [signature-file]
Script->>FS : Resolve ROOT and KEY/CERT paths
Script->>FS : Validate IMAGE exists
Script->>FS : Validate KEY exists
Script->>OpenSSL : Generate detached RSA-4096 SHA-256 signature
OpenSSL-->>Script : Signature written to OUT
Script-->>Dev : Print success message and verification command
```

**Diagram sources**
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

**Section sources**
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

### Build Pipeline: build-os.sh and build-android.sh
Responsibilities:
- Resolve latest stable Linux kernel version.
- Fetch and configure Buildroot with the appropriate defconfig.
- Inject kernel version into Buildroot configuration.
- Compile kernel, rootfs, and generate bootable artifacts.

Outputs:
- x86_64 ISO via build-os.sh.
- ARM64 Android artifacts via build-android.sh.

```mermaid
flowchart TD
Start(["Start"]) --> Fetch["Fetch latest kernel version"]
Fetch --> BRSetup["Configure Buildroot with defconfig"]
BRSetup --> KernelInject["Inject kernel version into .config"]
KernelInject --> Build["Compile kernel + rootfs"]
Build --> Output(["Artifacts in out/"])
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)

### Post-Image Hook: post-image.sh
Responsibilities:
- Copy the generated ISO into the repository’s output directory for downstream signing and packaging.

Integration:
- Called by Buildroot after image generation.
- Ensures the ISO is available at a predictable path for the signing script.

**Section sources**
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)

### Compilation and Artifact Validation: compile-all.sh
Responsibilities:
- Build system libraries and daemons for multiple targets using Zig.
- Produce static binaries and shared libraries.
- Report ELF magic bytes and sizes for built artifacts.

Relevance to distribution:
- Ensures all compiled components are present and valid before signing and packaging.

**Section sources**
- [compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)

### Verification Suite: verify-prime-os.ps1
Responsibilities:
- Assert presence of required source files and configurations.
- Validate OS identity, kernel fragments, firewall rules, and UI wiring.
- Confirm system services, voice assets, and integration points.

Role in release process:
- Run prior to signing to ensure the source tree and configuration are consistent and complete.

**Section sources**
- [verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Dependency Analysis
The signing and distribution pipeline depends on:
- Build scripts producing deterministic artifacts.
- Post-image hook ensuring the ISO is available.
- Signing script requiring the private key and producing a detached signature.
- Public certificate used for verification by end users.

```mermaid
graph LR
BO["build-os.sh"] --> PI["post-image.sh"]
BA["build-android.sh"] --> PI
PI --> ISO["prime-os.iso"]
ISO --> SO["sign-os.sh"]
SO --> SIG["prime-os.iso.sig"]
PK["Private Key"] --> SO
PC["Public Certificate"] --> VER["Verification Command"]
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

## Performance Considerations
- Use parallel compilation flags where supported to reduce build time.
- Cache Buildroot downloads and extracted trees to avoid repeated network I/O.
- Keep signing operations separate from heavy build steps to minimize exposure of the private key during long-running tasks.
- Prefer detached signatures to keep artifact size minimal while maintaining verifiability.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing image file: Ensure the build completed and the ISO exists in the expected output directory.
- Missing signing key: Confirm the private key path resolves correctly or set the environment variable to point to the key.
- Verification failures: Re-run the printed verification command exactly as shown; ensure the public certificate matches the private key used for signing.
- Build inconsistencies: Run the verification suite to assert required files and configuration integrity before signing.

Operational tips:
- Always validate inputs before signing.
- Log the exact commands used for reproducibility.
- Store the public certificate alongside the release artifacts for easy user verification.

**Section sources**
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)
- [verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Conclusion
Prime Harmattan OS provides a clear, auditable signing and distribution flow:
- Deterministic builds via Buildroot and kernel version pinning.
- Post-image hook ensuring artifacts are available for signing.
- Detached RSA-4096 SHA-256 signatures created by a focused signing script.
- Public certificate-based verification for end users.
Adhering to the procedures outlined here ensures secure, reproducible releases and establishes a strong trust chain between builders and users.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Key Management and Protection
- Private key location:
  - Default: `system/keys/prime-harmattan-os-signing.key`
  - Override via environment variable: `PRIME_SIGNING_KEY`
- Public certificate location:
  - Default: `system/keys/prime-harmattan-os-signing.crt`
- Best practices:
  - Store the private key on a hardened, access-controlled machine.
  - Restrict filesystem permissions to the signing operator only.
  - Rotate keys periodically and publish updated certificates with new releases.
  - Maintain an incident response plan for compromised keys, including immediate revocation and re-signing of affected artifacts.

**Section sources**
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

### ISO Signing Workflow
Steps:
1. Build the ISO using `scripts/build-os.sh`.
2. Confirm the ISO exists in the output directory via `buildroot/board/prime-os/post-image.sh`.
3. Sign the ISO using `scripts/sign-os.sh`, optionally specifying the signature output path.
4. Distribute the ISO and its `.sig` file together.

Verification command:
- The signing script prints the exact OpenSSL verification command using the public certificate.

```mermaid
flowchart TD
A["Build ISO"] --> B["Verify ISO exists"]
B --> C["Run sign-os.sh"]
C --> D["Obtain .sig file"]
D --> E["Distribute ISO + .sig"]
E --> F["User verifies with printed command"]
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [post-image.sh:1-15](file://buildroot/board/prime-os/post-image.sh#L1-L15)
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

### Update Mechanism Security
- Artifacts should be signed before distribution.
- Users should verify signatures using the public certificate before installing updates.
- Pin versions and checksums in release metadata to prevent downgrade attacks.
- Consider adding versioned signature manifests for incremental updates.

[No sources needed since this section provides general guidance]

### Community Distribution Channels and Official Releases
- Official releases:
  - Publish ISO, `.sig`, and checksums together.
  - Include the public certificate or link to it in release notes.
- Community mirrors:
  - Republish the same artifacts and signatures.
  - Do not alter artifacts or signatures; maintain provenance.
- Release notes:
  - Document build parameters, kernel version, and verification instructions.

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)
- [system README.md:146-165](file://system/README.md#L146-L165)

### End User Verification Procedures
- Obtain the ISO and its `.sig` file from the official release channel.
- Use the verification command printed by the signing script to validate the signature against the public certificate.
- Optionally compute checksums and compare them with published values.

**Section sources**
- [sign-os.sh:1-29](file://scripts/sign-os.sh#L1-L29)

### Security Best Practices
- Enforce least privilege for signing machines.
- Use hardware-backed key storage where possible.
- Automate signing in CI with restricted secrets and audit logs.
- Rotate keys on a schedule and test rotation in staging before production.

[No sources needed since this section provides general guidance]

### Incident Response for Compromised Keys
- Immediately revoke the compromised key and publish a new certificate.
- Re-sign affected artifacts with the new key.
- Notify users and provide updated verification instructions.
- Investigate the compromise and remediate controls.

[No sources needed since this section provides general guidance]

### Configuration References
- OS identity and build defaults:
  - `config/prime-os.conf` defines OS name, ID, version, target architecture, kernel channel, Buildroot version, and firewall defaults.
- Runtime encryption and firewall prompts:
  - `system/etc/prime/prime.conf` configures LUKS2 encryption, cipher, KDF, and firewall prompt behavior.

**Section sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)