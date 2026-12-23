---
kind: external_dependency
name: LUKS2 Root Volume Encryption (AES-256-XTS + Argon2id)
slug: luks2-dm-crypt
category: external_dependency
category_hints:
    - auth_protocol
scope:
    - '**'
---

The OS volume `/dev/root` is encrypted with LUKS2 (dm-crypt) using AES-256-XTS and Argon2id. `dm_crypt` is listed as a required driver in `/etc/prime/drivers.conf`. The pmbootstrap/Buildroot initramfs unlocks the volume before `/etc/fstab` mounts it. Keys/signing material lives in `system/keys/` (`prime-harmattan-os-signing.crt`, `prime-harmattan-os-signing.key`).