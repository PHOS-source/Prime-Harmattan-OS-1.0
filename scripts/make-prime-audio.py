#!/usr/bin/env python3
"""Make Prime OS audio: boot sound, ringtones and the Prime Audio music tracks.

Uses only the Python standard library (wave + math + random) so it runs on any
machine without extra packages. Output is 16-bit mono PCM WAV at 22050 Hz.
Run: python scripts/make-prime-audio.py
"""
import math
import os
import random
import struct
import wave

SR = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def silent(seconds):
    return [0.0] * int(SR * seconds)


def add(buf, start, freq, dur, amp=0.25, decay=3.0, kind="sine", glide=0.0):
    """Mix one note into buf at start (seconds)."""
    n = int(SR * dur)
    i0 = int(SR * start)
    for i in range(n):
        p = i / n
        f = freq * (1.0 + glide * p)
        t = i / SR
        env = math.exp(-decay * p) * min(1.0, i / (SR * 0.008))
        if kind == "sine":
            v = math.sin(2 * math.pi * f * t)
        elif kind == "bell":
            v = (math.sin(2 * math.pi * f * t)
                 + 0.45 * math.sin(2 * math.pi * f * 2.01 * t)
                 + 0.22 * math.sin(2 * math.pi * f * 3.02 * t))
        elif kind == "warm":
            v = (math.sin(2 * math.pi * f * t)
                 + 0.35 * math.sin(2 * math.pi * f * 0.5 * t)
                 + 0.18 * math.sin(2 * math.pi * f * 2 * t))
        elif kind == "pluck":
            v = (math.sin(2 * math.pi * f * t)
                 + 0.5 * math.sin(2 * math.pi * f * 2 * t) * math.exp(-6 * p))
        else:
            v = math.sin(2 * math.pi * f * t)
        k = i0 + i
        if 0 <= k < len(buf):
            buf[k] += amp * env * v


def pad(buf, start, dur, freqs, amp=0.12):
    n = int(SR * dur)
    i0 = int(SR * start)
    for i in range(n):
        p = i / n
        env = math.sin(math.pi * p) ** 1.5
        t = i / SR
        v = 0.0
        for f in freqs:
            v += math.sin(2 * math.pi * f * t)
        v /= max(1, len(freqs))
        k = i0 + i
        if 0 <= k < len(buf):
            buf[k] += amp * env * v


def noise_whoosh(buf, start, dur, amp=0.08, seed=7):
    random.seed(seed)
    n = int(SR * dur)
    i0 = int(SR * start)
    lp = 0.0
    for i in range(n):
        p = i / n
        env = math.sin(math.pi * p)
        lp = lp * 0.92 + (random.uniform(-1, 1)) * 0.08
        k = i0 + i
        if 0 <= k < len(buf):
            buf[k] += amp * env * lp * 3.0


def soft_pad(buf, start, dur, freqs, amp=0.14, attack=1.8, release=2.0):
    """Slow, breathing pad with a smooth fade in and out (calm ambient)."""
    n = int(SR * dur)
    i0 = int(SR * start)
    for i in range(n):
        t = i / SR
        if t < attack:
            env = 0.5 - 0.5 * math.cos(math.pi * t / attack)
        elif t > dur - release:
            env = 0.5 - 0.5 * math.cos(math.pi * max(0.0, dur - t) / release)
        else:
            env = 1.0
        v = 0.0
        for f in freqs:
            v += math.sin(2 * math.pi * f * t + 0.15 * math.sin(2 * math.pi * 0.11 * f * t))
        v /= max(1, len(freqs))
        k = i0 + i
        if 0 <= k < len(buf):
            buf[k] += amp * env * v


def ambient_noise(buf, start, dur, amp=0.06, cutoff=0.97, seed=11, swell=0.0, rate=0.2):
    """Low-passed noise for smooth wind, rain or sea waves."""
    random.seed(seed)
    n = int(SR * dur)
    i0 = int(SR * start)
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        p = i / n
        t = i / SR
        env = math.sin(math.pi * p) ** 1.2
        if swell:
            env *= 0.55 + 0.45 * swell * math.sin(2 * math.pi * rate * t - math.pi / 2)
            env = max(0.0, env)
        lp = lp * cutoff + random.uniform(-1, 1) * (1.0 - cutoff)
        lp2 = lp2 * 0.6 + lp * 0.4
        k = i0 + i
        if 0 <= k < len(buf):
            buf[k] += amp * env * lp2 * 2.2


