#!/usr/bin/env bash
# Prime Firewall Linux Verification Script
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FW_DIR="$ROOT_DIR/firewall"

echo "[test-firewall] Building generated Unbound & nftables blocklists..."
bash "$FW_DIR/lists/build-lists.sh"

UNBOUND_GEN="$FW_DIR/generated/unbound-block.conf"
NFT_GEN="$FW_DIR/generated/nft-block.nft"

test -s "$UNBOUND_GEN"
test -s "$NFT_GEN"

if grep -qi "forward-zone" "$FW_DIR/etc/unbound/unbound.conf"; then
    echo "FAIL: unbound.conf must not configure third-party forward-zone" >&2
    exit 1
fi

grep -q 'local-zone: "google-analytics.com." always_nxdomain' "$UNBOUND_GEN"
grep -q '8.8.8.8/32' "$NFT_GEN"
grep -q '1.1.1.1/32' "$NFT_GEN"

if command -v nft >/dev/null 2>&1; then
    echo "[test-firewall] Checking nftables syntax..."
    nft -c -f "$NFT_GEN"
fi

echo "[test-firewall] PASS: Prime Firewall rules and lists verified."
