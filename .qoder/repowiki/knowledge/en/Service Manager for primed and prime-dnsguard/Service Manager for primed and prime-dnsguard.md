---
kind: external_dependency
name: Service Manager for primed and prime-dnsguard
slug: systemd
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

Two services are installed: `primed.service` (platform daemon on `/run/prime/primed.sock`) and `prime-dnsguard.service`. Both use systemd sandboxing (`NoNewPrivileges`, `ProtectSystem`, `ProtectHome`, `PrivateTmp`, `RestrictAddressFamilies`, `RestrictNamespaces`, `LockPersonality`, `MemoryDenyWriteExecute`, `SystemCallFilter=@system-service`). The post-build hooks in `buildroot/board/prime-os/post-image.sh` enable them during image creation.