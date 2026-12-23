#!/usr/bin/env bash
# Prime OS: download the Piper and sherpa-onnx runtimes for Prime AOS voices.
#
# Installs the Linux x86_64 and aarch64 binaries into:
#   system/usr/lib/prime/voice-runtime/<arch>/piper/piper
#   system/usr/lib/prime/voice-runtime/<arch>/piper/espeak-ng-data/
#   system/usr/lib/prime/voice-runtime/<arch>/sherpa-onnx/sherpa-onnx-offline-tts
#   system/usr/lib/prime/voice-runtime/<arch>/sherpa-onnx/lib/
#
# Prime AOS uses these runtimes with the offline voices in
# system/share/prime/voices. No network is needed after install.
#
# Run: bash scripts/fetch-voice-runtimes.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/system/usr/lib/prime/voice-runtime"
CACHE="${PRIME_RUNTIME_CACHE:-${TMPDIR:-/tmp}/prime-runtimes}"

PIPER_X64_URL="https://github.com/rhasspy/piper/releases/download/2023.11.14-2/piper_linux_x86_64.tar.gz"
PIPER_ARM_URL="https://github.com/rhasspy/piper/releases/download/2023.11.14-2/piper_linux_aarch64.tar.gz"
SHERPA_X64_URL="https://github.com/k2-fsa/sherpa-onnx/releases/download/v2.0.4/sherpa-onnx-v2.0.4-linux-x64-shared.tar.bz2"
SHERPA_ARM_URL="https://github.com/k2-fsa/sherpa-onnx/releases/download/v2.0.4/sherpa-onnx-v2.0.4-linux-aarch64-shared-cpu.tar.bz2"

PIPER_X64_SHA="a50cb45f355b7af1f6d758c1b360717877ba0a398cc8cbe6d2a7a3a26e225992"
PIPER_ARM_SHA="fea0fd2d87c54dbc7078d0f878289f404bd4d6eea6e7444a77835d1537ab88eb"
SHERPA_X64_SHA="941e4d2617bd6cc7a57c0b5db13d1066cecaf1972c500e885bbfd754d441f4d0"
SHERPA_ARM_SHA="e17a7c8a8871863f7d6ea5521d33b1ac9700dbf5ee131772834fbe17a1eced4e"

mkdir -p "$CACHE" "$DEST/x86_64/piper" "$DEST/x86_64/sherpa-onnx/lib" "$DEST/aarch64/piper" "$DEST/aarch64/sherpa-onnx/lib"

fetch() {
    local url="$1" out="$2" sha="$3"
    if [ ! -f "$out" ] || [ "$(sha256sum "$out" | cut -d' ' -f1)" != "$sha" ]; then
        echo "  GET  $(basename "$out")"
        curl -L --fail --retry 5 --retry-all-errors --connect-timeout 20 -C - -o "$out" "$url"
    fi
    local got
    got="$(sha256sum "$out" | cut -d' ' -f1)"
    if [ "$got" != "$sha" ]; then
        echo "SHA256 mismatch for $out" >&2
        echo "  want $sha" >&2
        echo "  got  $got" >&2
        exit 1
    fi
    echo "  OK   $(basename "$out")"
}

install_piper() {
    local arch="$1" archive="$2"
    local tmp="$CACHE/extract-piper-$arch"
    rm -rf "$tmp"
    mkdir -p "$tmp"
    # Skip symlinks (Windows cannot create them here). Make real file copies instead.
    tar -xzf "$archive" -C "$tmp" \
        --exclude='piper/libpiper_phonemize.so' --exclude='piper/libpiper_phonemize.so.1' \
        --exclude='piper/libespeak-ng.so' --exclude='piper/libespeak-ng.so.1' \
        --exclude='piper/libonnxruntime.so'
    rm -rf "$DEST/$arch/piper"
    cp -R "$tmp/piper" "$DEST/$arch/piper"
    cp "$DEST/$arch/piper/libpiper_phonemize.so.1.2.0" "$DEST/$arch/piper/libpiper_phonemize.so.1"
    cp "$DEST/$arch/piper/libpiper_phonemize.so.1.2.0" "$DEST/$arch/piper/libpiper_phonemize.so"
    cp "$DEST/$arch/piper/libespeak-ng.so.1.52.0.1" "$DEST/$arch/piper/libespeak-ng.so.1"
    cp "$DEST/$arch/piper/libespeak-ng.so.1.52.0.1" "$DEST/$arch/piper/libespeak-ng.so"
    cp "$DEST/$arch/piper/libonnxruntime.so.1.14.1" "$DEST/$arch/piper/libonnxruntime.so"
    chmod +x "$DEST/$arch/piper/piper" "$DEST/$arch/piper/piper_phonemize" "$DEST/$arch/piper/espeak-ng" 2>/dev/null || true
    rm -rf "$tmp"
    echo "  INSTALLED $arch Piper runtime"
}

install_sherpa() {
    local arch="$1" archive="$2"
    local tmp="$CACHE/extract-sherpa-$arch"
    local inner
    rm -rf "$tmp"
    mkdir -p "$tmp"
    tar -xjf "$archive" -C "$tmp"
    inner="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
    cp "$inner/bin/sherpa-onnx-offline-tts" "$DEST/$arch/sherpa-onnx/sherpa-onnx-offline-tts"
    cp "$inner/lib/libonnxruntime.so" "$inner/lib/libsherpa-onnx-cxx-api.so" "$inner/lib/libsherpa-onnx-c-api.so" "$DEST/$arch/sherpa-onnx/lib/"
    chmod +x "$DEST/$arch/sherpa-onnx/sherpa-onnx-offline-tts"
    rm -rf "$tmp"
    echo "  INSTALLED $arch sherpa-onnx runtime"
}

echo "== Downloading Piper runtime =="
fetch "$PIPER_X64_URL" "$CACHE/piper_x64.tar.gz" "$PIPER_X64_SHA"
fetch "$PIPER_ARM_URL" "$CACHE/piper_arm64.tar.gz" "$PIPER_ARM_SHA"
install_piper x86_64 "$CACHE/piper_x64.tar.gz"
install_piper aarch64 "$CACHE/piper_arm64.tar.gz"

echo "== Downloading sherpa-onnx runtime =="
fetch "$SHERPA_X64_URL" "$CACHE/sherpa_x64.tar.bz2" "$SHERPA_X64_SHA"
fetch "$SHERPA_ARM_URL" "$CACHE/sherpa_arm64.tar.bz2" "$SHERPA_ARM_SHA"
install_sherpa x86_64 "$CACHE/sherpa_x64.tar.bz2"
install_sherpa aarch64 "$CACHE/sherpa_arm64.tar.bz2"

echo
echo "Voice runtimes are ready in $DEST"
echo "Install to the OS image with: make -C system install"
