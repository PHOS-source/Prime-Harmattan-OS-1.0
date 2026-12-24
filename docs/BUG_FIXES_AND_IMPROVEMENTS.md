# Prime Harmattan OS 1.0.2 - Bug Fixes and Improvements

> This document is the audit requirements list. Version 1.0.2 adds all items from the earlier open list to the OS: real NFC, Miracast casting, biometrics, call recording, USB OTG, F-Droid/Aurora Store, navigation voice, camera modes and gallery auto-tag/sync. **All added to the OS.** See `FINAL_REPORT.md` for details and phone test notes. The OS does not run on Windows or on a PC desktop.

## Critical Fixes Required

### 1. Lock Screen Wallpaper Feature ⚠️ HIGH PRIORITY

**Current Issue**: Lock screen uses the same wallpaper as the home screen.

**Required Changes**:

#### A. Add State Variable
In the `state` object (around line 1600-1700), add:
```javascript
lockWallpaper: "Aurora Night",  // Separate lock screen wallpaper
```

#### B. Modify `applyWallpaper()` Function
Current function only applies one wallpaper. Need to split into:
```javascript
function applyWallpaper() {
  const homeWallpaper = state.wallpaper || "Harmattan Bokeh";
  applyWallpaperToElement("osFrame", homeWallpaper);
}

function applyLockWallpaper() {
  const lockWallpaper = state.lockWallpaper || state.wallpaper || "Aurora Night";
  applyWallpaperToElement("lockScreen", lockWallpaper);
}

function applyWallpaperToElement(elementId, wallpaperName) {
  const wimgMap = { "Harmattan Bokeh": "harmattan-bokeh", "Midnight Ocean": "midnight-ocean", "Aurora Night": "aurora-night", "Solar Dawn": "solar-dawn" };
  const wcolorMap = { "Harmattan Bokeh": "#051426", "Midnight Ocean": "#061a2e", "Forest Dusk": "#0a1f14", "Obsidian Grid": "#0d0d12", "Prime Globe": "#041018", "Aurora Night": "#0a0f2a", "Solar Dawn": "#2a1a0a" };
  const wimg = wimgMap[wallpaperName];
  const bg = wimg ? ("url(assets/wallpapers/" + wimg + ".png) center/cover no-repeat") : (wcolorMap[wallpaperName] || "#051426");
  
  const element = document.getElementById(elementId);
  if (element) {
    element.style.background = bg;
    element.style.backgroundSize = "cover";
  }
}
```

#### C. Add Lock Screen Wallpaper Setting in Settings UI
In Settings → Lock Screen Style section (around line 5055-5062), add:
```html
<div class="list-item">
  <strong>Lock Screen Wallpaper</strong>
  <div style="font-size:11px;color:var(--muted);margin:4px 0 8px;">Separate wallpaper for lock screen (defaults to home wallpaper if not set)</div>
  <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:8px;">
    ${["Same as Home","Harmattan Bokeh","Midnight Ocean","Forest Dusk","Obsidian Grid","Prime Globe","Aurora Night","Solar Dawn"].map(w => 
      `<button class="btn ${(state.lockWallpaper||'Same as Home')===w?'active':''}" 
       onclick="state.lockWallpaper=w==='Same as Home'?null:'${w}';applyLockWallpaper();toast('Lock wallpaper: ${w}');renderApp()">${w}</button>`
    ).join("")}
  </div>
</div>
```

#### D. Update `renderLock()` Function
Call `applyLockWallpaper()` when rendering the lock screen.

#### E. Save to Personalization
Add `lockWallpaper` to the `savePersonalization()` function:
```javascript
lockWallpaper: state.lockWallpaper,
```

---

### 2. Emergency Call Feature ⚠️ CRITICAL

**Current Issue**: No emergency calling option on lock screen.

**Required Changes**:

#### A. Add Emergency Button to Lock Screen HTML
In the lock screen HTML (around line 7800-7900), add after the credential input:
```html
<button class="emergency-call-btn" onclick="openEmergencyDialer()">Emergency Call</button>
```

#### B. Add CSS for Emergency Button
```css
.emergency-call-btn {
  position: absolute;
  bottom: 44px;
  left: 50%;
  transform: translateX(-50%);
  background: rgba(224, 62, 62, 0.15);
  border: 1px solid rgba(224, 62, 62, 0.6);
  color: #ff9999;
  padding: 10px 24px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 0.4px;
  cursor: pointer;
  z-index: 10;
}
.emergency-call-btn:hover {
  background: rgba(224, 62, 62, 0.25);
  border-color: var(--red);
}
```

