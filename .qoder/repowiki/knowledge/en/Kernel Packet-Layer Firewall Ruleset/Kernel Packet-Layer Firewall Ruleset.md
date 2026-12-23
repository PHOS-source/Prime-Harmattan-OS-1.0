---
kind: external_dependency
name: Kernel Packet-Layer Firewall Ruleset
slug: nftables
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

Outbound UDP/TCP port 53, port 853 (DoT), and known DoH resolver IPs on port 443 are dropped for every process except `unbound` (`meta skuid != "unbound"`). Company blocklists (`firewall/lists/companies/*.list`) are compiled into CIDR/ASN ranges and applied at the `nftables output` hook. Rules live in `firewall/etc/nftables/prime-firewall.nft` and are managed by the `prime-firewall` CLI (`strict|balanced|audit|panic` modes). The `prime-firewall.service` unit starts it at boot.