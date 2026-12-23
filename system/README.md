# Prime Harmattan OS System Libraries & Services

The system layer gives the shell, the terminal and the firewall tools one
place to read platform state and one place to change it. Everything here is
small POSIX C, built with a plain Makefile, so the Buildroot cross toolchain
builds it without extra dependencies.

## Libraries (`libprime-*`)

| Library | File | What it does |
| --- | --- | --- |
| `libprime-common` | `lib/common.c` | Logging (stderr or syslog), `mkdir -p`, atomic file writes, JSON escaping, ISO-8601 time |
| `libprime-config` | `lib/config.c` | Load and rewrite `KEY=value` config files, keeping comments and key order |
| `libprime-sysinfo` | `lib/sysinfo.c` | Load average, uptime, memory, swap, CPU count, network counters and battery from `/proc` and `/sys` |
| `libprime-ipc` | `lib/ipc.c` | UNIX socket server and client, one request line in and one JSON line out |
| `libprime-net` | `lib/net.c` | Internet access: URL parsing, online check, HTTP GET with sockets and HTTPS GET with the system curl tool |
| `libprime-apps` | `lib/apps.c` | App data APIs for Web history, Mail, Contacts, Messaging and Weather under `/var/lib/prime/apps` |
| `libprime-tts` | `lib/tts.c` | Offline voice registry: finds the installed English (Male) and Asante Twi voices in `/usr/share/prime/voices` |
| `libprime-fs` | `lib/fs.c` | File and directory state, free space (`statvfs`) and mounted file systems from `/proc/mounts` |

Headers are installed to `/usr/include/prime/`.
Libraries are installed to `/usr/lib/` as `libprime-<name>.so.1.0.0` with
`.so.1` and `.so` links.

## Services

| Service | Binary | Port/socket | Unit |
| --- | --- | --- | --- |
| Platform daemon | `/usr/sbin/primed` | `/run/prime/primed.sock` | `primed.service` |
| DNS guard | `/usr/sbin/prime-dnsguard` | talks to `primed` | `prime-dnsguard.service` |
| Driver check | `/usr/sbin/prime-drivers` | reads `/etc/prime/drivers.conf` | — |
| Client | `/usr/sbin/prime-ctl` | connects to `primed` | — |

### `primed`

Owns the platform socket and answers one request per connection:

```
status                 platform, firewall mode, load and battery as JSON
sysinfo                load, memory, swap, network counters
events                 up to 32 recent events (the shell Events pane)
notify <text>          add an event
firewall-mode <mode>   run prime-firewall mode strict|balanced|audit|panic
reload                 reload /etc/prime/prime.conf and the firewall config
ping, version
```

### App APIs and internet access

The same socket also serves the built-in apps and Prime AOS. Use `|`
between fields that hold spaces.

```
net-check                              is the device online?
net-get <url>                          fetch a URL through Prime Firewall
web fetch <url> | web history         Web app: fetch a page, list history
contacts list [q]                      Contacts app: list or search
contacts add <Name>|<Phone>
contacts remove <Name>
contacts count
messages threads
messages read <thread>
messages send <thread>|<text>
mail list [q]
mail send <to>|<subject>|<body>
mail read <id> | mail unread
weather get | weather set <json>
voices list | voices find <en|tw> [male|female]
```

App data lives in `/var/lib/prime/apps/<app>/` as tab separated text files
(one record per line): `contacts/contacts.tsv`, `mail/mail.tsv`,
`messages/<thread>.log`, `weather/cache.json`, `web/history.tsv`.
The preview keeps the same API in JavaScript as `PrimeAPI`.

```sh
prime-ctl net-get http://example.com
prime-ctl contacts add "Kofi Mensah|+233 24 000 0000"
prime-ctl mail send "ama@example.com|Hello|How are you?"
prime-ctl voices find en male
```

### `.gguf ai model runner` (`gguf-ai-model-runner`)

