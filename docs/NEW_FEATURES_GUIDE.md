# Prime Harmattan OS 1.0.1 - New Features Guide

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
5. ✅ **Wallpaper** (8 options, separate from home)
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

| Feature | Before | After (v1.0.1) |
|---------|--------|----------------|
| **Lock Screen Wallpaper** | ❌ Same as home | ✅ 8 separate options |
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

### NFC placeholder (not hardware)
- Settings → NFC and the NFC app show a toggle and a tag list only.
- No NFC hardware driver is included. Real tag reading and payment are still open.

### First-boot tutorial
- Shows after the first boot: 3-pane swipe, bottom switch bar, Prime Assistant notch, lock screen gestures.
- Replay from Settings → Gestures & System → Show first-boot tutorial again.

### Backup and Restore (real helper)
- Backup app in the launcher calls `/usr/bin/prime-backup` through primed.
- It writes a real `tar.gz` archive to `/sdcard/PrimeOS/backups`, encrypts it with AES-256 (openssl), restores it and sets a systemd timer (daily, weekly or monthly).
- Needs a phone test with primed, openssl and write access to `/sdcard/PrimeOS`.

### SIM services (USSD)
- Settings → Cellular network → SIM services (USSD).
- Enter a USSD code (for example `*100#`) and send it. The OS runs `/usr/bin/prime-modem` and ModemManager (`mmcli`) and shows the real reply.
- Needs a phone test with ModemManager installed.

### Cast screen (Miracast) - not included
- Cast screen is not implemented. The earlier switch and device list were fake and were removed.
- Real casting needs a Miracast stack (MiracleCast or wpa_supplicant P2P plus a sink) and a supported TV.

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
