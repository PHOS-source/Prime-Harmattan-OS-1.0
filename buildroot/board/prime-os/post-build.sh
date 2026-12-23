#!/usr/bin/env bash
# Prime OS Buildroot Post-Build Hook
set -euo pipefail

TARGET_DIR="$1"
BOARD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$BOARD_DIR/../../.." && pwd)"

echo "[prime-os] Installing Prime Firewall into target rootfs..."
install -d "$TARGET_DIR/etc/prime-firewall/nftables"
install -d "$TARGET_DIR/etc/prime-firewall/lists/companies"
install -d "$TARGET_DIR/etc/prime-firewall/generated"
install -d "$TARGET_DIR/etc/unbound"
install -d "$TARGET_DIR/var/lib/unbound"

install -m 0755 "$REPO_ROOT/firewall/prime-firewall" "$TARGET_DIR/usr/bin/prime-firewall"
install -m 0644 "$REPO_ROOT/firewall/etc/prime-firewall.conf" "$TARGET_DIR/etc/prime-firewall/prime-firewall.conf"
install -m 0644 "$REPO_ROOT/firewall/etc/nftables/prime-firewall.nft" "$TARGET_DIR/etc/prime-firewall/nftables/prime-firewall.nft"
install -m 0644 "$REPO_ROOT/firewall/etc/unbound/unbound.conf" "$TARGET_DIR/etc/unbound/unbound.conf"

cp -r "$REPO_ROOT/firewall/lists/"* "$TARGET_DIR/etc/prime-firewall/lists/"
chmod +x "$TARGET_DIR/etc/prime-firewall/lists/build-lists.sh"

# Compile blocklists directly into target /etc/prime-firewall/generated
PRIME_FW_CONF="$TARGET_DIR/etc/prime-firewall/prime-firewall.conf" \
PRIME_FW_GEN_DIR="$TARGET_DIR/etc/prime-firewall/generated" \
bash "$TARGET_DIR/etc/prime-firewall/lists/build-lists.sh"

# Download ICANN root hints if network is available during build
if command -v curl >/dev/null 2>&1; then
    curl -fsSL https://www.internic.net/domain/named.root -o "$TARGET_DIR/etc/unbound/root.hints" || true
fi

echo "[prime-os] Installing Prime Shell (MeeGo Harmattan 1.2 UI) & Android Runtime tools..."
install -d "$TARGET_DIR/usr/share/prime-shell/qml"
install -m 0755 "$REPO_ROOT/ui/bin/prime-shell" "$TARGET_DIR/usr/bin/prime-shell"
cp -r "$REPO_ROOT/ui/qml/"* "$TARGET_DIR/usr/share/prime-shell/qml/"
install -m 0755 "$REPO_ROOT/android-runtime/prime-android-setup.sh" "$TARGET_DIR/usr/bin/prime-android-setup"
install -m 0755 "$REPO_ROOT/android-runtime/prime-apk-installer" "$TARGET_DIR/usr/bin/prime-pkg-installer"
install -m 0755 "$REPO_ROOT/android-runtime/prime-android-ctl" "$TARGET_DIR/usr/bin/prime-android-ctl"
install -m 0755 "$REPO_ROOT/android-runtime/prime-apk-convert" "$TARGET_DIR/usr/bin/prime-apk-convert"
install -m 0755 "$REPO_ROOT/android-runtime/prime-device-detect.sh" "$TARGET_DIR/usr/bin/prime-device-detect"
install -m 0755 "$REPO_ROOT/android-runtime/prime-runtime-setup.sh" "$TARGET_DIR/usr/bin/prime-runtime-setup"
install -m 0755 "$REPO_ROOT/dualboot/prime-dualboot" "$TARGET_DIR/usr/bin/prime-dualboot"

