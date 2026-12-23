# Prime Shell — MeeGo Harmattan 1.2 UI (Qt6 / QML)

**Prime Shell** brings the gesture-first design language of **MeeGo 1.2 Harmattan** (Nokia N9) to **Prime Harmattan OS**:

- **Three-Pane Swipe Home**:
  1. **Events View** — Unified notification feed, live Prime Firewall DNS/packet block alerts, and system status.
  2. **Applications Launcher** — 4-column squircle icon grid with smooth vertical scrolling.
  3. **Open Applications Switcher** — Live miniature screens of running apps with press-and-hold close. Pinch to zoom between 4 cards (2x2) and 9 cards (3x3). Extra cards scroll below.
- **Swipe-from-Bezel Multitasking**:
  - Swiping inward from the left or right edge minimizes the active app directly into the Open Applications Switcher.
- **Pull-Down Status Bar**:
  - Dragging or tapping the top status bar opens quick toggles for Prime Firewall mode, Wi-Fi, and system brightness/volume.

## Running on Linux Target
The rootfs launches `/usr/bin/prime-shell`, which invokes Qt6 `qml` (`--platform eglfs` or `--platform wayland`) on `/usr/share/prime-shell/qml/main.qml`.