`/usr/bin/gguf-ai-model-runner` (old name `prime-aos` is kept as a symlink)
loads a GGUF file and runs it on the CPU with no network and no extra
libraries. It runs both **Phi-4-mini-instruct** (`phi3` architecture) and
**Ministral-3-3B-Instruct** (`mistral3` architecture), with GPT-2 BPE
tokenization and the F32, Q4_K, Q5_K and Q6_K tensor types in the Q4_K_M
files. A precomputed RoPE cos/sin table makes both models faster.

```sh
# .gguf ai model runner
./gguf-ai-model-runner --info
./gguf-ai-model-runner "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf" -p "Hello" -n 64
./gguf-ai-model-runner "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf" -p "Hello" -n 64
./gguf-ai-model-runner "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf" -i
```

On the phone the model files live in
`/sdcard/PrimeOS/models/phi-4-mini-instruct/` and
`/sdcard/PrimeOS/models/ministral-3-3b-instruct/`. When no path is given the
runner looks for Phi-4 first, then the local `Phi-4-mini-instruct` folder, then
Ministral in `/sdcard/PrimeOS/models/ministral-3-3b-instruct/` and the local
`Ministral 3 3b instruct` folder.

Options: `-p` prompt, `--raw` skip the chat template, `--system` system prompt,
`-n` reply length, `-c` context size (default 1024), `-t` temperature (0 =
greedy), `--top-p`, `--seed`, `-i` interactive. The runner picks the right
chat template (`<|system|>` for Phi-4, `[SYSTEM_PROMPT]`/`[INST]` for
Ministral) from the GGUF architecture.

### Offline voices and drivers

- Offline voices live in `/usr/share/prime/voices`: `en-male` (English male,
  Piper `en_US-ryan-high`) and `tw-asante` (Asante Twi, nano-twi sherpa-onnx).
  `voices.json` lists them with sizes and SHA256 hashes. Run
  `scripts/fetch-voices.sh` to download them again.
- `/etc/prime/drivers.conf` lists the file systems and drivers Prime OS
  needs. `prime-drivers list` prints JSON, `prime-drivers check` exits 1 when
  a required driver is missing. `/etc/fstab` holds the default mounts.

It also writes `/run/prime/status.json` every 5 seconds and
`/run/prime/primed.pid` at start.

```sh
prime-ctl status
prime-ctl notify "Hello from the terminal"
prime-ctl firewall-mode balanced
```

### `prime-dnsguard`

Checks `/etc/resolv.conf` every 5 seconds. If a name server that is not on
loopback appears (a DHCP client or a VPN tool can add one), it writes
`/usr/share/prime/resolv.conf.prime` back, sets mode `0444`, and sends an
event to `primed` so the block is visible in the UI.

### Hardening

Both units use systemd sandboxing: `NoNewPrivileges`, `ProtectSystem`,
`ProtectHome`, `PrivateTmp`, `RestrictAddressFamilies`, `RestrictNamespaces`,
`LockPersonality`, `MemoryDenyWriteExecute` and `SystemCallFilter=@system-service`.
`primed` can write only `/run/prime`, `/var/lib/prime` and `/etc/prime-firewall`.

### OS encryption and firewall prompt

- The OS volume `/dev/root` uses LUKS2 (dm-crypt) with AES-256-XTS and Argon2id.
- `dm_crypt` is a required driver in `/etc/prime/drivers.conf`.
- `/etc/prime/prime.conf` and `/etc/prime-firewall.conf` enable the Operator prompt for every app packet and third-party DNS request.
- `pmbootstrap` / Buildroot initramfs unlocks the volume before `/etc/fstab` mounts it.

## Build and test

```sh
make -C system              # build libraries and binaries
make system                 # same, from the repo root
sudo make -C system install # install into the running system
make test-system            # build and run the protocol test (needs cc)
```

The buildroot package `prime-system` builds the same tree with the target
toolchain. `BR2_PACKAGE_PRIME_SYSTEM=y` installs the libraries, the services,
the units and the `prime` group, and the post-build hook enables both units.
