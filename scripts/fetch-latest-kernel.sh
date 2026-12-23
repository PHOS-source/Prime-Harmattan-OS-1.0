#!/usr/bin/env bash
# Queries kernel.org for the latest stable mainline Linux kernel version and downloads it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DL_DIR="${ROOT_DIR}/out/downloads"
mkdir -p "$DL_DIR"

RELEASES_JSON="$(curl -fsSL https://www.kernel.org/releases.json)"
LATEST_VERSION="$(printf '%s' "$RELEASES_JSON" | python3 -c '
import json, sys
data = json.load(sys.stdin)
for rel in data.get("releases", []):
    if rel.get("moniker") == "stable":
        print(rel["version"])
        break
')"

if [[ -z "$LATEST_VERSION" ]]; then
    echo "Error: Could not resolve latest stable Linux kernel from kernel.org" >&2
    exit 1
fi

echo "$LATEST_VERSION" > "${ROOT_DIR}/out/latest-kernel.version"
echo "[prime-os] Latest stable Linux kernel: $LATEST_VERSION"

TARBALL="linux-${LATEST_VERSION}.tar.xz"
MAJOR="${LATEST_VERSION%%.*}"
URL="https://cdn.kernel.org/pub/linux/kernel/v${MAJOR}.x/${TARBALL}"

if [[ ! -f "${DL_DIR}/${TARBALL}" ]]; then
    echo "[prime-os] Downloading ${URL}..."
    curl -fL "$URL" -o "${DL_DIR}/${TARBALL}"
fi
