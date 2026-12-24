# Prime Harmattan OS: Code Signing Key and Update Server

This document holds all information about the OS code-signing key and the
update server. Keep a copy offline too.

## 1. Code-signing key

| Item | Value |
| --- | --- |
| Private key | `system/keys/prime-harmattan-os-signing.key` |
| Public certificate | `system/keys/prime-harmattan-os-signing.crt` |
| Algorithm | RSA-4096, SHA-256 detached signature |
| Sign tool | `scripts/sign-os.sh <image> [signature-file]` |
| Key override | Set `PRIME_SIGNING_KEY` to use another key file |

The private key is stored unencrypted in this repository for development
builds. For a public release, move it to an offline machine or encrypted
storage and set `PRIME_SIGNING_KEY` only on that machine.

### Sign an image

```bash
bash scripts/sign-os.sh out/prime-os-rootfs.img
# writes out/prime-os-rootfs.img.sig
```

### Verify an image

```bash
openssl dgst -sha256 -verify \
  <(openssl x509 -in system/keys/prime-harmattan-os-signing.crt -pubkey -noout) \
  -signature out/prime-os-rootfs.img.sig out/prime-os-rootfs.img
```

A valid image prints `Verified OK`. Any changed byte makes the check fail.

### Check the certificate

```bash
openssl x509 -in system/keys/prime-harmattan-os-signing.crt -noout -subject -issuer -dates
```

## 2. Update server

| Item | Value |
| --- | --- |
| Server script | `scripts/update-server.py` |
| Update folder | `updates/` |
| Manifest | `updates/manifest.json` |
| Local address | `http://127.0.0.1:47750` |
| Public address | `https://www.ph-os.com/updates/manifest.json` |
| Manifest `version` | Current OS version (for example `1.0`) |
| Website domain | GitHub Pages: `https://phos-source.github.io/Prime-Harmattan-OS-1.0/` (static site in `site/public/`) |

The server serves `updates/` at `/updates/`. Host it on your own Linux server; the OS website is separate on GitHub Pages
at `/`. It uses only the Python standard library.

### Start the server

```bash
python scripts/update-server.py
# or to serve phones on the local network:
python scripts/update-server.py --host 0.0.0.0 --port 47750
```

The OS checks `https://www.ph-os.com/updates/manifest.json`. In Settings, open
**About OS & Updates** and tap **Check for Updates**. The preview checks the
same manifest through `primed web fetch` and falls back to a clear message when
the server is not reachable.

To make the update server live, host the `updates/` folder on your own Linux host.
folder behind a static web server, reverse proxy, or CDN for that domain, and
holds the domain name for static hosts that read it.

### Publish a signed update

```bash
# 1. Build the new image
# 2. Sign and publish it (the server signs with the OS key)
python scripts/update-server.py --publish out/prime-os-rootfs.img --version 1.1 --notes "Faster boot and new ringtones"
```

This copies the image to `updates/`, signs it with the OS key to
`<image>.sig`, and writes `updates/manifest.json` with:

- `version`, `released`, `notes`
- one `files` entry per image: `name`, `url`, `sha256`, `sig`, `sig_sha256`, `size`

### Check an update by hand

```bash
curl -s http://127.0.0.1:47750/updates/manifest.json
curl -sO http://127.0.0.1:47750/updates/prime-os-rootfs.img
curl -sO http://127.0.0.1:47750/updates/prime-os-rootfs.img.sig
openssl dgst -sha256 -verify \
  <(openssl x509 -in system/keys/prime-harmattan-os-signing.crt -pubkey -noout) \
  -signature prime-os-rootfs.img.sig prime-os-rootfs.img
```

## 3. Update flow on the device

1. Settings asks `primed` to fetch the manifest with `web fetch`.
2. The OS compares `version` with its own version (`1.0`).
3. If the version is new, the OS downloads the image and `.sig` from the URLs
   in the manifest and writes them to `/sdcard/PrimeOS/updates/`.
4. The image is verified with the public certificate before install.
5. Only a valid signature is accepted. A bad signature stops the update.

## 4. Security notes

- Keep the private key out of build images. `post-build.sh` does not copy it.
- Rotate the key by creating a new key/cert pair, signing a transition image,
  and shipping the new public certificate in that image.
- Use HTTPS for `www.ph-os.com` so clients get the manifest and image over TLS.
