#!/usr/bin/env bash
# Sign a Prime Harmattan OS image with the OS code-signing key.
# Usage: scripts/sign-os.sh <image-file> [signature-file]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEY="${PRIME_SIGNING_KEY:-$ROOT/system/keys/prime-harmattan-os-signing.key}"
CERT="$ROOT/system/keys/prime-harmattan-os-signing.crt"

if [ $# -lt 1 ]; then
  echo "Usage: $0 <image-file> [signature-file]" >&2
  exit 2
fi

IMAGE="$1"
OUT="${2:-$IMAGE.sig}"
if [ ! -f "$IMAGE" ]; then
  echo "sign-os: file not found: $IMAGE" >&2
  exit 1
fi
if [ ! -f "$KEY" ]; then
  echo "sign-os: signing key not found: $KEY" >&2
  exit 1
fi

# RSA-4096 SHA-256 detached signature.
openssl dgst -sha256 -sign "$KEY" -out "$OUT" "$IMAGE"
echo "Signed $IMAGE -> $OUT"
echo "Verify: openssl dgst -sha256 -verify <(openssl x509 -in \"$CERT\" -pubkey -noout) -signature \"$OUT\" \"$IMAGE\""
