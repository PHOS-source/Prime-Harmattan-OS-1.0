# Prime Firewall

**Prime Firewall** is Prime OS's built-in privacy firewall designed to stop tracking at both the **DNS layer** and the **kernel packet layer**.

## How It Works

1. **No Third-Party DNS (Root-Recursive Unbound)**
   - `/etc/resolv.conf` points strictly to `127.0.0.1`.
   - **Unbound** resolves domain names by querying ICANN root servers and authoritative nameservers directly with **QNAME minimization** and **DNSSEC**—never forwarding your DNS history to Google (`8.8.8.8`), Cloudflare (`1.1.1.1`), Quad9, or ISP resolvers.
2. **Kernel Anti-DNS-Leak (`nftables`)**
   - Outbound UDP/TCP port `53` and DNS-over-TLS (`853`) are **blocked** for every user/process except the `unbound` daemon (`meta skuid != "unbound"`).
   - Known third-party DNS and DNS-over-HTTPS (DoH) resolver IPs are dropped on port `443` as well so browsers/apps cannot silently tunnel DNS out.
3. **Big-Company & Telemetry Packet Blocking**
   - Domains listed in `lists/companies/*.list` are sinkholed in Unbound (`always_nxdomain`).
   - Telemetry/corporate CIDR ranges listed in `lists/companies/*.list` are dropped at the Linux kernel `nftables` `output` hook before any TCP/UDP packet leaves the interface.

4. **Operator Request Prompt (`output` policy drop)**
   - Every app packet and third-party DNS request passes the Prime Firewall gate.
   - The firewall mode decides the action:
     - **Strict**: the Prime Operator allows or blocks each DNS request and network packet.
     - **Balanced**: open apps, and Messages and Mail, can send and receive. Requests from closed apps (not in the background) are shown in Prime Firewall for the Prime Operator to decide.
     - **Audit**: open apps are allowed and logged. Requests from closed apps are shown for the Prime Operator to decide. Messages and Mail are not auto-allowed by the firewall; the Prime Operator decides.
     - **Panic**: all DNS requests and network packets are blocked.
   - The Prime Firewall panel shows each waiting request with **Allow** and **Block**.
   - On allow, the host is added to `operator_allowed_v4` / `operator_allowed_v6`. On block, the packet is dropped.
   - Other packets log the prefix `[PRIME-FW REQUEST]` and drop.
5. **OS Encryption**
   - The OS volume `/dev/root` uses LUKS2 (dm-crypt), AES-256-XTS and Argon2id.

## CLI Usage (`prime-firewall`)

```sh
prime-firewall status
prime-firewall mode strict        # strict | balanced | audit | panic
prime-firewall disable-company apple
prime-firewall enable-company google
prime-firewall allow example.org
prime-firewall check-domain analytics.google.com
prime-firewall rebuild
prime-firewall reload
```
