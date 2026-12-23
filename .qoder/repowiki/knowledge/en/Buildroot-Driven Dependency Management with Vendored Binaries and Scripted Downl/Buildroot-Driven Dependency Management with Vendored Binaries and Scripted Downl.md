---
kind: dependency_management
name: Buildroot-Driven Dependency Management with Vendored Binaries and Scripted Downloads
category: dependency_management
scope:
    - '**'
source_files:
    - buildroot/external.desc
    - buildroot/external.mk
    - buildroot/package/prime-system/Config.in
    - buildroot/package/prime-system/prime-system.mk
    - system/Makefile
    - scripts/fetch-latest-kernel.sh
    - scripts/fetch-voice-runtimes.sh
    - scripts/fetch-voices.sh
    - scripts/build-os.sh
    - scripts/build-android.sh
    - buildroot/board/prime-os/post-build.sh
    - Makefile
---

## What system/approach is used

Prime Harmattan OS does not use a language-level package manager (no `go.mod`, `package.json`, `Cargo.toml`, `requirements.txt`, or `pyproject.toml` in the repository). Instead, dependency management is split across three complementary mechanisms:

1. **Buildroot external tree** (`buildroot/`) — the primary packaging layer. Buildroot resolves and downloads third-party C/C++ packages (Linux kernel, Qt6/QML toolchain, Unbound, nftables, etc.) from upstream tarballs/Git sources declared inside the Buildroot tree itself; this repo contributes only an *external* package definition for its own code.
2. **Shell scripts that download prebuilt binaries** — `scripts/fetch-latest-kernel.sh`, `scripts/fetch-voice-runtimes.sh`, and `scripts/fetch-voices.sh` use `curl` to pull artifacts from `kernel.org`, GitHub Releases, and other CDNs into `out/downloads` / `out/buildroot-*` caches.
3. **Vendored binary assets** — compiled runtimes (Piper, sherpa-onnx), offline TTS voices, GGUF AI models, APKs, and Qt6/QML preview assets are committed directly under `system/usr/lib/prime/voice-runtime/`, `Ministral 3 3b instruct/`, `Phi-4-mini-instruct/`, `APKs/`, and `preview/`.

There is no lockfile, no private registry configuration, and no `GOPRIVATE`/npm registry overrides anywhere in the tree.

## Key files and packages

- `buildroot/external.desc` — declares the Buildroot external name `PRIME_OS` and description; consumed by Buildroot as a BR2_EXTERNAL tree.
- `buildroot/external.mk` — includes every `package/*/*.mk` under the external tree, so new packages are auto-discovered.
- `buildroot/package/prime-system/Config.in` — defines `BR2_PACKAGE_PRIME_SYSTEM` (default `y`); documents the built components: `libprime-common`, `libprime-config`, `libprime-sysinfo`, `libprime-ipc`, `primed`, `prime-ctl`, `prime-dnsguard`.
- `buildroot/package/prime-system/prime-system.mk` — the Buildroot package recipe. Sets `PRIME_SYSTEM_VERSION = 1.0.0`, points `PRIME_SYSTEM_SITE` at the local `../system` directory via `local` method, and invokes the top-level `system/Makefile` with `TARGET_CC`/`TARGET_CFLAGS`/`TARGET_LDFLAGS`.
- `system/Makefile` — plain Makefile building shared libraries (`libprime-*.so.$VERSION` with soname `$SOVERSION`) and binaries (`primed`, `prime-ctl`, `prime-dnsguard`, `prime-drivers`, `gguf-ai-model-runner`). Version constants live here: `VERSION := 1.0.0`, `SOVERSION := 1`. Libraries listed in `LIB_NAMES := common config sysinfo ipc net apps tts fs`; binaries in `BIN_NAMES := primed prime-ctl prime-dnsguard prime-drivers`.
- `scripts/fetch-latest-kernel.sh` — queries `https://www.kernel.org/releases.json` via `curl` + `python3`, writes the resolved version to `out/latest-kernel.version`, then downloads `linux-${LATEST_VERSION}.tar.xz` into `out/downloads`.
- `scripts/fetch-voice-runtimes.sh` — hardcodes pinned URLs for Piper `2023.11.14-2` and sherpa-onnx `v2.0.4` for both `x86_64` and `aarch64`, downloads with retry/backoff, and extracts into `system/usr/lib/prime/voice-runtime/<arch>/`.
- `scripts/fetch-voices.sh` — downloads offline voice archives into `system/share/prime/voices`.
- `scripts/build-os.sh` / `scripts/build-android.sh` — download the Buildroot tarball from `https://buildroot.org/downloads/${BR_TAR}` into `out/` and unpack it.
- `buildroot/board/prime-os/post-build.sh` — runs after image build; conditionally fetches `named.root` from `internic.net` into `etc/unbound/root.hints`.
- Top-level `Makefile` — orchestrates targets (`fetch-kernel`, `build-lists`, `build`, `build-android`, `build-dualboot`, `system`, `install-system`, `test-system`, `test-firewall`, `run`, `clean`).

