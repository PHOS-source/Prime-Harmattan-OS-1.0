# Gestures, Touch Drivers and Low-Latency UI

Prime Harmattan OS 1.2 gestures (three-pane swipe, swipe down for Status Menu,
swipe up for Open Applications, notch long-press for Prime Assistant, swipe left
or right to minimize an app, swipe down to close the Status Menu) need fast
touch input and a fast UI pipeline.

## Files added
| File | Purpose |
|---|---|
| `system/usr/bin/prime-gesture` | Applies CPU governor, touch boost, GPU devfreq governor, sysctl and udev reload. `status` prints JSON. |
| `system/etc/prime/gestures.conf` | Gesture engine settings: target FPS, render loop, touch boost, CPU/GPU governor, edge size, velocity, animation time. |
| `system/etc/sysctl.d/99-prime-gestures.conf` | Low-latency scheduler and memory writeback values. |
| `system/etc/udev/rules.d/70-prime-touch.rules` | Tags touchscreens, touchpads, mice, keyboards, DRM cards and render nodes for the shell (`uaccess`, no pointer acceleration on touch). |
| `system/etc/systemd/system/prime-gesture.service` | Runs `prime-gesture tune` at boot, before `prime-ui.service`. |
| `system/etc/systemd/system-sleep/prime-gesture` | Re-applies tuning after suspend/resume. |
| `config/kernel/prime-arm64-android.fragment` | Adds touchscreen controller drivers (Goodix, Atmel MXT, Synaptics DSX, STMFTS, EDT FT5X06), `uinput`, devfreq/CPUfreq governors, DRM KMS helpers and high-resolution timers. |
| `config/kernel/prime-x86_64.fragment` | Adds `uinput`, devfreq performance governor, DMA shared buffers and high-resolution timers for touch/tablet and mouse input. |
| `system/etc/prime/drivers.conf` | Driver manifest now lists touchscreen controllers, `uinput`, `devfreq`, `kgsl`, `gpu_keys` and `wakeup`. |

## Boot speed and smoothness
- `prime-ui.service` now runs with `Nice=-5`, `OOMScoreAdjust=-500` and `QSG_RENDER_LOOP=threaded`, so the Qt Quick render thread is not starved by background work.
- `prime-shell` exports `QSG_RENDER_LOOP`, `QT_QUICK_CONTROLS_STYLE=Basic` and the gesture settings before starting `qml6`.
- QML swipe drag no longer runs a 190 ms animation while the finger moves; the animation runs only on release. The Prime-E cyberface loop updates every 16 ms (60 FPS).
- Preview: main swipe handlers already use `requestAnimationFrame`. The cyberface loop runs at ~60 FPS and the drag layers use GPU transforms (`will-change`, `translate3d`, `backface-visibility: hidden`, `overscroll-behavior: none`).

## Check on a phone
```sh
prime-gesture status          # JSON: touchscreens, governors, engine settings
prime-gesture touch           # list touchscreen names
prime-gesture tune            # apply tuning now
prime-drivers check           # verify touch, DRM, input and other required drivers
```
**Tested here:** shell syntax, static checks, C builds, the QML shell render and the
preview. The kernel touchscreen drivers and sysfs tuning paths could not be run on
this Windows PC; run the commands above on the Pixel or Motorola Signature 27.