# Install device profiles, permissions, sandbox, encryption, and sysctl hardening
install -d "$TARGET_DIR/etc/prime/devices" "$TARGET_DIR/etc/sysctl.d"
cp "$REPO_ROOT/android-runtime/device-profiles/"*.conf "$TARGET_DIR/etc/prime/devices/"
install -m 0644 "$REPO_ROOT/system/etc/prime/permissions.conf" "$TARGET_DIR/etc/prime/permissions.conf"
install -m 0644 "$REPO_ROOT/system/etc/prime/sandbox.conf" "$TARGET_DIR/etc/prime/sandbox.conf"
install -m 0644 "$REPO_ROOT/system/etc/sysctl.d/99-prime-hardening.conf" "$TARGET_DIR/etc/sysctl.d/99-prime-hardening.conf"
install -m 0644 "$REPO_ROOT/system/etc/sysctl.d/99-prime-gestures.conf" "$TARGET_DIR/etc/sysctl.d/99-prime-gestures.conf"
install -m 0644 "$REPO_ROOT/system/etc/prime/gestures.conf" "$TARGET_DIR/etc/prime/gestures.conf"
install -d "$TARGET_DIR/etc/udev/rules.d" "$TARGET_DIR/usr/lib/systemd/system-sleep"
install -m 0644 "$REPO_ROOT/system/etc/udev/rules.d/70-prime-touch.rules" "$TARGET_DIR/etc/udev/rules.d/70-prime-touch.rules"
install -m 0755 "$REPO_ROOT/system/usr/bin/prime-gesture" "$TARGET_DIR/usr/bin/prime-gesture"
install -m 0755 "$REPO_ROOT/system/etc/systemd/system-sleep/prime-gesture" "$TARGET_DIR/usr/lib/systemd/system-sleep/prime-gesture"
install -m 0644 "$REPO_ROOT/system/etc/systemd/system/prime-gesture.service" "$TARGET_DIR/etc/systemd/system/prime-gesture.service"
install -m 0755 "$REPO_ROOT/system/usr/bin/prime-sandbox" "$TARGET_DIR/usr/bin/prime-sandbox"
install -m 0755 "$REPO_ROOT/system/usr/bin/prime-encrypt" "$TARGET_DIR/usr/bin/prime-encrypt"
install -m 0755 "$REPO_ROOT/system/usr/bin/prime-voice-listen" "$TARGET_DIR/usr/bin/prime-voice-listen"
install -m 0644 "$REPO_ROOT/system/etc/prime/android.conf" "$TARGET_DIR/etc/prime/android.conf"
install -d "$TARGET_DIR/etc/systemd/system"
install -m 0644 "$REPO_ROOT/system/etc/systemd/system/prime-binderfs.service" "$TARGET_DIR/etc/systemd/system/prime-binderfs.service"
install -m 0644 "$REPO_ROOT/system/etc/systemd/system/prime-waydroid.service" "$TARGET_DIR/etc/systemd/system/prime-waydroid.service"
install -m 0644 "$REPO_ROOT/system/etc/crypttab" "$TARGET_DIR/etc/crypttab"

# Enable Prime Firewall and Prime Shell systemd units
install -d "$TARGET_DIR/etc/systemd/system/multi-user.target.wants"
ln -sf /etc/systemd/system/prime-firewall.service "$TARGET_DIR/etc/systemd/system/multi-user.target.wants/prime-firewall.service"
ln -sf /etc/systemd/system/prime-ui.service "$TARGET_DIR/etc/systemd/system/multi-user.target.wants/prime-ui.service"

# Prime OS system services (built by the prime-system Buildroot package)
echo "[prime-os] Enabling Prime OS system services (primed, prime-dnsguard)..."
for unit in prime-gesture.service primed.service prime-dnsguard.service prime-waydroid.service; do
    if [ -f "$TARGET_DIR/etc/systemd/system/$unit" ]; then
        ln -sf "/etc/systemd/system/$unit" "$TARGET_DIR/etc/systemd/system/multi-user.target.wants/$unit"
    else
        echo "[prime-os] warning: $unit is missing (set BR2_PACKAGE_PRIME_SYSTEM=y)"
    fi
