#!/usr/bin/env python3
"""Prime Harmattan OS update server.

Serves the update folder (updates/) over HTTP so the OS can check for and
download signed OS images. Uses only the Python standard library.

Usage:
  python scripts/update-server.py                  # serve on 127.0.0.1:47750
  python scripts/update-server.py --port 8080 --host 0.0.0.0
  python scripts/update-server.py --publish out/prime-os-rootfs.img --version 1.1 --notes "Faster boot"
  python scripts/update-server.py --init

The public address is https://www.ph-os.com/updates/ when the folder is hosted
behind a reverse proxy or static host with that domain.
"""
import argparse
import datetime
import hashlib
import http.server
import json
import os
import shutil
import socketserver
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UPDATE_DIR = os.path.join(ROOT, "updates")
MANIFEST = os.path.join(UPDATE_DIR, "manifest.json")
KEY = os.environ.get("PRIME_SIGNING_KEY", os.path.join(ROOT, "system", "keys", "prime-harmattan-os-signing.key"))
CERT = os.path.join(ROOT, "system", "keys", "prime-harmattan-os-signing.crt")


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_manifest():
    if os.path.isfile(MANIFEST):
        with open(MANIFEST, "r", encoding="utf-8") as f:
            return json.load(f)
    return {"product": "Prime Harmattan OS", "channel": "stable", "version": "1.0", "released": "", "notes": "", "files": []}


def save_manifest(m):
    os.makedirs(UPDATE_DIR, exist_ok=True)
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        json.dump(m, f, indent=2)
        f.write("\n")


def publish(image, version, notes):
    if not os.path.isfile(image):
        print("update-server: image not found:", image, file=sys.stderr)
        sys.exit(1)
    os.makedirs(UPDATE_DIR, exist_ok=True)
    name = os.path.basename(image)
    target = os.path.join(UPDATE_DIR, name)
    if os.path.abspath(image) != os.path.abspath(target):
        shutil.copy2(image, target)
    sig = target + ".sig"
    openssl = shutil.which("openssl")
    if not openssl:
        print("update-server: openssl not found, cannot sign the image", file=sys.stderr)
        sys.exit(1)
    if not os.path.isfile(KEY):
        print("update-server: signing key not found:", KEY, file=sys.stderr)
        sys.exit(1)
    subprocess.check_call([openssl, "dgst", "-sha256", "-sign", KEY, "-out", sig, target])
    m = load_manifest()
    entry = {
        "name": name,
        "url": "/updates/" + name,
        "sha256": sha256_file(target),
        "sig": "/updates/" + os.path.basename(sig),
        "sig_sha256": sha256_file(sig),
        "size": os.path.getsize(target),
    }
    m["version"] = version
    m["released"] = datetime.datetime.utcnow().strftime("%Y-%m-%d")
    m["notes"] = notes or ""
    m["files"] = [e for e in m.get("files", []) if e.get("name") != name] + [entry]
    save_manifest(m)
    print("published", name, "as version", version)
    print("manifest:", MANIFEST)


def serve(host, port):
    os.makedirs(UPDATE_DIR, exist_ok=True)
    if not os.path.isfile(MANIFEST):
        save_manifest(load_manifest())
    web = os.path.join(ROOT, "preview")

    class Handler(http.server.SimpleHTTPRequestHandler):
        def translate_path(self, path):
            clean = path.split("?", 1)[0]
            if clean.startswith("/updates/"):
                rel = clean[len("/updates/"):]
                return os.path.join(UPDATE_DIR, os.path.normpath(rel).lstrip("/\\"))
            if clean in ("/", "/index.html"):
                return os.path.join(web, "index.html")
            rel = clean.lstrip("/")
            if rel == "updates" or rel.startswith("updates/"):
                return os.path.join(UPDATE_DIR, rel[len("updates"):].lstrip("/"))
            return os.path.join(web, rel)

        def end_headers(self):
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Cache-Control", "no-store")
            super().end_headers()

        def log_message(self, fmt, *args):
            sys.stderr.write("[update-server] " + (fmt % args) + "\n")

    class Server(socketserver.ThreadingTCPServer):
        allow_reuse_address = True

    with Server((host, port), Handler) as srv:
        print("Prime OS update server: http://%s:%d" % (host, port))
        print("  manifest: http://%s:%d/updates/manifest.json" % (host, port))
        print("  website : http://%s:%d/index.html" % (host, port))
        srv.serve_forever()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=47750)
    ap.add_argument("--publish", help="image file to sign and publish")
    ap.add_argument("--version", default="")
    ap.add_argument("--notes", default="")
    ap.add_argument("--init", action="store_true", help="write the default manifest")
    a = ap.parse_args()
    if a.publish:
        publish(a.publish, a.version or load_manifest().get("version", "1.0"), a.notes)
        return
    if a.init:
        save_manifest(load_manifest())
        print("manifest:", MANIFEST)
        return
    serve(a.host, a.port)


if __name__ == "__main__":
    main()
