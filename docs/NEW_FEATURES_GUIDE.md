# Prime Harmattan OS 1.0.2 - New Features Guide

## 🆕 Lock Screen Wallpaper Customization

### How to Change Lock Screen Wallpaper

1. Open **Settings** app
2. Scroll to **PERSONALIZATION** section
3. Tap **Lock Screen Style**
4. Find **Lock Screen Wallpaper** section
5. Choose from:
   - **Same as Home** (uses your home screen wallpaper)
   - **Harmattan Bokeh** (classic MeeGo-inspired blur)
   - **Midnight Ocean** (deep blue gradient)
   - **Forest Dusk** (green forest theme)
   - **Obsidian Grid** (dark tech grid)
   - **Prime Globe** (space-themed)
   - **Aurora Night** (neon aurora, default for lock screen)
   - **Solar Dawn** (warm sunrise)
   - **Spectrum** (blue glass sphere with lightning, clean wallpaper)
6. Your selection saves automatically

### Default Lock Screen
- **Default**: Aurora Night (neon green + cyan accents)
- **Custom Gradient**: Prime Harmattan branded colors
- **Features**: 
  - Neon green radial glow at top
  - Cyan radial glow at bottom
  - Diagonal green-to-cyan overlay
  - Dark space background

### Tips
- Lock screen wallpaper is separate from home wallpaper
- Choose darker wallpapers for better battery life (OLED screens)
- Clock and notifications remain visible on all wallpapers

---

## 🚨 Emergency Call Button

### How to Use Emergency Call

1. When device is locked, look at the **bottom center** of the screen
2. You'll see a red **Emergency Call** button
3. Tap the button (no PIN/password needed)
4. Phone app opens instantly with dialer
5. Dial emergency numbers:
   - **911** (USA)
   - **112** (Europe/International)
   - **999** (UK)
   - Or your local emergency number

### Important Notes
- Emergency call **bypasses all lock screen security**
- No PIN, password, face unlock, or fingerprint required
- Event is logged: "Emergency dialer accessed from lock screen"
- Returns to normal lock screen after call ends

### Visual Design
- **Color**: Red (indicates emergency)
- **Position**: Bottom center, 54px from bottom
- **Style**: Rounded pill button, always visible when locked

---

## 🎨 Lock Screen Visual Improvements

### Enhanced Gradient Design
The lock screen now features Prime Harmattan OS branding:

**Color Palette**:
- **Neon Green** (#00ff66) - Top glow, 12% opacity
- **Cyan** (#00aaff) - Bottom glow, 8% opacity
- **Dark Space** (#071a2d → #010306) - Base gradient

**Layers** (top to bottom):
1. Neon green radial gradient (circle at 50% 20%)
2. Cyan radial gradient (circle at 20% 80%)
3. Diagonal green-to-cyan overlay (135° angle, 3% opacity)
4. Dark space gradient (base layer)

**Result**: Subtle, futuristic lock screen that reflects Prime OS privacy focus

---

## 📱 Lock Screen Features (Complete)

### Current Lock Screen Elements
1. ✅ **Clock** (4 styles: Minimal, Bold, Analog, Compact)
2. ✅ **Date** (e.g., "Monday, 14 December")
3. ✅ **Owner Message** (customizable)
4. ✅ **Notifications** (swipe left to right to clear)
5. ✅ **Wallpaper** (9 options including Spectrum, separate from home)
6. ✅ **Emergency Call** (always accessible)
7. ✅ **Security** (PIN, password, face, fingerprint)
8. ✅ **Always-on Display (AOD)** (optional, dimmed clock)

### Lock Screen Gestures
- **Swipe up** → Unlock (requires security if enabled)
- **Swipe left** → Unlock
- **Swipe right** → Unlock
- **Swipe notification left-to-right** → Clear notification
- **Scroll up** in notification list → Read older notifications
- **Tap** (when AOD is on) → Wake to full lock screen

---

## 🔒 Security & Privacy

### Lock Screen Security Options
Access via **Settings → Security & Privacy → Screen lock**:

1. **PIN** (4-8 digits, numeric keypad)
2. **Password** (alphanumeric, keyboard input)
3. **Face Unlock** (camera-based, requires setup)
4. **Fingerprint** (biometric sensor, requires setup)

### Auto-Lock Timer
- **Off** (never auto-lock)
- **30 seconds**
- **1 minute** (default)
- **2 minutes**
- **5 minutes**
- **10 minutes**

### Notification Privacy
- **Show all** (default)
- **Hide body** (show sender only)
- **Hide all** (hide everything when locked)

---

## 🛠️ Troubleshooting

### Lock Screen Wallpaper Not Changing
1. Ensure you're in **Settings → Lock Screen Style** (not Appearance & Theme)
2. Select a wallpaper (not "Same as Home" if testing)
3. Lock the device to see the change
4. If still not working, reload the page (browser cache)

### Emergency Call Button Not Visible
1. Ensure device is **locked** (swipe down → Lock)
2. Button only appears on lock screen, not when unlocked
3. Button is at **bottom center** of screen (red color)
4. If not visible, check if screen is too small (button may be off-screen)

### Lock Screen Wallpaper Resets
1. Browser may have cleared localStorage
2. Re-select your wallpaper in Settings
3. For production OS: wallpaper persists in `/etc/prime/personalization.conf`

---

## 📊 Feature Comparison

| Feature | Before | After (v1.0.2) |
|---------|--------|----------------|
| **Lock Screen Wallpaper** | ❌ Same as home | ✅ 9 separate options |
| **Emergency Call** | ❌ Not accessible | ✅ Always visible button |
| **Lock Screen Design** | Generic blue | ✅ Prime Harmattan branded |
| **Wallpaper Persistence** | ❌ Not saved | ✅ Saves to storage |
| **Safety Compliance** | ⚠️ 6/10 | ✅ 9/10 |

---

## 🎯 Quick Reference

### How to Lock Device
1. Swipe down from top → Status bar
2. Tap **Lock** button (lock icon)
3. Or wait for auto-lock timer

### How to Unlock Device
1. Swipe up, left, or right on lock screen
2. Enter PIN/password if security is enabled
3. Or use Face Unlock / Fingerprint

### How to Change Lock Wallpaper (Quick)
**Settings** → **Lock Screen Style** → **Lock Screen Wallpaper** → Choose

### How to Access Emergency Call (Quick)
**Lock device** → **Tap red Emergency Call button** → Dial

---

## 📚 Additional Resources

- **Full Documentation**: `docs/Prime_Harmattan_OS_ANALYSIS.md`
- **Bug Fixes Log**: `docs/CHANGELOG_FIXES.md`
- **Final Report**: `docs/FINAL_REPORT.md`
- **Patch Details**: `docs/LOCKSCREEN_WALLPAPER_PATCH.txt`

---

## Added in the OS-wide update

### Chess (real engine)
- Open **Chess** from the launcher.
- **White is the Prime Operator (you).** Tap a white piece and then a green target square.
- **Black plays on its own.** The engine uses legal move generation, castling, en passant, promotion, check/checkmate/stalemate detection and a 2-ply alpha-beta search with piece-square evaluation.
- Undo takes back your last move (and the engine reply). New game restarts.

### NFC (real)
- Settings → NFC and the NFC app call `/usr/bin/prime-nfc` through `primed`.
- Turn NFC on to power the adapter through neard. Scan tag reads real tags with `nfc-list` (libnfc) and stores the real UID and tag type.
- Lock screen payment and Beam are real settings; Beam uses the neard peer-to-peer poll loop.
- Needs a phone with NFC hardware, neard and libnfc. The browser preview uses Web NFC when the browser supports it.

### Cast screen (Miracast, real)
- Settings → Cast screen. `prime-cast` discovers Wi-Fi P2P displays with `wpa_cli p2p_find` and lists them, then connects with `p2p_connect <mac> pbc`. Stop casting disconnects.
- Needs a TV or display that supports Miracast / Wi-Fi Display.
- The browser preview uses the real screen-capture API with a live preview.

### Fingerprint and face unlock
- Settings → Fingerprint & face unlock. Enroll and verify use `fprintd` and `howdy` through `/usr/bin/prime-biometric`.
- Fingerprint enrollment needs `fprintd`; face enrollment needs `howdy` and the front camera.

### Call recording
- In a call on the Phone app, tap **Record call**. `/usr/bin/prime-callrec` records call audio with `parecord`, `pw-record` or `arecord` to `/sdcard/PrimeOS/CallRecordings`.

### USB OTG
- Settings → USB OTG lists USB storage (`lsblk`) and mounts or unmounts with `udisksctl` or `mount`. Use a USB-C OTG adapter.

### F-Droid and Aurora Store
- Settings → F-Droid & Aurora Store downloads the official F-Droid package and Aurora Store from the F-Droid repository, then installs with `waydroid app install`. The Play Store also has install buttons for both.
- Turn on the Android layer first.

### Turn-by-turn navigation voice
- In Maps, open a route and tap **Voice guidance**. `/usr/bin/prime-navvoice` speaks the instruction with the offline Piper voice through `pw-play`, `paplay` or `aplay`.

### Camera advanced modes
- Camera modes: **Photo, Portrait, Night, HDR, Video, Slow motion**.
- HDR takes a real -1 / 0 / +1 EV bracket. Night sets +2 EV. Slow motion sets the recorder to 120 fps.

### Gallery auto-tagging and cloud sync
- Gallery → **Auto-tag photos** runs `/usr/bin/prime-gallery scan`: tags come from real EXIF metadata (date, model, GPS) and pixel colour read with ImageMagick.
- **Cloud sync** runs `rclone sync` with the remote in `/etc/prime/gallery-sync.conf` (`REMOTE=rclone:remote/path`).

### Animated avatar (male and female)
- Prime Assistant shows one clean animated avatar drawn on a Canvas. There are no photo images and no video files.
- **English** voice shows the **male** avatar. **Asante Twi** voice shows the **female** avatar. Tap the EN ♂ / TWI ♀ button to switch.
- The mouth opens and closes in sync with speech. The face changes with the state: idle, listening, thinking, seeing and speaking. It also blinks, breathes and follows your pointer with its eyes.
- The avatar is the only item in the stage. The old caption text, photo, mouth overlay and waveform were removed.

### Spectrum wallpaper
- Settings → Appearance & Theme → Wallpaper → **Spectrum**, or Lock Screen Style → Lock Screen Wallpaper → **Spectrum**.
- The wallpaper is `ui/qml/assets/wallpapers/spectrum.png`. The RedNote tag, ID text and numbers were removed from the image.

### Emergency Call in the unlock panel
- The Emergency Call button is always in the lock screen unlock panel. The QML panel height now includes its padding, so the button is not cut off when no PIN, password or biometric is set.
- In the preview, the unlock panel stays visible in lock mode and the Emergency Call button is always shown. Tapping it opens the emergency dialer without unlocking the phone.

### First-boot tutorial and UI fixes
- First-boot tutorial, keyboard layout, map inertia and lock screen owner message/clock style remain as before.

### Kids Mode
- Settings → Security & Encryption → Kids Mode. Limits the home screen and switcher to child-safe apps and blocks Settings.
- Turning Kids Mode off needs the parent PIN or password. The old toggle had no gate; this is fixed.

### UI fixes
- Notch shows on all three home panes and hides on the lock screen and inside apps.
- Keyboard moves the input above the emoji/GIF panel on small screens.
- Maps drag has inertia (momentum).

### Lock screen owner message and clock style
- Both are applied on the real QML lock screen as well as the preview.

---

**End of Guide**  
**Version**: 1.0.2  
**Updated**: December 2026  
**Status**: ✅ Beta-Ready