## Architecture and conventions

- **Local-source Buildroot packages**: The only package defined in this repo (`prime-system`) uses `SITE_METHOD = local` and `SITE = $(BR2_EXTERNAL_PRIME_OS_PATH)/../system`, meaning the source is the checked-out `system/` directory rather than a remote archive. This avoids needing a release tarball for the project's own code.
- **Version pinning in two places**: `PRIME_SYSTEM_VERSION = 1.0.0` in `prime-system.mk` mirrors `VERSION := 1.0.0` in `system/Makefile`; both must stay in sync for the installed `.so` naming convention (`libprime-<name>.so.1.0.0` → soname `libprime-<name>.so.1` → symlink `libprime-<name>.so`).
- **Binary vendoring over runtime resolution**: Precompiled runtimes (Piper, sherpa-onnx) and their `libonnxruntime.so`, `libpiper_phonemize.so`, `libespeak-ng.so` are committed per architecture under `system/usr/lib/prime/voice-runtime/{x86_64,aarch64}/`. The installer in `system/Makefile` copies them verbatim and fixes permissions on the executables.
- **Artifacts committed alongside source**: `APKs/`, `Ministral 3 3b instruct/`, `Phi-4-mini-instruct/`, `Eminem_-_Not_Afraid(720p).mp4`, `Kumasi_in_1950___Rare_Gold_Coast_Archive_Footage_Before_Independence(360p).mp4`, `OSIBISA_-_Welcome_Home(360p).mp3`, and `folax_ai_draw_762956247-1849229236.png` are tracked in git as part of the distribution payload.
- **No lockfiles**: There is no `go.sum`, `package-lock.json`, `yarn.lock`, `Cargo.lock`, `poetry.lock`, or equivalent. Reproducibility relies on pinned URLs (e.g. `.../releases/download/2023.11.14-2/...`) and the fact that downloaded tarballs are cached in `out/`.
- **No private registries**: No `.npmrc`, `pip.conf`, `~/.cargo/config.toml`, `GOPRIVATE`, or custom mirror settings exist. All downloads go to public endpoints (`kernel.org`, `buildroot.org`, `github.com`, `internic.net`).

## Conventions and constraints observed

- Third-party C/C++ dependencies are expected to be declared as Buildroot packages inside `buildroot/package/<name>/` following the `<name>.mk` + `Config.in` pair pattern; the root `buildroot/external.mk` auto-discovers them via `include $(sort $(wildcard $(BR2_EXTERNAL_PRIME_OS_PATH)/package/*/*.mk))`.
- The project's own code is never fetched remotely during build — `PRIME_SYSTEM_SITE_METHOD = local` forces Buildroot to compile from the working tree.
- Kernel versions are not hardcoded in a manifest; they are resolved at build time by `scripts/fetch-latest-kernel.sh` against `https://www.kernel.org/releases.json` and written to `out/latest-kernel.version`.
- Voice runtime and model versions are pinned as literal URL strings in `scripts/fetch-voice-runtimes.sh` (Piper `2023.11.14-2`, sherpa-onnx `v2.0.4`) and in `scripts/fetch-voices.sh`.
- Shared library ABI is managed manually through `VERSION`/`SOVERSION` variables in `system/Makefile` and mirrored in `prime-system.mk`; there is no autotools/pkg-config version negotiation beyond `-Wl,-soname,...`.
- Downloaded artifacts are cached under `out/downloads` and `out/buildroot-*`; the `make clean` target removes `$(OUT_DIR)` entirely, which also clears these caches.
- The verification script `tests/verify-prime-os.ps1` asserts the presence of key dependency-management files (`Makefile`, `buildroot/external.desc`, `system/Makefile`, `buildroot/external.mk`), treating them as required parts of the build surface.