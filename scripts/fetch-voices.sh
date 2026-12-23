#!/usr/bin/env bash
# Prime OS: download the offline voices for the Prime-1 model.
#
#   en-male    English (Male), Piper voice en_US-ryan-high
#   tw-asante  Asante Twi, nano-twi (sherpa-onnx Matcha-TTS + Vocos)
#
# Both voices are stored in system/share/prime/voices and installed to
# /usr/share/prime/voices. They work with no network after download.
#
# Run: bash scripts/fetch-voices.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VOICES="$ROOT/system/share/prime/voices"
EN="$VOICES/en-male"
TW="$VOICES/tw-asante"

PIPER="https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/ryan/high"
NANO="https://huggingface.co/ghananlpcommunity/nano-twi/resolve/main/sherpa-onnx"

fetch() {
    local url="$1" out="$2"
    mkdir -p "$(dirname "$out")"
    echo "  GET  $(basename "$out")"
    curl -L --fail --retry 5 --retry-all-errors --connect-timeout 20 --max-time 3600 \
        -C - -o "$out" "$url"
}

check_sha() {
    local file="$1" want="$2" got

    got="$(sha256sum "$file" | cut -d' ' -f1)"
    if [ "$got" != "$want" ]; then
        echo "SHA256 mismatch for $file" >&2
        echo "  want $want" >&2
        echo "  got  $got" >&2
        return 1
    fi
    echo "  OK   $(basename "$file")"
}

echo "== English (Male) voice: Piper en_US-ryan-high =="
fetch "$PIPER/en_US-ryan-high.onnx.json" "$EN/en_US-ryan-high.onnx.json"
fetch "$PIPER/en_US-ryan-high.onnx" "$EN/en_US-ryan-high.onnx"
check_sha "$EN/en_US-ryan-high.onnx" "b3990d7606e183ec8dbfba70a4607074f162de1a0c412e0180d1ff60bb154eca"

echo "== Asante Twi voice: nano-twi (sherpa-onnx) =="
fetch "$NANO/tokens.txt" "$TW/tokens.txt"
fetch "$NANO/README.md" "$TW/README.md"
fetch "$NANO/vocos-22khz-univ.onnx" "$TW/vocos-22khz-univ.onnx"
fetch "$NANO/twi_ep045_steps2.onnx" "$TW/twi_ep045_steps2.onnx"
for f in intonations lfn_dict phondata phondata-manifest phonindex phontab; do
    fetch "$NANO/espeak-ng-data/$f" "$TW/espeak-ng-data/$f"
done
fetch "$NANO/espeak-ng-data/lang/art/lfn" "$TW/espeak-ng-data/lang/art/lfn"
check_sha "$TW/vocos-22khz-univ.onnx" "0574a135aa1db2de6e181050db2ec528496cacd4a4701fc5d7faf9f9804c0081"
check_sha "$TW/twi_ep045_steps2.onnx" "bbc849d5d508f207b66c9c81ee53434af0f1350714f14e862b25d3f476cc987a"

echo
echo "Offline voices are ready in $VOICES"
echo "Install to the OS image with: make -C system install"
