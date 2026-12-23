#!/usr/bin/env python3
"""Generate the Prime Harmattan OS boot animation with Seedance 2.5.

The boot sequence in ui/qml/components/BootAnimation.qml and preview/index.html
uses three still frames (ui/qml/assets/boot/boot-1..3.jpg). This script asks
Seedance 2.5 for a short cinematic clip, downloads it, and replaces those three
stills with frames taken from the clip.

Requires:
  ARK_API_KEY  BytePlus ModelArk API key (https://ai.byteplus.com/ark)
  ffmpeg       on PATH, or set FFMPEG to its full path (to extract the stills)

Usage:
  ARK_API_KEY=... python scripts/make-boot-seedance.py
  python scripts/make-boot-seedance.py "extra prompt words"
"""
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "https://ark.ap-southeast.bytepluses.com/api/v3/contents/generations/tasks"
MODEL = "dreamina-seedance-2-5-260628"

PROMPT = (
    "Cinematic sci-fi boot animation for a phone OS called Prime Harmattan OS. "
    "Pitch-black deep space. A tiny seed of light ignites at the center, then ribbons of five "
    "glowing colors (emerald green, electric cyan, violet purple, warm orange, golden yellow) "
    "spiral and wrap into a floating glass globe of liquid neon light. The globe rises over a "
    "dark glowing planet horizon while dust particles and soft volumetric light drift. "
    "Slow elegant camera push-in, dramatic, ultra detailed, smooth 5-second sequence, "
    "no text, no letters, no logos, no watermark."
)


def post_json(url, payload, key):
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=data, method="POST", headers={
        "Content-Type": "application/json",
        "Authorization": "Bearer " + key,
    })
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.loads(res.read().decode("utf-8"))


def get_json(url, key):
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + key})
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.loads(res.read().decode("utf-8"))


def download(url, dest):
    req = urllib.request.Request(url)
    with urllib.request.urlopen(req, timeout=300) as res, open(dest, "wb") as f:
        shutil.copyfileobj(res, f)


def extract_stills(video, ffmpeg):
    # 5-second clip: take three moments that match the boot sequence rhythm.
    out_dirs = [ROOT / "ui" / "qml" / "assets" / "boot", ROOT / "preview" / "assets" / "boot"]
    for d in out_dirs:
        d.mkdir(parents=True, exist_ok=True)
    times = [("boot-1.jpg", "0.6"), ("boot-2.jpg", "2.1"), ("boot-3.jpg", "3.6")]
    for name, ts in times:
        target = out_dirs[0] / name
        subprocess.run([
            ffmpeg, "-y", "-ss", ts, "-i", str(video), "-frames:v", "1",
            "-q:v", "2", str(target)
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        shutil.copyfile(target, out_dirs[1] / name)
        print("saved", target.relative_to(ROOT), "and", (out_dirs[1] / name).relative_to(ROOT))


def main():
    key = os.environ.get("ARK_API_KEY") or os.environ.get("SEEDANCE_API_KEY")
    if not key:
        print("ARK_API_KEY is not set. Get a Seedance 2.5 key at https://ai.byteplus.com/ark/region:ap-southeast-1/apiKey")
        print("Then run: ARK_API_KEY=... python scripts/make-boot-seedance.py")
        return 1
    extra = " ".join(sys.argv[1:]).strip()
    prompt = PROMPT + ((" " + extra) if extra else "")
    body = {
        "model": MODEL,
        "content": [{"type": "text", "text": prompt}],
        "ratio": "16:9",
        "duration": 5,
        "resolution": "720p",
        "generate_audio": False,
        "watermark": False,
    }
    try:
        created = post_json(API, body, key)
    except urllib.error.HTTPError as e:
        print("Seedance request failed:", e.code, e.read().decode("utf-8", "replace"))
        return 1
    task_id = created.get("id")
    if not task_id:
        print("No task id in response:", created)
        return 1
    print("Seedance 2.5 task started:", task_id)
    video_url = None
    for _ in range(90):
        time.sleep(10)
        try:
            task = get_json(API + "/" + task_id, key)
        except urllib.error.HTTPError as e:
            print("Poll failed:", e.code, e.read().decode("utf-8", "replace"))
            return 1
        status = task.get("status")
        print("status:", status)
        if status == "succeeded":
            video_url = (task.get("content") or {}).get("video_url")
            break
        if status in ("failed", "cancelled", "expired"):
            print("Seedance task ended:", status, task.get("error"))
            return 1
    if not video_url:
        print("Seedance task did not finish in time. Task id:", task_id)
        return 1
    media = ROOT / "preview" / "media"
    media.mkdir(parents=True, exist_ok=True)
    video = media / "boot-seedance.mp4"
    download(video_url, video)
    print("saved", video.relative_to(ROOT))
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if not ffmpeg:
        print("ffmpeg is not installed, so the three boot stills were not replaced.")
        print("Install ffmpeg, or extract 3 frames from", video.relative_to(ROOT),
              "to ui/qml/assets/boot/boot-1..3.jpg and preview/assets/boot/boot-1..3.jpg")
        return 0
    extract_stills(video, ffmpeg)
    print("Boot stills replaced. Reload the preview and rebuild the OS image.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