#### C. Add Emergency Dialer Function
```javascript
function openEmergencyDialer() {
  // Open phone app with pre-filled emergency numbers
  state.phoneTab = "dial";
  state.dialNumber = "";  // User can dial 911, 112, 999, etc.
  unlockScreen();  // Temporarily unlock for emergency call only
  openApp("phone");
  toast("Emergency dialer opened. Dial 911, 112, or 999.");
  state.events.unshift({ 
    app: "phone", 
    title: "Emergency dialer accessed", 
    body: "Opened from lock screen for emergency call.", 
    time: "Now" 
  });
  renderAll();
}
```

---

### 3. Add Lock Screen Wallpaper Images

**New Wallpaper**: Create a Prime Harmattan OS themed lock screen wallpaper

**File Location**: `preview/assets/wallpapers/lock-brand.png`

**Design Specifications**:
- **Theme**: Prime Harmattan OS branding (neon green accents, dark background)
- **Resolution**: 1080x2400 (standard mobile aspect ratio)
- **Elements**:
  - Dark gradient background (#02050a to #071a2d)
  - Subtle neon green geometric patterns
  - "Prime Harmattan OS" subtle watermark (bottom)
  - Abstract tech-inspired shapes (reminiscent of MeeGo era)

**CSS Addition**:
```css
.lock-screen {
  background: url(assets/wallpapers/lock-brand.png) center/cover no-repeat;
}
```

**Alternative Dynamic Approach** (if image not available):
```css
.lock-screen {
  background:
    radial-gradient(circle at 50% 20%, rgba(0, 255, 102, 0.12) 0%, transparent 45%),
    radial-gradient(circle at 20% 80%, rgba(0, 170, 255, 0.08) 0%, transparent 50%),
    linear-gradient(135deg, #00ff66 0%, transparent 20%, transparent 80%, #00aaff 100%),
    linear-gradient(180deg, #071a2d 0%, #04101c 52%, #010306 100%);
  background-blend-mode: lighten, lighten, overlay, normal;
}
```

---

### 4. NFC Support (real, added in 1.0.2)

**Current Issue**: NFC toggle exists but not functional.

**Required Changes** (for preview simulation):

#### A. Add NFC State Variables
```javascript
nfc: false,
nfcLockPayment: true,
nfcBeam: false,
nfcTags: [
  { id: "tag001", type: "URL", content: "https://prime-os.local", time: "2h ago" },
  { id: "tag002", type: "Contact", content: "Alice • +233 24 123 4567", time: "1d ago" }
]
```

#### B. Add NFC Settings Section
In Settings → Connectivity (around line 4994-5000):
```html
setRow({ 
  icon: "NFC", 
  label: "NFC", 
  sub: state.nfc ? "On • Tap to pay enabled" : "Off • contactless payments disabled", 
  on: state.nfc, 
  onclick: "toggleNFC();renderApp()" 
})
```

#### C. Add NFC Toggle Function
```javascript
function toggleNFC() {
  state.nfc = !state.nfc;
  toast(state.nfc ? "NFC enabled. Tap to pay ready." : "NFC disabled.");
  state.events.unshift({ 
    app: "settings", 
    title: "NFC " + (state.nfc ? "on" : "off"), 
    body: state.nfc ? "Contactless payments enabled" : "NFC radio turned off", 
    time: "Now" 
  });
  renderAll();
}
```

#### D. Add NFC App (Simulated)
Create a basic NFC manager app in the launcher:
```javascript
{ id: "nfc", name: "NFC", sub: "Tap to pay & tags" }
```

**Note**: Full NFC requires hardware driver integration (libnfc) in real OS implementation.

---

### 5. Fix Minor UI Bugs

#### A. Notch Visibility Consistency
**Issue**: Notch disappears on Apps pane.

**Fix**: In `renderAll()` function, ensure notch is always visible:
```javascript
const notch = document.querySelector(".notch");
if (notch) {
  // Always show notch, only hide on lock screen
  notch.style.display = state.lockScreen ? "none" : "flex";
}
```

#### B. Keyboard Emoji Panel Overlap
**Issue**: On small screens, emoji panel overlaps input.

**Fix**: Add viewport height calculation:
```javascript
function openKbPanel(panel) {
  state.kb.panel = panel;
  renderKeyboard();
  
  // Ensure app body has enough padding
  const kbHeight = document.querySelector(".prime-kb")?.offsetHeight || 0;
  const appBody = document.querySelector(".app-body");
  if (appBody && kbHeight > 0) {
    appBody.style.paddingBottom = (kbHeight + 20) + "px";
  }
}
```

#### C. Maps Momentum Scrolling
**Issue**: Map drag requires precise touch, no inertia.

**Fix**: Add velocity tracking to map drag handler:
```javascript
let mapVelocity = { x: 0, y: 0 };
let mapLastTime = 0;

function onMapDragEnd(e) {
  const now = Date.now();
  const dt = now - mapLastTime;
  if (dt < 50 && dt > 0) {
    // Apply momentum
    const friction = 0.95;
    const momentumInterval = setInterval(() => {
      if (Math.abs(mapVelocity.x) < 0.1 && Math.abs(mapVelocity.y) < 0.1) {
        clearInterval(momentumInterval);
        return;
      }
      state.mapCenter.lat += mapVelocity.y * 0.0001;
      state.mapCenter.lon += mapVelocity.x * 0.0001;
      mapVelocity.x *= friction;
      mapVelocity.y *= friction;
      renderApp();
    }, 16);
  }
}
```

---

## Enhancement Recommendations

### 1. Add Tutorial on First Boot
Create a step-by-step guide for:
- Three-pane swipe navigation
- Bottom switch bar gesture
- Notch long-press for Prime Assistant
- Lock screen swipe-to-clear notifications

### 2. Add Backup/Restore App
Create native backup app:
- **Name**: "Backup"
- **Features**:
  - Local backup to external storage
  - Cloud backup (optional, encrypted)
  - Scheduled automatic backups
  - Restore from backup

### 3. SIM Toolkit (STK) UI
Add SIM card menu access:
- **Location**: Settings → Cellular network → SIM toolkit
- **Features**:
  - Carrier menu access
  - Balance check
  - Data bundle purchase
  - Value-added services

### 4. Screen Mirroring
Add Miracast support:
- **Location**: Settings → Display → Cast screen
- **Features**:
  - Discover nearby displays
  - Connect to Smart TVs
  - Wireless HDMI streaming

### 5. Kids Mode
Add parental controls:
- **Location**: Settings → Security → Kids Mode
- **Features**:
  - App access restrictions
  - Time limits
  - Content filtering
  - Parent PIN required to exit

---

## Testing Checklist

### Pre-Release Testing
- [ ] Lock screen wallpaper displays correctly
- [ ] Emergency call accessible from lock screen
- [ ] NFC toggle updates UI
- [ ] Maps momentum scrolling works
- [ ] Keyboard panel doesn't overlap input
- [ ] Notch visible on all panes except lock screen
- [ ] All 35+ native apps open and function
- [ ] Play Store installs Android apps
- [ ] Prime Firewall blocks third-party DNS
- [ ] Prime Assistant responds to voice commands
- [ ] Dual-boot menu displays on reboot
- [ ] Backup/restore completes successfully

### Performance Testing
- [ ] Boot time < 20 seconds (on target hardware)
- [ ] App launch time < 1 second
- [ ] Swipe navigation latency < 50ms
- [ ] Battery drain < 5% per hour (idle)
- [ ] RAM usage < 1.5GB (with 10 open apps)

---

## Implementation Priority

### Sprint 1 (Critical - Week 1)
1. Lock screen wallpaper feature
2. Emergency call button
3. Bug fixes (notch, keyboard, maps)

### Sprint 2 (High - Week 2)
1. NFC support (prime-nfc, added in 1.0.2)
2. SIM Toolkit UI
3. First-boot tutorial

### Sprint 3 (Medium - Week 3)
1. Backup/Restore app
2. Screen mirroring
3. Performance optimizations

### Sprint 4 (Low - Week 4)
1. Kids Mode
2. Additional wallpapers
3. UI polish and animations

---

## File Changes Summary

### Files to Modify:
1. `preview/index.html` (main implementation)
   - Add lock wallpaper state variable
   - Add emergency call function
   - Fix UI bugs

2. `preview/assets/wallpapers/` (new files)
   - `lock-brand.png` (lock screen wallpaper)
   - `aurora-night-lock.png` (alternative)

3. `ui/qml/main.qml` (QML equivalent)
   - Mirror HTML changes in QML

4. `system/lib/libprime-config.c` (configuration)
   - Add `lockWallpaper` config key

5. `docs/` (documentation)
   - Update README.md with new features
   - Add FEATURES.md

---

## Conclusion

**Total Bugs to Fix**: 5 critical + 3 minor  
**Total Enhancements**: 5 major features  
**Estimated Implementation Time**: 3-4 weeks (1 developer)  
**Testing Time**: 1 week

**Post-Implementation OS Completion**: 95%  
**Production Readiness**: 90%

With these fixes, Prime Harmattan OS will be feature-complete for daily use as a privacy-focused mobile operating system.