def write_wav(path, buf, peak=0.86):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    m = max(1e-6, max(abs(x) for x in buf))
    gain = peak / m if m > peak else 1.0
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        for x in buf:
            v = int(max(-1.0, min(1.0, x * gain)) * 32767)
            frames += struct.pack("<h", v)
        w.writeframes(bytes(frames))
    return len(buf) / SR


# Notes (Hz)
C4, D4, E4, F4, G4, A4, B4 = 261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88
C5, D5, E5, F5, G5, A5, C6, E6, G6 = 523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 1046.5, 1318.5, 1568.0


def make_boot():
    # Calm, quiet ambient swell. No bright bells and no hard attacks.
    buf = silent(7.0)
    # Deep, warm pad in C major that breathes in slowly.
    soft_pad(buf, 0.0, 6.6, [C4 / 2, G4 / 2, C4, E4], 0.20, 2.6, 2.8)
    soft_pad(buf, 0.8, 5.6, [A4 / 2, E4, A4], 0.12, 2.4, 2.6)
    # Very soft air bed, like a light Harmattan wind.
    ambient_noise(buf, 0.0, 6.8, 0.04, cutoff=0.985, seed=5, swell=0.6, rate=0.16)
    # Two gentle, low sine tones only. Long decay, low level.
    add(buf, 1.0, G4, 3.0, 0.07, 1.2, "sine")
    add(buf, 2.4, E5, 3.4, 0.055, 1.1, "sine")
    add(buf, 3.8, C5, 2.8, 0.05, 1.2, "sine")
    return buf


