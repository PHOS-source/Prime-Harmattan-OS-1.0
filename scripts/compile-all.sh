#!/usr/bin/env bash
# Prime OS: compile every C source file with the portable Zig compiler.
#
# Builds:
#   - system libraries: libprime-common, libprime-config, libprime-sysinfo, libprime-ipc
#   - system programs:  primed, prime-ctl, prime-dnsguard
#   - boot menu:        prime-bootmenu
#
# Targets:
#   arm64  - aarch64-linux-musl (Android phones, static)
#   x86_64 - x86_64-linux-musl  (Prime OS PCs, static)
#
# The QML files need the Qt tools. This script does not build them.
#
# Run: bash scripts/compile-all.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

zig_path() {
    if [ -n "${ZIG:-}" ] && [ -x "${ZIG}" ]; then echo "${ZIG}"; return; fi
    if [ -n "${LOCALAPPDATA:-}" ]; then
        local win
        win="$(cygpath "$LOCALAPPDATA" 2>/dev/null)/prime-toolchain/zig/zig.exe"
        if [ -x "$win" ]; then echo "$win"; return; fi
    fi
    command -v zig 2>/dev/null || true
}

ZIG_BIN="$(zig_path)"
if [ -z "$ZIG_BIN" ]; then
    echo "No compiler found. Run: powershell -ExecutionPolicy Bypass -File ./scripts/setup-compiler.ps1"
    exit 1
fi

echo "Compiler: $("$ZIG_BIN" version) at $ZIG_BIN"
echo "Project:  $ROOT"

LIBS="common config sysinfo ipc net apps tts fs"
DAEMONS="primed prime-ctl prime-dnsguard prime-drivers gguf-ai-model-runner"
FAILED=0
TOTAL=0

build_target() {
    local target="$1"
    local name="$2"
    local dir="$ROOT/out/compiled/$name"
    local cc=("$ZIG_BIN" cc -target "$target" -std=c11 -O2 -Wall -D_GNU_SOURCE -I"$ROOT/system/include")

    echo
    echo "=== $name ($target) ==="
    rm -rf "$dir"
    mkdir -p "$dir/lib" "$dir/bin"

    for n in $LIBS; do
        TOTAL=$((TOTAL + 1))
        printf '  CC      libprime-%s.so\n' "$n"
        if "${cc[@]}" -fPIC -shared -Wl,-soname,"libprime-$n.so.1" \
            -o "$dir/lib/libprime-$n.so.1.0.0" "$ROOT/system/lib/$n.c"; then
            ln -sf "libprime-$n.so.1.0.0" "$dir/lib/libprime-$n.so.1"
            ln -sf "libprime-$n.so.1.0.0" "$dir/lib/libprime-$n.so"
        else
            echo "  FAIL    libprime-$n.so"
            FAILED=$((FAILED + 1))
        fi
    done

    for d in $DAEMONS; do
        TOTAL=$((TOTAL + 1))
        printf '  CC      %s (static)\n' "$d"
        if "${cc[@]}" -static -pthread -o "$dir/bin/$d" \
            "$ROOT/system/daemons/$d.c" \
            "$ROOT/system/lib/common.c" "$ROOT/system/lib/config.c" \
            "$ROOT/system/lib/sysinfo.c" "$ROOT/system/lib/ipc.c" \
            "$ROOT/system/lib/net.c" "$ROOT/system/lib/apps.c" \
            "$ROOT/system/lib/tts.c" "$ROOT/system/lib/fs.c" -lm; then
            :
        else
            echo "  FAIL    $d"
            FAILED=$((FAILED + 1))
        fi
    done

    TOTAL=$((TOTAL + 1))
    printf '  CC      prime-bootmenu (static)\n'
    if "${cc[@]}" -static -o "$dir/bin/prime-bootmenu" "$ROOT/dualboot/prime-bootmenu.c"; then
        :
    else
        echo "  FAIL    prime-bootmenu"
        FAILED=$((FAILED + 1))
    fi
}

build_target aarch64-linux-musl arm64
build_target x86_64-linux-musl x86_64

echo
echo "=== Results: $((TOTAL - FAILED)) of $TOTAL builds passed ==="
echo "Output: $ROOT/out/compiled/arm64  and  $ROOT/out/compiled/x86_64"
for f in "$ROOT"/out/compiled/*/bin/* "$ROOT"/out/compiled/*/lib/*.so.1.0.0; do
    [ -f "$f" ] || continue
    magic="$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')"
    printf '  %-52s %8s bytes  %s\n' "${f#$ROOT/}" "$(stat -c %s "$f")" "$([ "$magic" = "7f454c46" ] && echo ELF || echo "not ELF: $magic")"
done

if [ "$FAILED" -ne 0 ]; then exit 1; fi