done
install -d "$TARGET_DIR/etc/systemd/system/sysinit.target.wants"
ln -sf /etc/systemd/system/prime-binderfs.service "$TARGET_DIR/etc/systemd/system/sysinit.target.wants/prime-binderfs.service"
# Ship every APK from the repository where Prime OS looks for APKs.
install -d "$TARGET_DIR/sdcard/PrimeOS/APKs"
for apk in "$REPO_ROOT/APKs"/*.apk "$REPO_ROOT/APKs"/*.xapk "$REPO_ROOT/APKs/Rednote"/*.apk; do
    [ -f "$apk" ] || continue
    rel="${apk#"$REPO_ROOT/APKs/"}"
    install -d "$TARGET_DIR/sdcard/PrimeOS/APKs/$(dirname "$rel")"
    install -m 0644 "$apk" "$TARGET_DIR/sdcard/PrimeOS/APKs/$rel"
    echo "[prime-os] Installed APK $rel"
done

# Large APKs are not in the repository (GitHub 100 MB limit). Warn when they are missing.
for apk in \
    "Subway_Surfers_City_2.8.1.xapk" \
    "base.apk" \
    "Rednote/base.apk"; do
    if [ ! -f "$REPO_ROOT/APKs/$apk" ]; then
        echo "[prime-os] warning: APK $apk is not in APKs/ (see docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md)"
    fi
done

# Add the Phi-4-mini-instruct model to the Prime AOS model folder on the target.
# The source file lives in the Prime Harmattan OS folder on the build laptop.
PHI4_SRC="$REPO_ROOT/Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
if [ -f "$PHI4_SRC" ]; then
    install -d "$TARGET_DIR/sdcard/PrimeOS/models/phi-4-mini-instruct"
    cp "$PHI4_SRC" "$TARGET_DIR/sdcard/PrimeOS/models/phi-4-mini-instruct/"
    echo "[prime-os] Installed Phi-4-mini-instruct model for Prime AOS"
else
    echo "[prime-os] warning: Phi-4-mini-instruct model is missing from $REPO_ROOT/Phi-4-mini-instruct (see docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md)"
fi

# Add the Ministral-3-3B-Instruct model for the .gguf ai model runner.
MINISTRAL_SRC="$REPO_ROOT/Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
if [ -f "$MINISTRAL_SRC" ]; then
    install -d "$TARGET_DIR/sdcard/PrimeOS/models/ministral-3-3b-instruct"
    cp "$MINISTRAL_SRC" "$TARGET_DIR/sdcard/PrimeOS/models/ministral-3-3b-instruct/"
    echo "[prime-os] Installed Ministral-3-3B-Instruct model for .gguf ai model runner"
else
    echo "[prime-os] warning: Ministral-3-3B-Instruct model is missing from $REPO_ROOT/Ministral 3 3b instruct (see docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md)"
fi

# Boot script for the RAM disk. This is the same script that Buildroot's cpio
# helper installs. The ARM64 build packs its own initramfs without the model
# and APK data (see post-image-android.sh).
if [ ! -e "$TARGET_DIR/init" ]; then
    cat > "$TARGET_DIR/init" <<'PRIME_INIT'
#!/bin/sh
# devtmpfs does not get automounted for initramfs
/bin/mount -t devtmpfs devtmpfs /dev

if (exec 0</dev/console) 2>/dev/null; then
    exec 0</dev/console
    exec 1>/dev/console
    exec 2>/dev/console
fi

exec /sbin/init "$@"
PRIME_INIT
    chmod 0755 "$TARGET_DIR/init"
fi

# Lock resolv.conf against DHCP overwrite
chmod 0444 "$TARGET_DIR/etc/resolv.conf" || true