def make_ringtone(kind):
    if kind == "harmattan-chime":
        buf = silent(4.0)
        for i, f in enumerate((E5, G5, C6, G5, A5, C6)):
            add(buf, i * 0.32, f, 1.4, 0.30, 2.6, "bell")
        add(buf, 2.0, C6, 2.0, 0.34, 2.2, "bell")
    elif kind == "nokia-n9-classic":
        buf = silent(4.0)
        seq = [(E5, 0.0, 0.22), (D5, 0.24, 0.22), (F4 + 65.4, 0.48, 0.22), (G4 + 30.0, 0.72, 0.22), (C5 + 14.0, 0.96, 0.22), (B4, 1.2, 0.4), (D5, 1.7, 0.3), (E5, 2.05, 0.5)]
        for f, t, d in seq:
            add(buf, t, f, d + 0.6, 0.32, 2.0, "pluck")
    elif kind == "crystal-bell":
        buf = silent(4.0)
        for t, f in ((0.0, A5), (0.45, D5 * 2), (0.9, E5 * 2), (1.35, A5), (1.8, A5)):
            add(buf, t, f, 1.8, 0.30, 2.2, "bell")
    elif kind == "prime-pulse":
        buf = silent(4.5)
        for i in range(8):
            add(buf, i * 0.28, A4 * (1 + 0.25 * (i % 4)), 0.5, 0.26, 3.0, "pluck")
        pad(buf, 0.0, 4.0, [A4 / 2, E5 / 2, A4], 0.18)
    elif kind == "solar-dawn":
        buf = silent(4.5)
        for i, f in enumerate((C5, D5, E5, G5, A5, G5, E5, C6)):
            add(buf, i * 0.36, f, 1.6, 0.28, 2.2, "warm")
        pad(buf, 0.0, 4.0, [C4, G4, C5], 0.16)
    elif kind == "kente-pulse":
        buf = silent(4.2)
        bass = (G4 / 2, G4 / 2, C4 / 2, G4 / 2)
        for i in range(16):
            add(buf, i * 0.2, bass[i % 4], 0.35, 0.28, 3.2, "pluck")
            if i % 4 in (0, 3):
                add(buf, i * 0.2, G5 if i % 8 == 0 else D5, 0.6, 0.16, 4.0, "bell")
        add(buf, 1.6, E5, 1.4, 0.24, 1.8, "bell")
        add(buf, 2.2, G5, 1.8, 0.26, 1.8, "bell")
    elif kind == "sahel-dawn":
        buf = silent(4.6)
        pad(buf, 0.0, 4.2, [D4, A4, D5], 0.20)
        for i, f in enumerate((D5, F4 * 2, A5, G5, D5 * 2)):
            add(buf, 0.3 + i * 0.55, f, 1.8, 0.26, 2.0, "warm")
    elif kind == "adowa-bells":
        buf = silent(4.2)
        for i in range(10):
            f = (A5, C6, E5 * 2, G5, A5)[i % 5]
            add(buf, i * 0.36, f, 1.2, 0.26, 2.8, "bell")
        pad(buf, 0.0, 3.6, [A4, E5], 0.12)
    # ---- Ambient, soothing ringtones (soft, slow, low level) ----
    elif kind == "calm-harmattan-rain":
        buf = silent(7.0)
        ambient_noise(buf, 0.0, 7.0, 0.09, cutoff=0.55, seed=21, swell=0.15, rate=0.25)
        soft_pad(buf, 0.0, 6.6, [D4 / 2, A4 / 2, D4, F4], 0.20, 1.8, 2.0)
        add(buf, 0.9, A4, 2.6, 0.08, 1.5, "sine")
        add(buf, 3.0, D5, 2.8, 0.07, 1.4, "sine")
    elif kind == "evening-tide":
        buf = silent(7.5)
        ambient_noise(buf, 0.0, 7.5, 0.15, cutoff=0.992, seed=33, swell=1.0, rate=0.3)
        soft_pad(buf, 0.0, 7.0, [C4 / 2, G4 / 2, E4], 0.20, 2.0, 2.2)
        add(buf, 1.4, G4, 3.0, 0.08, 1.3, "sine")
        add(buf, 4.0, E5, 2.6, 0.06, 1.3, "sine")
    elif kind == "night-breeze":
        buf = silent(7.0)
        ambient_noise(buf, 0.0, 7.0, 0.10, cutoff=0.955, seed=41, swell=0.7, rate=0.2)
        soft_pad(buf, 0.0, 6.6, [A4 / 2, E4 / 2, A4, C5], 0.19, 2.0, 2.2)
        add(buf, 1.6, E5, 2.8, 0.07, 1.5, "sine")
        add(buf, 4.2, A4, 2.4, 0.06, 1.4, "sine")
    elif kind == "moon-garden":
        buf = silent(7.0)
        soft_pad(buf, 0.0, 6.8, [F4 / 2, C4, F4, A4], 0.21, 1.8, 2.2)
        for i, f in enumerate((F4 * 2, A4 * 2, C5 * 2, F4 * 2, G4 * 2, A4)):
            add(buf, 0.5 + i * 0.85, f / 2, 2.2, 0.09, 1.9, "sine")
    else:
        buf = silent(1.0)
    return buf


