---
kind: external_dependency
name: Latest Mainline Linux Kernel from kernel.org
slug: linux-kernel-mainline
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

Prime Harmattan OS dynamically resolves and compiles the newest stable release from `kernel.org` rather than pinning a vendor tree. Kernel config fragments live under `config/kernel/` (`prime-arm64-android.fragment`, `prime-x86_64.fragment`) and are merged into the Buildroot defconfigs (`buildroot/configs/prime_os_arm64_android_defconfig`, `prime_os_x86_64_defconfig`). DRM/KMS/Wayland graphics and hardened networking are enabled via these fragments; the fetcher script is `scripts/fetch-latest-kernel.sh`. This is the foundational platform — everything else (Buildroot rootfs, dualboot, Android runtime) boots against it.