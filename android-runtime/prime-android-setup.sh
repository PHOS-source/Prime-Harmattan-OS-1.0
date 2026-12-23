#!/usr/bin/env bash
# Prime Android Runtime setup: Waydroid container + ART + BinderFS + ARM translation.
# Targets Linux/Android phones (Pixel, Motorola Signature 27, generic ARM64 GKI).
set -euo pipefail

ACTION="${1:-status}"
CONF="${PRIME_ANDROID_CONF:-/etc/prime/android.conf}"
if [[ -f "$CONF" ]]; then
    # shellcheck source=/dev/null
    . "$CONF"
fi
GMS_MODE="${PRIME_GMS_MODE:-gapps}" # gapps | microg | vanilla
WAYDROID_BIN="${PRIME_WAYDROID_BIN:-waydroid}"
WAYDROID_ROOT="${PRIME_WAYDROID_ROOT:-/var/lib/waydroid}"
SYSTEMCTL="${PRIME_SYSTEMCTL:-systemctl}"

log() { echo "[prime-android] $*"; }

waydroid_ok() { command -v "$WAYDROID_BIN" >/dev/null 2>&1; }

install_waydroid() {
    if waydroid_ok; then
        log "Waydroid is already installed: $(command -v "$WAYDROID_BIN")"
        return 0
    fi
    log "Installing Waydroid (Android container + ART runtime)..."
    if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq || true
        apt-get install -y waydroid
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y waydroid
    elif command -v pacman >/dev/null 2>&1; then
        pacman -Sy --noconfirm waydroid
    elif command -v zypper >/dev/null 2>&1; then
        zypper --non-interactive install waydroid
    else
        echo "[prime-android] No supported package manager. Install the Waydroid package, then run: $0 init" >&2
        return 1
    fi
    waydroid_ok
}

mount_binderfs() {
    mkdir -p /dev/binderfs 2>/dev/null || true
    if ! mountpoint -q /dev/binderfs 2>/dev/null; then
        mount -t binder binder /dev/binderfs 2>/dev/null || true
    fi
}

setup_arm_translation() {
    # ARM apps on ARM64 phones use the phone's native ARM support or libndk/libhoudini.
    local script=""
    for candidate in /usr/bin/waydroid_script "$HOME/waydroid_script/main.py" /opt/waydroid_script/main.py; do
        if [[ -x "$candidate" ]]; then script="$candidate"; break; fi
    done
    if [[ -n "$script" && "${PRIME_ARM_TRANSLATION:-libndk}" != "off" ]]; then
        log "Installing ARM translation (libndk/libhoudini) with waydroid_script..."
        "$script" install libndk >/dev/null 2>&1 || log "ARM translation install skipped (script reported an error)."
    fi
    # Keep the Android runtime config explicit for 64-bit phones.
    if [[ -f "$WAYDROID_ROOT/waydroid.cfg" ]]; then
        grep -q '^waydroid.xdg_runtime_dir' "$WAYDROID_ROOT/waydroid.cfg" 2>/dev/null || true
        grep -q '^prop.ro.dalvik.vm.native.bridge' "$WAYDROID_ROOT/waydroid.cfg" 2>/dev/null || \
            echo "prop.ro.dalvik.vm.native.bridge=libndk_translation.so" >> "$WAYDROID_ROOT/waydroid.cfg"
    fi
}

case "$ACTION" in
    install)
        install_waydroid
        mount_binderfs
        ;;
    init)
        log "Mounting binderfs for Android 7-17 runtime..."
        mount_binderfs
        setup_arm_translation
        if waydroid_ok; then
            if [[ "$GMS_MODE" == "gapps" ]]; then
                log "Initializing Waydroid with Google Play Services (GAPPS)..."
                "$WAYDROID_BIN" init -s GAPPS -f || true
            else
                log "Initializing Waydroid (VANILLA)..."
                "$WAYDROID_BIN" init -s VANILLA -f || true
            fi
        else
            log "Waydroid binary not present; run '$0 install' first."
            exit 1
        fi
        if command -v "$SYSTEMCTL" >/dev/null 2>&1; then
            "$SYSTEMCTL" enable waydroid-container.service >/dev/null 2>&1 || true
        fi
        ;;
    start)
        mount_binderfs
        if waydroid_ok; then
            if command -v "$SYSTEMCTL" >/dev/null 2>&1; then
                "$SYSTEMCTL" start waydroid-container.service >/dev/null 2>&1 || true
            fi
            if ! "$WAYDROID_BIN" status 2>/dev/null | grep -q 'RUNNING'; then
                nohup "$WAYDROID_BIN" session start >/dev/null 2>&1 &
                sleep 1
            fi
            log "Waydroid session started."
        else
            echo "[prime-android] Waydroid is not installed. Run '$0 install init' first." >&2
            exit 1
        fi
        ;;
    boot)
        mount_binderfs
        if waydroid_ok; then
            if command -v "$SYSTEMCTL" >/dev/null 2>&1; then
                "$SYSTEMCTL" start waydroid-container.service >/dev/null 2>&1 || true
            fi
        fi
        ;;
    stop)
        if waydroid_ok; then
            "$WAYDROID_BIN" session stop >/dev/null 2>&1 || true
            if command -v "$SYSTEMCTL" >/dev/null 2>&1; then
                "$SYSTEMCTL" stop waydroid-container.service >/dev/null 2>&1 || true
            fi
        fi
        log "Waydroid stopped."
        ;;
    enable-play-services)
        log "Allowing scoped Play Store / GMS endpoints in Prime Firewall..."
        if command -v prime-firewall >/dev/null 2>&1; then
            prime-firewall disable-company google || true
        fi
        if command -v "$SYSTEMCTL" >/dev/null 2>&1; then
            "$SYSTEMCTL" start waydroid-container.service >/dev/null 2>&1 || true
        fi
        ;;
    status)
        if waydroid_ok; then wd="installed"; else wd="missing"; fi
        if mountpoint -q /dev/binderfs 2>/dev/null; then bf="mounted"; else bf="inactive"; fi
        if [[ -x "$WAYDROID_ROOT/rootfs/system/bin/app_process64" ]]; then art="present"; else art="not ready"; fi
        if [[ -f "$WAYDROID_ROOT/system.img" ]]; then img="present"; else img="missing"; fi
        local_state="stopped"
        if waydroid_ok && "$WAYDROID_BIN" status 2>/dev/null | grep -q 'RUNNING'; then local_state="running"; fi
        echo "Android Compatibility : API 24-37 (Android 7 - Android 17 via Waydroid/ART)"
        echo "Google Services Mode  : $GMS_MODE"
        echo "Waydroid              : $wd"
        echo "Container             : $local_state"
        echo "ART runtime           : $art"
        echo "System image          : $img"
        echo "BinderFS              : $bf"
        ;;
    *)
        echo "Usage: $0 {install|init|start|stop|boot|enable-play-services|status}" >&2
        exit 1
        ;;
esac
