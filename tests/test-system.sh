#!/usr/bin/env bash
# Prime OS system layer test: build the libraries and services, then check
# the primed protocol and the DNS guard on a temporary socket.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYS="$ROOT/system"
CC="${CC:-cc}"
PASS=0
FAIL=0

if ! command -v "$CC" >/dev/null 2>&1; then
    echo "[SKIP] No C compiler ($CC). The system layer test needs a Linux toolchain."
    exit 0
fi

WORK="$(mktemp -d)"
SERVER_PID=""

cleanup() {
    if [ -n "$SERVER_PID" ]; then
        kill "$SERVER_PID" 2>/dev/null || true
        wait "$SERVER_PID" 2>/dev/null || true
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT

check() {
    local name="$1"
    shift
    if "$@"; then
        echo "[PASS] $name"
        PASS=$((PASS + 1))
    else
        echo "[FAIL] $name"
        FAIL=$((FAIL + 1))
    fi
}

echo "=== Prime OS system layer test ==="
echo "work dir: $WORK"

echo "--- build ---"
if ! make -C "$SYS" CC="$CC" BUILD="$WORK/build" all; then
    echo "[FAIL] build libraries and services"
    exit 1
fi

BIN="$WORK/build"
export LD_LIBRARY_PATH="$BIN"

SOCK="$WORK/primed.sock"
printf 'PRIME_FW_MODE="balanced"\n' > "$WORK/fw.conf"
printf 'PRIME_SHELL_CMD="/usr/bin/prime-shell"\nPRIME_POWER_SAVE="saver"\n' > "$WORK/prime.conf"

"$BIN/primed" -s "$SOCK" -c "$WORK/prime.conf" -f "$WORK/fw.conf" > "$WORK/primed.log" 2>&1 &
SERVER_PID=$!

for _ in $(seq 1 50); do
    [ -S "$SOCK" ] && break
    sleep 0.1
done

if [ ! -S "$SOCK" ]; then
    cat "$WORK/primed.log"
    echo "[FAIL] primed did not create $SOCK"
    exit 1
fi

echo "--- protocol ---"
check "primed creates its socket" test -S "$SOCK"

STATUS="$("$BIN/prime-ctl" -s "$SOCK" status)"
check "status replies from primed" grep -q '"service":"primed"' <<< "$STATUS"
check "status reports the firewall mode from config" grep -q '"mode":"balanced"' <<< "$STATUS"
check "status reports the platform config" grep -q '"power":"saver"' <<< "$STATUS"
check "status file is written" test -s "$WORK/status.json"
check "pid file is written" test -s "$WORK/primed.pid"

SYSINFO="$("$BIN/prime-ctl" -s "$SOCK" sysinfo)"
check "sysinfo reports memory" grep -q '"memory_kb"' <<< "$SYSINFO"
check "sysinfo reports load" grep -q '"load":\[' <<< "$SYSINFO"

"$BIN/prime-ctl" -s "$SOCK" notify "system layer test" > /dev/null
EVENTS="$("$BIN/prime-ctl" -s "$SOCK" events)"
check "notify reaches the event ring" grep -q 'system layer test' <<< "$EVENTS"

check "unknown command is refused" \
    bash -c '! "$0" -s "$1" bogus > /dev/null' "$BIN/prime-ctl" "$SOCK"
check "bad firewall mode is refused" \
    bash -c '! "$0" -s "$1" firewall-mode turbo > /dev/null' "$BIN/prime-ctl" "$SOCK"

echo "--- dns guard ---"
printf 'nameserver 8.8.8.8\nnameserver 127.0.0.1\n' > "$WORK/resolv.conf"
"$BIN/prime-dnsguard" -1 -r "$WORK/resolv.conf" \
    -c "$SYS/share/resolv.conf.prime" -s "$SOCK"
check "dnsguard restores the loopback resolver" grep -q 'nameserver 127.0.0.1' "$WORK/resolv.conf"
check "dnsguard removes the third-party resolver" \
    bash -c '! grep -q "8.8.8.8" "$0"' "$WORK/resolv.conf"
EVENTS="$("$BIN/prime-ctl" -s "$SOCK" events)"
check "dnsguard reports the block to primed" grep -q 'Blocked third-party DNS 8.8.8.8' <<< "$EVENTS"

printf 'nameserver 127.0.0.1\n' > "$WORK/clean.conf"
cp "$WORK/clean.conf" "$WORK/clean.orig"
"$BIN/prime-dnsguard" -1 -r "$WORK/clean.conf" \
    -c "$SYS/share/resolv.conf.prime" -s "$SOCK"
check "dnsguard leaves a loopback-only file alone" cmp -s "$WORK/clean.conf" "$WORK/clean.orig"

echo "--- shutdown ---"
kill "$SERVER_PID"
wait "$SERVER_PID" 2>/dev/null || true
SERVER_PID=""
sleep 0.2
check "primed removes its socket on exit" bash -c '[ ! -S "$0" ]' "$SOCK"

echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
