---
kind: external_dependency
name: HTTP(S) Client via System curl
slug: curl
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

`libprime-net` performs HTTP GET and HTTPS GET by invoking the system `curl` tool rather than linking a library directly. This keeps the runtime dependency surface small and lets the OS package manager supply curl.