def make_music(kind):
    if kind == "harmattan-breeze":
        buf = silent(12.0)
        pad(buf, 0.0, 12.0, [E4, G4, B4, E5], 0.22)
        mel = (E5, B4, G4, A4, B4, E5, D5, B4, G4, A4, B4, E5)
        for i, f in enumerate(mel):
            add(buf, i * 0.9, f, 1.6, 0.16, 1.5, "bell")
        pad(buf, 0.0, 12.0, [E4 / 2, B4 / 2], 0.20)
    elif kind == "prime-pulse":
        buf = silent(12.0)
        for i in range(48):
            add(buf, i * 0.25, (A4, C5, E5, C5)[i % 4], 0.4, 0.14, 4.0, "pluck")
        pad(buf, 0.0, 12.0, [A4 / 2, E5 / 2, A4], 0.20)
    elif kind == "harmattan-dawn":
        buf = silent(12.0)
        pad(buf, 0.0, 12.0, [C4, G4, D5], 0.22)
        for i, f in enumerate((C5, D5, E5, G5, A5, G5, E5, D5, C5, E5, G5, C6)):
            add(buf, i * 0.85, f, 1.7, 0.16, 1.6, "warm")
    elif kind == "root-recursion":
        buf = silent(12.0)
        for i in range(24):
            add(buf, i * 0.5, (E4, B4, G4, E5)[i % 4], 0.9, 0.16, 2.2, "pluck")
        pad(buf, 0.0, 12.0, [E4 / 2, B4 / 2, E5 / 4], 0.22)
        # Slow echo of the pattern, like recursion.
        for i in range(12):
            add(buf, 6.0 + i * 0.5, (E4, B4, G4, E5)[i % 4], 0.9, 0.09, 2.6, "bell")
    elif kind == "crystal-bell":
        buf = silent(12.0)
        for i, f in enumerate((A5, E5 * 2, C6, A5, D5 * 2, A5, G5, C6)):
            add(buf, i * 1.3, f, 2.6, 0.18, 1.4, "bell")
        pad(buf, 0.0, 12.0, [A4, E5, C5], 0.14)
    elif kind == "root-echo":
        buf = silent(12.0)
        pad(buf, 0.0, 12.0, [D4, A4, F4], 0.20)
        for i in range(20):
            add(buf, i * 0.6, (D5, A4, F5, A4, D5, C5)[i % 6], 1.2, 0.14, 1.8, "warm")
    elif kind == "nokia-tune":
        buf = silent(10.0)
        mel = [(E5, 0), (D5, 0.4), (F4 * 1.5, 0.8), (G4 * 1.5, 1.2), (C5 * 1.5, 1.6),
               (B4 * 1.5, 2.0), (D5 * 1.5, 2.6), (E5 * 1.5, 3.2),
               (C5 * 2, 4.0), (E5, 4.4), (A4, 5.0), (B4, 5.6), (E5, 6.2), (G5, 7.0), (E5, 8.0)]
        for f, t in mel:
            add(buf, t, f, 1.0, 0.24, 2.0, "pluck")
    else:
        buf = silent(1.0)
    return buf


def main():
    outputs = {
        "sounds/boot.wav": make_boot(),
    }
    ring_sources = {
        "harmattan-chime": "Harmattan Chime",
        "nokia-n9-classic": "Nokia N9 Classic",
        "crystal-bell": "Crystal Bell",
        "prime-pulse": "Prime Pulse",
        "solar-dawn": "Solar Dawn",
        "kente-pulse": "Kente Pulse",
        "sahel-dawn": "Sahel Dawn",
        "adowa-bells": "Adowa Bells",
        "calm-harmattan-rain": "Calm Harmattan Rain",
        "evening-tide": "Evening Tide",
        "night-breeze": "Night Breeze",
        "moon-garden": "Moon Garden",
    }
    for slug in ring_sources:
        outputs["ringtones/%s.wav" % slug] = make_ringtone(slug)
    music = ["harmattan-breeze", "prime-pulse", "harmattan-dawn", "root-recursion", "root-echo", "crystal-bell", "nokia-tune"]
    for slug in music:
        outputs["music/%s.wav" % slug] = make_music(slug)

    targets = [
        os.path.join(ROOT, "system", "share", "prime"),
        os.path.join(ROOT, "ui", "qml", "assets", "prime-audio"),
        os.path.join(ROOT, "preview", "media"),
    ]
    quiet_ambient = ("calm-harmattan-rain", "evening-tide", "night-breeze", "moon-garden")

    def peak_for(rel):
        if rel == "sounds/boot.wav":
            return 0.26  # quiet, calm boot sound
        if rel.startswith("ringtones/") and any(s in rel for s in quiet_ambient):
            return 0.42  # ambient ringtones stay soft
        return 0.86

    total = 0
    for rel, buf in outputs.items():
        for base in targets:
            path = os.path.join(base, rel)
            dur = write_wav(path, buf, peak=peak_for(rel))
            if base.endswith("share/prime"):
                print("wrote %-34s %5.1fs" % (rel, dur))
        total += 1
    print("done:", total, "audio files in 3 locations")


if __name__ == "__main__":
    main()
