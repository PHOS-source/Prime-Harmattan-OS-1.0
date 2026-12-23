# Prime Harmattan OS

**Prime Harmattan OS** is a privacy-first Linux operating system built around three pillars:

1. **Latest Mainline Linux Kernel** — Dynamically resolves and compiles the newest stable release from `kernel.org` with hardened networking (`nftables`), DRM/KMS/Wayland graphics, and minimal telemetry attack surface.
2. **MeeGo Harmattan 1.2 UI ("Prime Shell")** — A faithful, modern Qt6/QML Wayland shell inspired by Nokia N9 / MeeGo 1.2 Harmattan:
   - Signature **3-pane swipe home**: *Events* feed, *Applications Launcher* (4-column squircle grid), and *Open Applications* live switcher.
   - **Edge-swipe multitasking** to minimize running apps back to the switcher or dismiss cards.
   - **Pull-down Status Bar** with quick toggles and live Prime Firewall status pill.
3. **Prime Firewall** — Kernel-level & DNS-level anti-tracking defense:
   - **Zero Third-Party DNS**: Runs a local **Unbound** recursive resolver talking directly to ICANN root DNS servers with DNSSEC—never Google (`8.8.8.8`), Cloudflare (`1.1.1.1`), Quad9, or ISP DNS.
   - **Anti-DNS-Leak Enforcement**: `nftables` drops outbound UDP/TCP port `53`, port `853` (DoT), and known DoH resolvers from any process other than `unbound`.
   - **Big-Company & Tracker Blocking**: Modular per-company blocklists (domains sinkholed in Unbound + CIDR/ASN IP ranges dropped in `nftables`) for Google/Alphabet, Meta, Microsoft, Amazon, Apple, and ByteDance—each toggleable and customizable.

---

## Folder Structure

```
PrimeOS/
├── config/          # Global OS config & Linux kernel config fragment
├── buildroot/       # Buildroot external tree (defconfig, GRUB, rootfs overlay, post-build/image)
├── firewall/        # Prime Firewall CLI, Unbound config, nftables rules, company blocklists
├── ui/              # MeeGo Harmattan 1.2 Qt6/QML shell (Prime Shell)
├── system/          # System libraries (libprime-*) and services (primed, DNS guard)
├── scripts/         # Kernel fetcher, Linux ISO builder, Windows WSL2/QEMU setup & run scripts
├── tests/           # Automated verification scripts (Windows PowerShell + Linux shell)
└── preview/         # Standalone interactive Prime Harmattan OS UI + Prime Firewall simulator (HTML5)
```

---

## Quick Start

### 1. Preview & Test Immediately on Windows
Open [`preview/index.html`](preview/index.html) in any browser to test the **MeeGo Harmattan 1.2 UI** and **Prime Firewall** simulator (interactive swipe panes, terminal commands, live packet/DNS blocking, and company toggles).

Run the project verification suite in PowerShell:
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\verify-prime-os.ps1
```

### 2. Build & Boot the Real Linux Kernel ISO on Windows (via WSL2 + QEMU)
1. Install WSL2 (Ubuntu) and QEMU from an elevated PowerShell prompt:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup-wsl-and-qemu.ps1
   ```
2. Inside WSL2 Ubuntu, build the latest Linux kernel and bootable `prime-os.iso`:
   ```bash
   make build
   ```
3. Boot **Prime Harmattan OS** in QEMU:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\run-qemu.ps1
   ```
   Or from Linux/WSL: `make run`

### 3. System Libraries & Services
The `system/` tree is part of the OS image and can also be built alone:
```bash
make system          # shared libraries + primed, prime-ctl, prime-dnsguard
make install-system  # install into /usr (root)
make test-system     # build and test the primed protocol (needs cc)
```
- `libprime-common`, `libprime-config`, `libprime-sysinfo` and `libprime-ipc` are shared C libraries installed in `/usr/lib` with headers in `/usr/include/prime`.
- `primed` is the platform daemon. It serves system state and events on `/run/prime/primed.sock` and writes `/run/prime/status.json`.
- `prime-ctl status | sysinfo | events | notify <text> | firewall-mode <mode>` asks the daemon from the terminal.
- `prime-dnsguard` puts `/etc/resolv.conf` back on `127.0.0.1` if another program changes it.
- `libprime-net`, `libprime-apps`, `libprime-tts` and `libprime-fs` give the apps and Prime AOS internet access, stored app data (Web, Mail, Contacts, Messaging, Weather), offline voices and file system state. `prime-ctl` has the same commands (`net-get`, `mail send`, `contacts add`, `weather set`, `voices find`).
- `prime-drivers list | check` reports file systems and drivers from `/etc/prime/drivers.conf`; `/etc/fstab` holds the default mounts.
- Offline voices for Prime-1 are saved in `system/share/prime/voices`: English (Male) (`en-male`, Piper) and Asante Twi (`tw-asante`, nano-twi sherpa-onnx). They install to `/usr/share/prime/voices` and need no network. Run `bash scripts/fetch-voices.sh` to download them again, and `bash scripts/check-errors.sh` to run the static error checks.
- See [`system/README.md`](system/README.md) for the protocol and the systemd hardening.

---

## Customization

- **OS & Kernel flags**: Edit [`config/prime-os.conf`](config/prime-os.conf), [`config/kernel/prime-x86_64.fragment`](config/kernel/prime-x86_64.fragment), and [`config/kernel/prime-arm64-android.fragment`](config/kernel/prime-arm64-android.fragment).
- **Android Phones & Infinix Smart 20 Guide**: See [`docs/ANDROID_AND_INFINIX_SMART_20.md`](docs/ANDROID_AND_INFINIX_SMART_20.md) for ARM64 smartphone hardware requirements, `make build-android`, the dual-boot image (`scripts/build-dualboot-image.sh`), and `scripts/push-and-setup-dualboot.ps1` (copies `prime-os-rootfs.img` to `/sdcard/PrimeOS/`).
- **Dual-boot on any Android phone**: the OS installs `/usr/bin/prime-dualboot` (source: [`dualboot/prime-dualboot`](dualboot/prime-dualboot)). On the phone run `prime-dualboot detect`, `install`, `next prime|android`, `boot`, `status` or `recover`. It keeps the stock boot image and uses a restart hook (Magisk/KernelSU `service.d`, or Termux:Boot with proot). The boot menu offers Prime Harmattan OS, Android, Recovery and Power off, and Android starts in safe mode after 3 failed Prime Harmattan OS boots. On Windows use `scripts/setup-dualboot-any-phone.ps1`.
- **Firewall policy & company toggles**: Edit [`firewall/etc/prime-firewall.conf`](firewall/etc/prime-firewall.conf), [`firewall/lists/allowlist.conf`](firewall/lists/allowlist.conf), or individual files in [`firewall/lists/companies/`](firewall/lists/companies/).
- **UI theme & layout**: Edit [`ui/qml/theme/HarmattanTheme.qml`](ui/qml/theme/HarmattanTheme.qml) and [`ui/qml/main.qml`](ui/qml/main.qml).
