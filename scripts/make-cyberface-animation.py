#!/usr/bin/env python3
"""Turn the Prime-E cyberface stills into real talking-head animations.

The Prime Assistant popup (ui/qml/components/PrimeAssistantPopup.qml) and the
browser preview (preview/index.html) already auto-play an animated cyberface when
a matching video/animated asset exists next to the still portrait:

    ui/qml/assets/cyberface-male.jpg    -> cyberface-male.mp4  / cyberface-male.webp
    ui/qml/assets/cyberface-female.jpg  -> cyberface-female.mp4 / cyberface-female.webp

This script feeds each still to BytePlus Seedance 2.5 image-to-video so the SAME
portrait is animated (subtle breathing, blinking, head micro-movement and mouth
motion) instead of drawing a mouth on top of a frozen photo. The generated clips
loop seamlessly and are dropped into both the OS assets and the preview assets.

Requires:
  ARK_API_KEY  BytePlus ModelArk API key (https://ai.byteplus.com/ark)
  ffmpeg       optional; only needed to also emit an animated .webp fallback
               (set FFMPEG to its full path if it is not on PATH)

Usage:
  ARK_API_KEY=... python scripts/make-cyberface-animation.py
  python scripts/make-cyberface-animation.py male      # only the male portrait
  python scripts/make-cyberface-animation.py "extra prompt words"
"""
import base64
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

ASSET_DIRS = [ROOT / "ui" / "qml" / "assets", ROOT / "preview" / "assets"]

# (still file stem, output video stem, motion prompt)
FACES = {
    "male": (
        "cyberface-male.jpg",
        "cyberface-male.mp4",
        "Animate this exact portrait of a man into a seamless looping talking-head clip. "
        "Keep the identity, hairstyle, clothing, lighting and background identical. "
        "Only add natural life: slow breathing, gentle blinking, tiny head micro-movements, "
        "a soft warm expression and calm speaking mouth movement. No camera zoom, no text, "
        "no watermark, smooth 5-second loop.",
    ),
    "female": (
        "cyberface-female.jpg",
        "cyberface-female.mp4",
        "Animate this exact portrait of a woman into a seamless looping talking-head clip. "
        "Keep the identity, hairstyle, clothing, lighting and background identical. "
        "Only add natural life: slow breathing, gentle blinking, tiny head micro-movements, "
        "a soft warm expression and calm speaking mouth movement. No camera zoom, no text, "
        "no watermark, smooth 5-second loop.",
    ),
}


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


def data_url(path):
    with open(path, "rb") as f:
        return "data:image/jpeg;base64," + base64.b64encode(f.read()).decode("ascii")


def animate_face(stem, still_name, video_name, prompt, key, extra):
    still = ASSET_DIRS[0] / still_name
    if not still.exists():
        print("skip", stem, "->", still.relative_to(ROOT), "not found")
        return False
    body = {
        "model": MODEL,
        "content": [
            {"type": "text", "text": prompt + ((" " + extra) if extra else "")},
            {"type": "image", "image_url": {"url": data_url(still)}, "role": "first_frame"},
        ],
        "ratio": "9:16",
        "duration": 5,
        "resolution": "720p",
        "generate_audio": False,
        "watermark": False,
    }
    try:
        created = post_json(API, body, key)
    except urllib.error.HTTPError as e:
        print("Seedance request failed for", stem, ":", e.code, e.read().decode("utf-8", "replace"))
        return False
    task_id = created.get("id")
    if not task_id:
        print("No task id in response:", created)
        return False
    print("Seedance 2.5 image-to-video task started for", stem, ":", task_id)
    video_url = None
    for _ in range(90):
        time.sleep(10)
        try:
            task = get_json(API + "/" + task_id, key)
        except urllib.error.HTTPError as e:
            print("Poll failed:", e.code, e.read().decode("utf-8", "replace"))
            return False
        status = task.get("status")
        print(stem, "status:", status)
        if status == "succeeded":
            video_url = (task.get("content") or {}).get("video_url")
            break
        if status in ("failed", "cancelled", "expired"):
            print("Seedance task ended:", status, task.get("error"))
            return False
    if not video_url:
        print("Seedance task did not finish in time. Task id:", task_id)
        return False
    # Write the mp4 into both the OS assets and the preview assets.
    primary = None
    for d in ASSET_DIRS:
        d.mkdir(parents=True, exist_ok=True)
        target = d / video_name
        if primary is None:
            download(video_url, target)
            primary = target
        else:
            shutil.copyfile(primary, target)
        print("saved", target.relative_to(ROOT))
    make_webp(primary, d, video_name)
    return True


def make_webp(video, out_dir, video_name):
    """Optional animated .webp fallback (used by the QML AnimatedImage layer)."""
    ffmpeg = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if not ffmpeg:
        print("ffmpeg not installed; skipping animated .webp fallback for", video_name)
        return
    webp_name = video_name.rsplit(".", 1)[0] + ".webp"
    for d in ASSET_DIRS:
        out = d / webp_name
        subprocess.run([
            ffmpeg, "-y", "-i", str(video), "-vf", "fps=15,scale=540:-1:flags=lanczos",
            "-loop", "0", "-an", "-vsync", "0", str(out)
        ], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if out.exists():
            print("saved", out.relative_to(ROOT))


def main():
    key = os.environ.get("ARK_API_KEY") or os.environ.get("SEEDANCE_API_KEY")
    if not key:
        print("ARK_API_KEY is not set. Get a Seedance 2.5 key at "
              "https://ai.byteplus.com/ark/region:ap-southeast-1/apiKey")
        print("Then run: ARK_API_KEY=... python scripts/make-cyberface-animation.py")
        return 1
    args = sys.argv[1:]
    only = None
    extra = ""
    if args and args[0] in FACES:
        only = args[0]
        extra = " ".join(args[1:]).strip()
    else:
        extra = " ".join(args).strip()
    made = 0
    for stem, (still_name, video_name, prompt) in FACES.items():
        if only and stem != only:
            continue
        if animate_face(stem, still_name, video_name, prompt, key, extra):
            made += 1
    if made:
        print("Done. The Prime Assistant popup and preview now auto-play the animated "
              "cyberface instead of the still portrait. Rebuild the OS image to ship it.")
    else:
        print("No cyberface animation was produced. Check ARK_API_KEY and network access.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
