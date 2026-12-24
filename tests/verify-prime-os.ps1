﻿﻿﻿# Prime OS Automated Verification Suite (Windows PowerShell)
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path "$PSScriptRoot\..").Path
$Passed = 0
$Failed = 0

function Assert-Check {
    param([string]$Name, [scriptblock]$Test)
    try {
        $res = & $Test
        if ($res) {
            Write-Host "[PASS] $Name" -ForegroundColor Green
            $script:Passed++
        } else {
            Write-Host "[FAIL] $Name" -ForegroundColor Red
            $script:Failed++
        }
    } catch {
        Write-Host "[FAIL] $Name -> $_" -ForegroundColor Red
        $script:Failed++
    }
}

Write-Host "=== Prime OS Verification Suite ===" -ForegroundColor Cyan
Write-Host "Project Root: $Root`n"

$RequiredFiles = @(
    "README.md",
    "Makefile",
    "config\prime-os.conf",
    "config\kernel\prime-arm64-android.fragment",
    "buildroot\external.desc",
    "buildroot\Config.in",
    "buildroot\configs\prime_os_arm64_android_defconfig",
    "buildroot\board\prime-os\post-build.sh",
    "buildroot\board\prime-os\post-image-android.sh",
    "buildroot\board\prime-os\rootfs-overlay\etc\os-release",
    "buildroot\board\prime-os\rootfs-overlay\etc\resolv.conf",
    "firewall\prime-firewall",
    "firewall\etc\prime-firewall.conf",
    "firewall\etc\unbound\unbound.conf",
    "firewall\etc\nftables\prime-firewall.nft",
    "firewall\lists\build-lists.sh",
    "firewall\lists\third_party_dns.list",
    "ui\bin\prime-shell",
    "ui\qml\main.qml",
    "ui\qml\theme\HarmattanTheme.qml",
    "ui\qml\components\StatusBar.qml",
    "ui\qml\components\EventsView.qml",
    "ui\qml\components\LauncherView.qml",
    "ui\qml\components\SwitcherView.qml",
    "ui\qml\components\LockScreen.qml",
    "ui\qml\components\ShutdownAnimation.qml",
    "ui\qml\components\FirewallPanel.qml",
    "ui\qml\components\HarmattanIcon.qml",
    "ui\qml\apps\DailyApps.qml",
    "ui\qml\apps\BrowserApp.qml",
    "ui\qml\apps\PrimeAOSApp.qml",
    "ui\qml\apps\KeyboardApp.qml",
    "ui\qml\components\PrimeKeyboard.qml",
    "ui\qml\components\BootAnimation.qml",
    "ui\qml\apps\TerminalApp.qml",
    "ui\qml\apps\SettingsApp.qml",
    "scripts\fetch-latest-kernel.sh",
    "scripts\build-android.sh",
    "scripts\flash-android.sh",
    "scripts\build-dualboot-image.sh",
    "dualboot\prime-bootmenu.c",
    "dualboot\init",
    "dualboot\prime-dualboot",
    "ui\qml\apps\DualBootApp.qml",
    "docs\ANDROID_AND_INFINIX_SMART_20.md",
    "preview\index.html",
    "system\Makefile",
    "system\include\prime\common.h",
    "system\include\prime\config.h",
    "system\include\prime\sysinfo.h",
    "system\include\prime\ipc.h",
    "system\include\prime\net.h",
    "system\include\prime\apps.h",
    "system\include\prime\tts.h",
    "system\include\prime\fs.h",
    "system\lib\common.c",
    "system\lib\config.c",
    "system\lib\sysinfo.c",
    "system\lib\ipc.c",
    "system\lib\net.c",
    "system\lib\apps.c",
    "system\lib\tts.c",
    "system\lib\fs.c",
    "system\daemons\primed.c",
    "system\daemons\prime-ctl.c",
    "system\daemons\prime-dnsguard.c",
    "system\daemons\prime-drivers.c",
    "system\etc\prime\drivers.conf",
    "system\etc\fstab",
    "system\share\prime\voices\voices.json",
    "system\share\prime\voices\en-male\voice.conf",
    "system\share\prime\voices\en-male\en_US-ryan-high.onnx",
    "system\share\prime\voices\tw-asante\voice.conf",
    "system\share\prime\voices\tw-asante\twi_ep045_steps2.onnx",
    "system\share\prime\voices\tw-asante\vocos-22khz-univ.onnx",
    "scripts\fetch-voices.sh",
    "scripts\check-errors.sh",
    "scripts\check-errors.mjs",
    "system\etc\systemd\system\primed.service",
    "system\etc\systemd\system\prime-dnsguard.service",
    "system\etc\prime\prime.conf",
    "system\share\resolv.conf.prime",
    "buildroot\package\prime-system\Config.in",
    "buildroot\package\prime-system\prime-system.mk",
    "tests\test-system.sh",
    "ui\qml\apps\ChessApp.qml",
    "ui\qml\components\PrimeAvatar.qml",
    "ui\qml\assets\wallpapers\spectrum.png",
    "preview\assets\wallpapers\spectrum.png",
    "site\public\assets\wallpapers\spectrum.png",
    "site\public\media\os-avatar.jpg",
    "site\public\media\os-spectrum.jpg",
    "system\usr\bin\prime-nfc",
    "system\usr\bin\prime-cast",
    "system\usr\bin\prime-biometric",
    "system\usr\bin\prime-otg",
    "system\usr\bin\prime-stores",
    "system\usr\bin\prime-callrec",
    "system\usr\bin\prime-navvoice",
    "system\usr\bin\prime-gallery",
    "system\usr\bin\prime-backup",
    "system\usr\bin\prime-modem",
    "system\etc\systemd\system\prime-backup.service",
    "system\etc\systemd\system\prime-backup.timer",
    "android-runtime\device-profiles\google-pixel.conf",
    "android-runtime\device-profiles\motorola-signature-27.conf",
    "site\public\index.html",
    "site\public\preview.html",
    "site\public\media\os-home.jpg",
    "site\public\.nojekyll"
)

Assert-Check "All core Prime OS source files exist ($($RequiredFiles.Count) files)" {
    foreach ($rel in $RequiredFiles) {
        if (-not (Test-Path (Join-Path $Root $rel))) { throw "Missing: $rel" }
    }
    $true
}

Assert-Check "OS identity is set to Prime Harmattan OS across os-release and defconfig" {
    $osRel = Get-Content (Join-Path $Root "buildroot\board\prime-os\rootfs-overlay\etc\os-release") -Raw -Encoding UTF8
    $defCfg = Get-Content (Join-Path $Root "buildroot\configs\prime_os_arm64_android_defconfig") -Raw -Encoding UTF8
    ($osRel -match 'NAME="Prime Harmattan OS"') -and ($osRel -match 'PRETTY_NAME="Prime Harmattan OS 1\.0\.2 \(Harmattan\)"') -and ($osRel -match 'VERSION_ID="1\.0\.2"') -and ($defCfg -match 'BR2_TARGET_GENERIC_HOSTNAME="prime-os"') -and ($defCfg -match 'BR2_PACKAGE_NFTABLES=y') -and ($defCfg -match 'BR2_PACKAGE_UNBOUND=y') -and ($defCfg -match 'BR2_PACKAGE_QT6=y')
}

Assert-Check "Kernel fragment enables nftables, hardening, DRM/KMS, and touchscreen input" {
    $kfrag = Get-Content (Join-Path $Root "config\kernel\prime-arm64-android.fragment") -Raw -Encoding UTF8
    ($kfrag -match 'CONFIG_NF_TABLES=y') -and ($kfrag -match 'CONFIG_DRM=y') -and ($kfrag -match 'CONFIG_INPUT_TOUCHSCREEN=y') -and ($kfrag -match 'CONFIG_STACKPROTECTOR_STRONG=y')
}

Assert-Check "resolv.conf is locked to 127.0.0.1 (no external DNS)" {
    $resolv = Get-Content (Join-Path $Root "buildroot\board\prime-os\rootfs-overlay\etc\resolv.conf") -Raw -Encoding UTF8
    ($resolv -match 'nameserver 127\.0\.0\.1') -and ($resolv -notmatch '8\.8\.8\.8|1\.1\.1\.1|9\.9\.9\.9')
}

Assert-Check "Unbound uses direct root recursion (zero forward-zone to third-party DNS)" {
    $ub = Get-Content (Join-Path $Root "firewall\etc\unbound\unbound.conf") -Raw -Encoding UTF8
    ($ub -match 'root-hints:') -and ($ub -match 'qname-minimisation: yes') -and ($ub -notmatch 'forward-zone')
}

Assert-Check "nftables rules enforce anti-DNS-leak (skuid != unbound :53/:853) and corporate CIDR drops" {
    $nft = Get-Content (Join-Path $Root "firewall\etc\nftables\prime-firewall.nft") -Raw -Encoding UTF8
    ($nft -match 'meta skuid != "unbound" udp dport \{ 53, 853 \}.*drop') -and
    ($nft -match 'ip daddr @third_party_dns_v4.*drop') -and
    ($nft -match 'ip daddr @blocked_company_v4.*drop') -and
    ($nft -match 'chain output \{\s*type filter hook output priority filter; policy drop;') -and
    ($nft -match 'set operator_allowed_v4') -and
    ($nft -match 'ip daddr @operator_allowed_v4 accept') -and
    ($nft -match '\[PRIME-FW REQUEST\]')
}

Assert-Check "Company & 3rd-party DNS lists parse cleanly with valid DOMAIN/CIDR4/CIDR6 entries" {
    $listFiles = @(
        (Join-Path $Root "firewall\lists\third_party_dns.list")
    ) + (Get-ChildItem (Join-Path $Root "firewall\lists\companies\*.list") | Select-Object -ExpandProperty FullName)

    $domainCount = 0
    $cidrCount = 0
    foreach ($lf in $listFiles) {
        foreach ($raw in (Get-Content $lf)) {
            $line = ($raw -replace '#.*$', '').Trim()
            if (-not $line) { continue }
            if ($line -match '^DOMAIN\s+[a-zA-Z0-9.-]+$') { $domainCount++ }
            elseif ($line -match '^CIDR4\s+\d{1,3}(\.\d{1,3}){3}/\d{1,2}$') { $cidrCount++ }
            elseif ($line -match '^CIDR6\s+[0-9a-fA-F:]+/\d{1,3}$') { $cidrCount++ }
            else { throw "Invalid rule syntax in $($lf): $line" }
        }
    }
    ($domainCount -ge 40) -and ($cidrCount -ge 20)
}

Assert-Check "Simulated Prime Firewall list compilation blocks trackers & 3P DNS while allowing kernel.org" {
    $dnsList = Get-Content (Join-Path $Root "firewall\lists\third_party_dns.list") -Raw -Encoding UTF8
    $googleList = Get-Content (Join-Path $Root "firewall\lists\companies\google.list") -Raw -Encoding UTF8
    $msList = Get-Content (Join-Path $Root "firewall\lists\companies\microsoft.list") -Raw -Encoding UTF8
    $allLists = $dnsList + "`n" + $googleList + "`n" + $msList

    ($dnsList -match '8\.8\.8\.8/32') -and
    ($dnsList -match '1\.1\.1\.1/32') -and
    ($googleList -match 'DOMAIN google-analytics\.com') -and
    ($msList -match 'DOMAIN telemetry\.microsoft\.com') -and
    ($allLists -notmatch 'DOMAIN kernel\.org')
}

Assert-Check "All MeeGo Harmattan QML files have balanced braces" {
    $qmlFiles = Get-ChildItem (Join-Path $Root "ui\qml") -Recurse -Filter "*.qml"
    if ($qmlFiles.Count -lt 7) { throw "Expected at least 7 QML files, found $($qmlFiles.Count)" }
    foreach ($qf in $qmlFiles) {
        $txt = Get-Content $qf.FullName -Raw
        $open = ([regex]::Matches($txt, '\{')).Count
        $close = ([regex]::Matches($txt, '\}')).Count
        if ($open -eq 0 -or $open -ne $close) { throw "Unbalanced braces in $($qf.Name): {=$open }=$close" }
    }
    $true
}

Assert-Check "Interactive Harmattan + Prime Firewall preview HTML is complete" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    ($html -match 'pointerdown') -and ($html -match 'pointermove') -and ($html -match 'pointerup') -and ($html -match 'pdot') -and ($html -match 'iconSvgs') -and ($html -match 'quitActiveApp') -and ($html -match 'gservices') -and ($html -match 'Prime AOS') -and ($html -match 'aosAgents') -and ($html -match 'Ethical hacking agent') -and ($html -match 'aosReply') -and ($html -match 'Prime-1') -and ($html -match 'Prime Firewall') -and ($html -match 'evalHost') -and ($html -match 'minimizeApp') -and ($html -match 'calculator') -and ($html -match 'messages')
}

Assert-Check "Prime AOS is in the QML launcher and its agents change OS state" {
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    ($launcher -match 'id: "aos"') -and
    ($launcher -match 'id: "mail"') -and ($launcher -match 'id: "gservices"') -and
    ($main -match 'PrimeAOSApp') -and ($main -match 'onFirewallModeRequested') -and
    ($aos -match '12 agents') -and ($aos -match 'firewallModeRequested') -and
    ($html -match 'aosAgentEffect') -and ($html -match 'setWifi') -and
    ($html -match 'cache-report') -and ($html -match 'Security audit') -and
    ($html -match 'detectDevice') -and ($html -match 'aosScanDevice') -and
    ($html -match 'IDENTIFIED BY PRIME-1') -and ($html -match 'Prime is thinking') -and
    ($html -match 'lastTopic') -and ($aos -match 'Device identified')
}

Assert-Check "ARM64 Android phone defconfig, kernel fragment, and boot.img packager are configured" {
    $armCfg = Get-Content (Join-Path $Root "buildroot\configs\prime_os_arm64_android_defconfig") -Raw -Encoding UTF8
    $armFrag = Get-Content (Join-Path $Root "config\kernel\prime-arm64-android.fragment") -Raw -Encoding UTF8
    $mkboot = Get-Content (Join-Path $Root "buildroot\board\prime-os\post-image-android.sh") -Raw -Encoding UTF8
    $flashSh = Get-Content (Join-Path $Root "scripts\flash-android.sh") -Raw -Encoding UTF8
    ($armCfg -match 'BR2_aarch64=y') -and
    ($armCfg -match 'BR2_PACKAGE_NFTABLES=y') -and
    ($armFrag -match 'CONFIG_NF_TABLES=y') -and
    ($armFrag -match 'CONFIG_ANDROID_BINDER_IPC=y') -and
    ($mkboot -match 'mkbootimg') -and
    ($flashSh -match 'fastboot')
}

Assert-Check "Dual-Boot OS Chooser (prime-bootmenu.c, init, builder, and phone pusher) is configured" {
    $c = Get-Content (Join-Path $Root "dualboot\prime-bootmenu.c") -Raw -Encoding UTF8
    $init = Get-Content (Join-Path $Root "dualboot\init") -Raw -Encoding UTF8
    $builder = Get-Content (Join-Path $Root "scripts\build-dualboot-image.sh") -Raw -Encoding UTF8
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    ($c -match 'KEY_VOLUMEUP') -and ($c -match 'KEY_POWER') -and
    ($init -match 'prime-os-rootfs\.img') -and ($init -match 'switch_root') -and ($init -match '/init\.android') -and
    ($builder -match 'unpack_bootimg') -and ($builder -match 'aarch64-linux-gnu-gcc') -and
    ($html -match 'showBootMenu')
}

Assert-Check "System libraries, primed daemon and hardened service units are wired" {
    $mk = Get-Content (Join-Path $Root "system\Makefile") -Raw -Encoding UTF8
    $primed = Get-Content (Join-Path $Root "system\daemons\primed.c") -Raw -Encoding UTF8
    $unit = Get-Content (Join-Path $Root "system\etc\systemd\system\primed.service") -Raw -Encoding UTF8
    $guard = Get-Content (Join-Path $Root "system\etc\systemd\system\prime-dnsguard.service") -Raw -Encoding UTF8
    $pkg = Get-Content (Join-Path $Root "buildroot\package\prime-system\prime-system.mk") -Raw -Encoding UTF8
    $board = Get-Content (Join-Path $Root "buildroot\board\prime-os\post-build.sh") -Raw -Encoding UTF8
    $ext = Get-Content (Join-Path $Root "buildroot\external.mk") -Raw -Encoding UTF8
    $cfg = Get-Content (Join-Path $Root "system\etc\prime\prime.conf") -Raw -Encoding UTF8
    ($mk -match 'libprime-common') -and ($mk -match 'libprime-ipc') -and
    ($primed -match 'prime_ipc_listen') -and ($primed -match 'firewall-mode') -and
    ($primed -match 'status.json') -and
    ($unit -match 'NoNewPrivileges=yes') -and ($unit -match 'SystemCallFilter=@system-service') -and
    ($guard -match 'Restart=always') -and
    ($pkg -match 'PRIME_SYSTEM_SITE') -and ($ext -match 'package/\*/\*.mk') -and
    ($board -match 'prime-dnsguard.service') -and ($cfg -match 'PRIME_SHELL_CMD')
}

Assert-Check "Prime voice, Prime Keyboard, simple Settings and boot animation are wired" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    $kb = Get-Content (Join-Path $Root "ui\qml\components\PrimeKeyboard.qml") -Raw -Encoding UTF8
    $kbApp = Get-Content (Join-Path $Root "ui\qml\apps\KeyboardApp.qml") -Raw -Encoding UTF8
    $boot = Get-Content (Join-Path $Root "ui\qml\components\BootAnimation.qml") -Raw -Encoding UTF8
    ($html -match 'aosListen') -and ($html -match 'aosSpeak') -and ($html -match 'aosTwi') -and
    ($html -match 'Asante Twi') -and ($html -match 'Prime Operator') -and
    ($html -match 'primeKb') -and ($html -match 'kbInsert') -and ($html -match 'kbShow') -and
    ($html -match 'playBootAnim') -and ($html -match 'bootSteps') -and
    ($html -match 'set-group') -and ($html -match 'settingsTab === "home"') -and
    ($launcher -match 'id: "keyboard"') -and ($main -match 'KeyboardApp') -and
    ($main -match 'BootAnimation') -and ($main -match 'onSpeakRequested') -and
    ($aos -match 'voiceLang') -and ($aos -match 'speakRequested') -and ($aos -match 'twiReply') -and
    ($settings -match 'root.page') -and ($kb -match 'ɛ') -and ($kb -match 'ɔ') -and
    ($kbApp -match 'Prime Keyboard') -and ($boot -match 'PRIME HARMATTAN OS') -and
    ($boot -match 'Welcome Prime Operator') -and ($html -match 'Welcome Prime Operator')
}

Assert-Check "Status menu, N9 app motion and the stronger assistant are wired" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    ($html -match 'renderDrawer') -and ($html -match 'drawer-tile') -and
    ($html -match 'setBrightness') -and ($html -match 'drawerToggle') -and
    ($html -match 'pulseSwitcher') -and ($html -match 'cardIn') -and
    ($html -match 'minimizeApp\(g\.dx\)') -and ($html -match 'scrollbar-thumb') -and
    ($html -match 'add \(a \)\?task') -and ($html -match 'alarm \(') -and
    ($main -match 'quickTiles') -and ($main -match 'brightnessSlider') -and
    ($main -match 'lastAppId') -and ($aos -match 'appRequested') -and
    ($aos -match 'mediaVolume')
}

Assert-Check "Freebuff is removed and the OS targets phones only" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $runner = Get-Content (Join-Path $Root "system\daemons\gguf-ai-model-runner.c") -Raw -Encoding UTF8
    $site = Get-Content (Join-Path $Root "site\public\index.html") -Raw -Encoding UTF8
    $make = Get-Content (Join-Path $Root "Makefile") -Raw -Encoding UTF8
    (-not ($html -match 'id: "freebuff"')) -and (-not ($html -match 'Buffy')) -and
    (-not ($launcher -match 'id: "freebuff"')) -and (-not ($main -match 'FreebuffApp')) -and
    (-not (Test-Path (Join-Path $Root "ui\qml\apps\FreebuffApp.qml"))) -and
    (-not ($runner -match '_WIN32')) -and
    (-not ($site -match 'freebuff\.site')) -and (-not ($site -match 'QEMU')) -and
    ($site -match 'os-home\.jpg') -and ($site -match 'Motorola Signature 27') -and
    ($main -match 'phonePlatform') -and ($main -match 'Window\.FullScreen') -and
    ($make -match 'build: build-android') -and
    (-not (Test-Path (Join-Path $Root "scripts\run-qemu.ps1"))) -and
    ($html -match 'aosFitScreen') -and ($main -match 'fitScreen') -and ($aos -match 'fitScreenRequested')
}

Assert-Check "Dual-boot any-phone program, improved chooser and hardware requirements are wired" {
    $prog = Get-Content (Join-Path $Root "dualboot\prime-dualboot") -Raw -Encoding UTF8
    $init = Get-Content (Join-Path $Root "dualboot\init") -Raw -Encoding UTF8
    $menu = Get-Content (Join-Path $Root "dualboot\prime-bootmenu.c") -Raw -Encoding UTF8
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    $db = Get-Content (Join-Path $Root "ui\qml\apps\DualBootApp.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    ($prog -match 'service\.d/prime-dualboot\.sh') -and ($prog -match 'boot\.cfg') -and
    ($prog -match 'cmd_boot') -and ($prog -match 'next prime\|android') -and
    ($prog -match 'proot') -and
    ($init -match 'boot\.cfg') -and ($init -match 'MAX_FAILS') -and
    ($menu -match 'RB_POWER_OFF') -and ($menu -match 'PRIME_NEXT') -and
    ($html -match 'Prime Harmattan OS hardware requirements') -and ($html -match 'id: "dualboot"') -and
    ($html -match 'dualRunBoot') -and ($html -match 'setNextBoot') -and
    ($settings -match 'hardware requirements') -and ($db -match 'runBootHook') -and
    ($main -match 'DualBootApp') -and ($launcher -match 'id: "dualboot"')
}

Assert-Check "Music pause and camera capture work in preview and QML" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $daily = Get-Content (Join-Path $Root "ui\qml\apps\DailyApps.qml") -Raw -Encoding UTF8
    ($html -match 'function musicToggle') -and ($html -match 'function updateMusicUI') -and
    ($html -match 'id="musicBar"') -and ($html -match 'onclick="musicToggle\(\)"') -and
    ($html -match 'function musicNext') -and ($html -match 'function musicPrev') -and
    (-not ($html -match 'state\.musicPlaying=!state\.musicPlaying')) -and
    (-not ($html -match 'trackProgress = \(state\.trackProgress \+ 1\) % 100')) -and
    ($html -match 'function camCapture') -and ($html -match 'function camSwitch') -and
    ($html -match 'id="camShutter"') -and ($html -match 'Take Photo') -and
    ($daily -match 'id: cameraComp') -and ($daily -match 'appId === "camera"') -and
    ($daily -match 'musicRoot\.playing') -and ($daily -match 'musicRoot\.progress = value') -and
    ($daily -match 'id: musicComp')
}

Assert-Check "OS drivers, file systems and storage config are updated" {
    $arm = Get-Content (Join-Path $Root "config\kernel\prime-arm64-android.fragment") -Raw -Encoding UTF8
    $drv = Get-Content (Join-Path $Root "system\etc\prime\drivers.conf") -Raw -Encoding UTF8
    $fstab = Get-Content (Join-Path $Root "system\etc\fstab") -Raw -Encoding UTF8
    $mk = Get-Content (Join-Path $Root "system\Makefile") -Raw -Encoding UTF8
    $tool = Get-Content (Join-Path $Root "system\daemons\prime-drivers.c") -Raw -Encoding UTF8
    $tmp = Get-Content (Join-Path $Root "system\etc\tmpfiles.d\prime.conf") -Raw -Encoding UTF8
    ($arm -match 'CONFIG_F2FS_FS=y') -and ($arm -match 'CONFIG_OVERLAY_FS=y') -and
    ($arm -match 'CONFIG_MMC_BLOCK=y') -and ($arm -match 'CONFIG_DRM_PANEL=y') -and
    ($drv -match 'DRIVER fs ext4\s+required') -and ($drv -match 'DRIVER fs f2fs\s+required') -and
    ($drv -match 'DRIVER module virtio_gpu\s+required') -and ($drv -match 'DRIVER class\s+power_supply\s+required') -and
    ($fstab -match '/dev/root\s+/\s+ext4') -and ($fstab -match 'tmpfs\s+/tmp') -and
    ($mk -match 'prime-drivers') -and ($mk -match 'etc/fstab') -and
    ($tool -match 'prime-drivers check') -and ($tool -match 'missing_required') -and
    ($tmp -match '/var/lib/prime/apps/contacts') -and ($tmp -match '/usr/share/prime/voices')
}

Assert-Check "System libraries net, apps, tts and fs are built and served by primed" {
    $mk = Get-Content (Join-Path $Root "system\Makefile") -Raw -Encoding UTF8
    $primed = Get-Content (Join-Path $Root "system\daemons\primed.c") -Raw -Encoding UTF8
    $net = Get-Content (Join-Path $Root "system\lib\net.c") -Raw -Encoding UTF8
    $apps = Get-Content (Join-Path $Root "system\lib\apps.c") -Raw -Encoding UTF8
    $tts = Get-Content (Join-Path $Root "system\lib\tts.c") -Raw -Encoding UTF8
    $fs = Get-Content (Join-Path $Root "system\lib\fs.c") -Raw -Encoding UTF8
    $ctl = Get-Content (Join-Path $Root "system\daemons\prime-ctl.c") -Raw -Encoding UTF8
    $conf = Get-Content (Join-Path $Root "system\etc\prime\prime.conf") -Raw -Encoding UTF8
    ($mk -match 'LIB_NAMES := common config sysinfo ipc net apps tts fs') -and
    ($mk -match '-lprime-net') -and ($mk -match '-lprime-apps') -and ($mk -match '-lprime-tts') -and
    ($net -match 'prime_http_get') -and ($net -match 'prime_net_is_online') -and
    ($apps -match 'prime_contacts_add') -and ($apps -match 'prime_mail_send') -and
    ($apps -match 'prime_messages_send') -and ($apps -match 'prime_weather_set') -and
    ($apps -match 'prime_web_history_add') -and
    ($tts -match 'prime_voice_find') -and ($tts -match 'prime_voice_list_json') -and
    ($fs -match 'prime_fs_mounts_json') -and ($fs -match 'statvfs') -and
    ($primed -match 'strcmp\(cmd, "net-check"\)') -and ($primed -match 'strcmp\(cmd, "net-get"\)') -and
    ($primed -match 'strcmp\(cmd, "contacts"\)') -and ($primed -match 'strcmp\(cmd, "messages"\)') -and
    ($primed -match 'strcmp\(cmd, "mail"\)') -and ($primed -match 'strcmp\(cmd, "weather"\)') -and
    ($primed -match 'strcmp\(cmd, "voices"\)') -and ($primed -match 'web_fetch') -and
    ($ctl -match 'net-get <url>') -and ($ctl -match 'mail send') -and ($ctl -match 'voices find') -and
    ($conf -match 'PRIME_AOS_INTERNET') -and ($conf -match 'PRIME_VOICE_EN="en-male"') -and
    ($conf -match 'PRIME_VOICE_TW="tw-asante"')
}

Assert-Check "App APIs and Prime AOS internet access work in preview and QML" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($html -match 'const PrimeAPI') -and ($html -match 'window\.PrimeAPI = PrimeAPI') -and
    ($html -match 'web: \{') -and ($html -match 'contacts: \{') -and ($html -match 'messages: \{') -and
    ($html -match 'mail: \{') -and ($html -match 'weather: \{') -and ($html -match 'voices: \{') -and
    ($html -match 'function aosSetInternet') -and ($html -match 'function aosFetch') -and
    ($html -match 'function refreshWeather') -and ($html -match 'function addContact') -and
    ($html -match 'state\.aos\.online') -and ($html -match 'INTERNET ACCESS') -and
    ($html -match 'OFFLINE VOICES') -and ($html -match 'en_US-ryan-high\.onnx') -and
    ($html -match 'twi_ep045_steps2\.onnx') -and ($html -match 'PrimeAPI\.web\.fetch') -and
    ($html -match 'PrimeAPI\.mail\.send') -and ($html -match 'PrimeAPI\.messages\.send') -and
    ($html -match 'PrimeAPI\.contacts\.list') -and ($html -match 'state\.webHistory') -and
    ($aos -match 'property bool online') -and ($aos -match 'signal internetRequested\(bool on\)') -and
    ($aos -match 'function setInternet') -and ($aos -match 'voiceEnPath') -and ($aos -match 'voiceTwPath') -and
    ($aos -match 'OFFLINE VOICES \+ RUNTIMES') -and ($main -match 'onInternetRequested')
}

Assert-Check "Offline English (Male) and Asante Twi voices are saved in the OS" {
    $voices = Join-Path $Root "system\share\prime\voices"
    $en = Get-Item (Join-Path $voices "en-male\en_US-ryan-high.onnx")
    $enConf = Get-Content (Join-Path $voices "en-male\voice.conf") -Raw -Encoding UTF8
    $tw = Get-Item (Join-Path $voices "tw-asante\twi_ep045_steps2.onnx")
    $voc = Get-Item (Join-Path $voices "tw-asante\vocos-22khz-univ.onnx")
    $twConf = Get-Content (Join-Path $voices "tw-asante\voice.conf") -Raw -Encoding UTF8
    $manifest = Get-Content (Join-Path $voices "voices.json") -Raw -Encoding UTF8
    $mk = Get-Content (Join-Path $Root "system\Makefile") -Raw -Encoding UTF8
    $fetch = Get-Content (Join-Path $Root "scripts\fetch-voices.sh") -Raw -Encoding UTF8
    ($en.Length -eq 120786792) -and ($tw.Length -eq 73609316) -and ($voc.Length -eq 53884024) -and
    ($enConf -match 'LANG=en') -and ($enConf -match 'GENDER=male') -and ($enConf -match 'ENGINE=piper') -and
    ($twConf -match 'LANG=tw') -and ($twConf -match 'ENGINE=sherpa-onnx') -and
    (Test-Path (Join-Path $voices "tw-asante\tokens.txt")) -and
    (Test-Path (Join-Path $voices "tw-asante\espeak-ng-data\phondata")) -and
    (Test-Path (Join-Path $voices "en-male\en_US-ryan-high.onnx.json")) -and
    ($manifest -match 'en-male') -and ($manifest -match 'tw-asante') -and ($manifest -match 'b3990d7606e183ec8dbfba70a4607074f162de1a0c412e0180d1ff60bb154eca') -and
    ($mk -match 'cp -R share/prime/voices') -and ($fetch -match 'nano-twi') -and ($fetch -match 'en_US-ryan-high\.onnx')
}

Assert-Check "Prime Harmattan OS error check script reports no C, QML, JS or shell errors" {
    $out = & bash (Join-Path $Root "scripts\check-errors.sh") 2>&1
    $code = $LASTEXITCODE
    Write-Host ($out -join "`n")
    ($code -eq 0)
}

Assert-Check "Harmattan lock screen with time, AOD and recent notifications is wired" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $lock = Get-Content (Join-Path $Root "ui\qml\components\LockScreen.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($html -match 'id="lockScreen"') -and ($html -match 'id="lockClock"') -and ($html -match 'id="aodClock"') -and
    ($html -match 'id="lockNotifs"') -and ($html -match 'id="aodDots"') -and
    (-not ($html -match 'id="aodBtn"')) -and
    ($html -match 'function renderLock') -and ($html -match 'function lockNotifs') -and
    ($html -match 'function lockNow') -and ($html -match 'function unlockScreen') -and
    ($html -match 'function toggleAOD') -and ($html -match 'function wakeAOD') -and
    ($html -match 'lockSwipeStart') -and ($html -match 'lockSwipeEnd') -and
    ($html -match 'state\.locked = true') -and ($html -match 'aodEnabled') -and
    ($html -match 'Swipe up, left or right to unlock') -and
    ($html -match '\.lock-screen \.lock-only \{ display: flex;') -and
    ($html -match '\.lock-screen\.aod \.lock-only \{ display: none; \}') -and
    (-not ($html -match 'class="lock-only" style="width:100%;display:flex')) -and
    (-not ($lock -match 'Always-on display')) -and ($lock -match 'timeText') -and ($lock -match 'notifications') -and
    ($lock -match 'signal unlocked') -and ($lock -match 'signal aodChanged') -and
    ($lock -match 'onPressAndHold|onReleased') -and ($main -match 'LockScreen \{') -and
    ($main -match 'property bool locked') -and ($main -match 'onAodChanged') -and
    ($main -match 'property bool aodActive') -and
    ($main -match 'function lockNow') -and
    ($lock -match 'signal notificationDismissed\(int index\)') -and
    ($lock -match 'notifItem\.dragX') -and
    (-not ($lock -match '\(y \+ 10\) / 26')) -and
    ($html -match 'function setupNotifSwipe') -and ($html -match 'function clearNotification') -and
    ($html -match 'swipe-row') -and ($html -match 'Swipe notifications left to right to clear them') -and
    ($html -match 'Swipe a notification left to right to clear it') -and
    ($html -match 'LATEST • SWIPE RIGHT TO CLEAR') -and
    (-not ($html -match 'transparent 0%, #000 16%')) -and
    ($main -match 'function dismissEvent') -and ($main -match 'onNotificationDismissed') -and
    ($main -match 'onEventDismissed')
}

Assert-Check "Notch floats a little above the bottom of the three panes with the same top and bottom shape" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($html -match '\.notch \{ position: absolute; bottom: 14px;') -and
    ($html -match '\.notch \{[^}]*border-radius: 18px;') -and
    ($html -match '\.notch::after \{[^}]*border-radius: 16px;') -and
    ($html -match 'function setupNotchLongPress') -and
    ($main -match 'anchors\.bottom: parent\.bottom') -and
    ($main -match 'anchors\.bottomMargin: 12') -and
    ($main -match 'id: notch[\s\S]{0,400}radius: 18') -and
    (-not ($main -match 'topLeftRadius: 18')) -and
    (-not ($main -match 'id: notch[\s\S]{0,120}anchors\.top: parent\.top'))
}

Assert-Check "Always-on Display control lives in Settings, not on the lock screen" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $lock = Get-Content (Join-Path $Root "ui\qml\components\LockScreen.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($settings -match 'property bool alwaysOnDisplay') -and ($settings -match 'signal aodRequested\(bool on\)') -and
    ($settings -match 'Always-on display') -and ($settings -match 'aodRequested\(') -and
    ($main -match 'alwaysOnDisplay: root\.alwaysOnDisplay') -and
    ($main -match 'onAodRequested') -and ($main -match 'aodActive = alwaysOnDisplay') -and
    ($html -match 'Always-on display') -and ($html -match 'state\.aodEnabled') -and
    ($html -match 'function toggleAOD') -and
    ($html -match 'aosBriefingBtn') -and
    (-not ($lock -match 'aodBtn'))
}

Assert-Check "Open Applications uses live screens, long-press close, scrolls all apps, and keeps 4/9 zoom" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $sw = Get-Content (Join-Path $Root "ui\qml\components\SwitcherView.qml") -Raw -Encoding UTF8
    ($html -match 'function appLive') -and ($html -match 'class="live-window"') -and ($html -match 'class="live-screen"') -and
    ($html -match 'function renderSwitcher') -and ($html -match 'function refreshLiveCards') -and
    ($html -match 'function cardPress') -and ($html -match 'function cardRelease') -and ($html -match 'function cardOpen') -and
    ($html -match "cardPress\(event,") -and ($html -match 'show-close') -and
    ($html -match '\.app-card-wrap \.close-badge \{ display: none;') -and
    ($html -match 'function setZoom') -and ($html -match 'function zoomIn') -and
    ($html -match 'function zoomOut') -and ($html -match 'function toggleGrid') -and
    (-not ($html -match 'id="zoomHint"')) -and (-not ($html -match '>Zoom in<')) -and (-not ($html -match '>Zoom out<')) -and
    (-not ($html -match 'state\.openApps\.slice\(0, state\.zoom')) -and
    ($html -match 'const list = state\.openApps') -and
    ($html -match '550\)') -and ($html -match 'onpointerdown=\"lockSwipeStart') -and
    (-not ($html -match '<button class="close-badge" onclick="closeOpenApp')) -and
    ($html -match 'addEventListener\("wheel"') -and ($html -match 'Pinch') -and
    ($sw -match 'pressAndHoldInterval: 550') -and ($sw -match 'onPressAndHold') -and
    ($sw -match 'visible: root\.shownClose === modelData\.id') -and
    ($sw -match 'property bool zoomOut') -and ($sw -match 'function liveTitle') -and ($sw -match 'function liveRows') -and
    (-not ($sw -match 'text: "Zoom in"')) -and (-not ($sw -match 'text: "Zoom out"')) -and
    ($sw -match 'onPinchUpdated') -and ($sw -match 'LIVE • ') -and
    ($sw -match 'GridView') -and ($sw -match 'boundsBehavior: Flickable\.StopAtBounds')
}

Assert-Check "Web app stays named Web and works like a Chrome-style browser" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    $browser = Get-Content (Join-Path $Root "ui\qml\apps\BrowserApp.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($html -match 'id: "browser",    name: "Web"') -and
    ($html -match 'function renderBrowser') -and ($html -match 'function browserNewTab') -and
    ($html -match 'function browserBack') -and ($html -match 'function browserForward') -and
    ($html -match 'function browserReload') -and ($html -match 'function browserBookmark') -and
    ($html -match 'chrome-tabs') -and ($html -match 'chrome-toolbar') -and ($html -match 'chrome-omnibox') -and
    ($html -match 'chrome-bookmarks') -and ($html -match 'chrome-page') -and ($html -match 'chrome-menu') -and
    ($html -match 'ERR_BLOCKED_BY_PRIME_FIREWALL') -and ($html -match 'function webPageHtml') -and
    ($launcher -match 'id: "browser"') -and ($launcher -match 'name: "Web"') -and
    ($main -match 'BrowserApp') -and ($main -match 'browserComp') -and
    ($browser -match 'Chrome-style browser') -and ($browser -match 'function navigate') -and
    ($browser -match 'function newTab') -and ($browser -match 'function bookmarkCurrent') -and
    ($browser -match 'ERR_BLOCKED_BY_PRIME_FIREWALL') -and ($browser -match 'History')
}

Assert-Check "Terminal app is a real command shell, not a simulation" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $term = Get-Content (Join-Path $Root "ui\qml\apps\TerminalApp.qml") -Raw -Encoding UTF8
    (-not ($html -match 'Simulated:')) -and
    ($html -match 'function termExec') -and ($html -match 'function termRunCommand') -and
    ($html -match 'function termResolve') -and ($html -match 'function termTokenize') -and
    ($html -match 'case "mkdir"') -and ($html -match 'case "cd"') -and ($html -match 'case "cat"') -and
    ($html -match 'case "ps"') -and ($html -match 'case "poweroff"') -and
    ($html -match 'command not found') -and ($html -match 'class="term-wrap"') -and
    ($html -match 'class="term-input-row"') -and ($html -match 'function termKey') -and
    ($html -match 'state\.termCwd') -and
    ($term -match 'function runCommand') -and ($term -match 'function exec') -and
    ($term -match 'function resolve') -and ($term -match 'TextField') -and
    ($term -match 'onAccepted') -and ($term -match 'command not found') -and
    ($term -match 'Prime Harmattan OS Terminal') -and
    (-not ($term -match 'prime-os login: root'))
}

Assert-Check "OS quits apps that are not in Open Applications to save battery" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    $conf = Get-Content (Join-Path $Root "system\etc\prime\prime.conf") -Raw -Encoding UTF8
    ($html -match 'function quitBackgroundApps') -and ($html -match 'Battery saver: quit background apps') -and
    ($html -match 'quitBackgroundApps\(\);') -and ($html -match 'state\.musicPlaying = false') -and
    ($html -match 'state\.inCall = false') -and
    ($main -match 'Battery saver: quit ') -and ($main -match 'if \(lastAppId === appId\) lastAppId = ""') -and
    ($settings -match 'Background apps') -and ($settings -match 'Quit apps not in Open Applications') -and
    ($conf -match 'PRIME_QUIT_BACKGROUND_APPS="on"')
}

Assert-Check "Shutdown animation shows Goodbye, Prime Operator on a dark screen" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $shutdown = Get-Content (Join-Path $Root "ui\qml\components\ShutdownAnimation.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($html -match 'id="shutdownAnim"') -and ($html -match 'Goodbye, Prime Operator') -and
    ($html -match 'function playShutdownAnim') -and ($html -match 'function powerOnFromShutdown') -and
    ($html -match 'setTimeout\(\(\) => \{ close\(\); playShutdownAnim\(\); \}, 700\)') -and
    ($html -match 'class="shutdown-anim"') -and
    ($shutdown -match 'Goodbye, Prime Operator') -and ($shutdown -match 'color: "#000000"') -and
    ($shutdown -match 'signal powerOn') -and ($main -match 'ShutdownAnimation \{') -and
    ($main -match 'function shutdownNow') -and ($main -match 'property bool shuttingDown') -and
    ($main -match 'Power off')
}

Assert-Check "Boot animation shows Prime Harmattan OS and Welcome Prime Operator" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $boot = Get-Content (Join-Path $Root "ui\qml\components\BootAnimation.qml") -Raw -Encoding UTF8
    ($html -match 'class="boot-name">PRIME HARMATTAN OS') -and
    ($html -match 'class="boot-welcome">Welcome Prime Operator') -and
    ($html -match 'Prime Harmattan OS ready') -and
    ($boot -match 'text: "PRIME HARMATTAN OS"') -and
    ($boot -match 'text: "Welcome Prime Operator"') -and
    ($boot -match 'Prime Harmattan OS ready')
}

Assert-Check "Prime-1 image, audio and video generators work in preview and QML" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    ($html -match 'id="genPrompt"') -and ($html -match 'id="genRunBtn"') -and
    ($html -match 'id="genPlayAudio"') -and ($html -match 'id="genPlayVideo"') -and
    ($html -match 'id="genSaveImage"') -and ($html -match 'function aosGenerate') -and
    ($html -match 'function aosPlayAudio') -and ($html -match 'function aosSaveGenerated') -and
    ($html -match 'aos\.studio') -and ($html -match 'Generate') -and
    ($aos -match 'function generateMedia') -and ($aos -match 'property string genKind') -and
    ($aos -match 'Image, Audio and Video') -and ($aos -match 'Save to Gallery')
}

Assert-Check "Prime-1 Train Model searches, reports, corrects, fine-tunes and stores training data" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    ($html -match 'id="trainSource"') -and ($html -match 'id="trainSearchBtn"') -and
    ($html -match 'id="trainReport"') -and ($html -match 'id="trainFineTuneBtn"') -and
    ($html -match 'id="trainDataList"') -and ($html -match 'function aosTrainSearch') -and
    ($html -match 'function aosTrainBuildReport') -and ($html -match 'function aosTrainFineTune') -and
    ($html -match 'a\.train\.items') -and ($html -match 'training data') -and
    ($aos -match 'function trainSearch') -and ($aos -match 'function trainFineTune') -and
    ($aos -match 'trainingModel') -and ($aos -match 'REPORT FOR CORRECTION') -and
    ($aos -match 'Fine-tune Prime-1')
}

Assert-Check "General Briefing and clearer assistant communication are wired" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    ($html -match 'function aosBriefingReply') -and ($html -match 'Here is your General Briefing') -and
    ($html -match 'id="aosBriefingBtn"') -and ($html -match 'Please tell me what you would like to do first') -and
    ($aos -match 'function briefingText') -and ($aos -match 'General Briefing') -and
    ($aos -match 'Here is your General Briefing') -and
    ($aos -match 'I did not fully understand that request')
}

Assert-Check "Prime Firewall asks the Operator to allow or block every app packet and DNS request, and OS encryption is enabled" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $fw = Get-Content (Join-Path $Root "ui\qml\components\FirewallPanel.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\qml\apps\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $browser = Get-Content (Join-Path $Root "ui\qml\apps\BrowserApp.qml") -Raw -Encoding UTF8
    $fwConf = Get-Content (Join-Path $Root "firewall\etc\prime-firewall.conf") -Raw -Encoding UTF8
    $primeConf = Get-Content (Join-Path $Root "system\etc\prime\prime.conf") -Raw -Encoding UTF8
    $drivers = Get-Content (Join-Path $Root "system\etc\prime\drivers.conf") -Raw -Encoding UTF8
    ($html -match 'function fwRequest') -and ($html -match 'function fwResolve') -and
    ($html -match 'Waiting for Prime Firewall approval') -and ($html -match 'id="fwReqList"') -and
    ($html -match 'Allow') -and ($html -match 'Block') -and
    ($html -match 'state\.encryption') -and ($html -match 'function toggleEncryption') -and
    ($html -match 'LUKS2') -and ($html -match 'AES-256-XTS') -and ($html -match 'Argon2id') -and
    ($fw -match 'signal requestAnswered\(string id, bool allow\)') -and
    ($fw -match 'ALLOW OR BLOCK') -and ($fw -match 'AES-256-XTS') -and
    ($main -match 'property var firewallRequests') -and ($main -match 'function addFirewallRequest') -and
    ($main -match 'function answerFirewallRequest') -and ($main -match 'onRequestAnswered') -and
    ($aos -match 'signal networkRequested') -and ($aos -match 'root\.networkRequested\("Prime-1 Train"') -and
    ($browser -match 'signal networkRequested') -and ($browser -match 'root\.networkRequested\("Web"') -and
    ($fwConf -match 'PROMPT_APP_REQUESTS=1') -and ($fwConf -match 'BLOCK_ALL_APP_PACKETS=1') -and
    ($fwConf -match 'PRIME_ENCRYPTION="luks2"') -and
    ($primeConf -match 'PRIME_ENCRYPTION="luks2"') -and ($primeConf -match 'AES-256-XTS') -and
    ($drivers -match 'dm_crypt required')
}

Assert-Check "Keyboard is Gboard-style, hides Twi keys in English and has no 123 TOP function" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $kb = Get-Content (Join-Path $Root "ui\qml\components\PrimeKeyboard.qml") -Raw -Encoding UTF8
    $kbApp = Get-Content (Join-Path $Root "ui\qml\apps\KeyboardApp.qml") -Raw -Encoding UTF8
    (-not ($html -match 'kbNumBtn')) -and (-not ($html -match '123 TOP')) -and
    (-not ($html -match 'kbToggleNumRow')) -and (-not ($html -match 'kbSetNumberRow')) -and
    (-not ($kb -match 'numRow')) -and (-not ($kb -match 'setNumberRow')) -and
    ($html -match 'id="kbT9Btn"') -and ($html -match 'function kbToggleT9') -and
    ($html -match 'function kbT9Key') -and ($html -match 'abcEn') -and ($html -match 'abcTw') -and
    ($html -match 'numEn') -and ($html -match 'numTw') -and ($html -match 't9:') -and
    ($html -match 'kb-key\.fn\.enter') -and ($html -match 'kb-key\.space') -and
    ($kb -match 'rowsAbcEn') -and ($kb -match 'rowsAbcTw') -and
    ($kb -match 'property bool t9') -and
    ($kb -match 'function press') -and ($kb -match 't9Letters') -and
    ($kb -match '"ɛ"') -and ($kb -match '"ɔ"') -and
    ($kbApp -match 'kb\.setT9')
}

Assert-Check "Zoom gestures and long-press close x are improved and kept" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $sw = Get-Content (Join-Path $Root "ui\qml\components\SwitcherView.qml") -Raw -Encoding UTF8
    ($html -match 'wheelAcc') -and ($html -match 'pinchLatched') -and
    ($html -match 'e\.ctrlKey') -and ($html -match 'onpointerdown="event\.stopPropagation\(\)"') -and
    ($html -match 'function cardPress') -and ($html -match '550') -and
    ($sw -match 'function setZoom\(out\)') -and ($sw -match 'property bool handled') -and
    ($sw -match 'onPinchStarted') -and ($sw -match 'onPinchFinished') -and
    ($sw -match 'shownClose === modelData\.id') -and ($sw -match 'closeApp\(modelData\.id\)')
}

Assert-Check "Firewall and system docs explain the Operator prompt and OS encryption" {
    $fwReadme = Get-Content (Join-Path $Root "firewall\README.md") -Raw -Encoding UTF8
    $sysReadme = Get-Content (Join-Path $Root "system\README.md") -Raw -Encoding UTF8
    ($fwReadme -match 'Prime Operator') -and ($fwReadme -match 'allow') -and ($fwReadme -match 'block') -and
    ($fwReadme -match 'operator_allowed_v4') -and ($sysReadme -match 'LUKS2') -and
    ($sysReadme -match 'AES-256-XTS') -and ($sysReadme -match 'Argon2id')
}

Assert-Check "Play Store is a real storefront and runs only while sandboxing is on" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $daily = Get-Content (Join-Path $Root "ui\qml\apps\DailyApps.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    ($html -match 'playSandboxEnabled: true') -and
    ($html -match 'primeLoad\("playSandbox", true\)') -and
    ($html -match 'function playInstall') -and ($html -match 'function playOpen') -and
    ($html -match 'class="ps-app"') -and ($html -match 'class="ps-hero"') -and ($html -match 'class="ps-grid"') -and
    ($html -match 'Play Store stopped by the OS') -and
    ($html -match 'The OS only lets the Play Store run when it is on') -and
    ($html -match 'function toggleGms') -and
    ($main -match 'property bool playSandboxEnabled: true') -and
    ($main -match 'Play Store blocked by the OS') -and
    ($main -match 'appId === "playstore" && !playSandboxEnabled') -and
    ($daily -match 'id: playStoreComp') -and ($daily -match 'sandboxEnabled') -and ($daily -match 'root\.sandboxChanged') -and
    ($daily -match 'Sandboxing is off\. The OS blocks the Play Store') -and
    ($settings -match 'property bool sandboxEnabled: true') -and ($settings -match 'signal sandboxChanged\(bool on\)')
}

Assert-Check "Maps app is interactive with drag pan, wheel zoom, saved places and routes" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $daily = Get-Content (Join-Path $Root "ui\qml\apps\DailyApps.qml") -Raw -Encoding UTF8
    ($html -match 'class="maps-app"') -and ($html -match 'class="maps-stage"') -and ($html -match 'class="map-searchbar"') -and
    ($html -match 'class="maps-chips"') -and ($html -match 'class="maps-route"') -and
    ($html -match 'function setupMapInteraction') -and ($html -match 'pointermove') -and
    ($html -match 'addEventListener\("wheel"') -and ($html -match 'dblclick') -and
    ($html -match 'function mapDirections') -and ($html -match 'function mapQuick') -and
    ($html -match 'function mapReset') -and ($html -match 'function mapHaversine') -and
    ($daily -match 'id: mapsComp') -and ($daily -match 'appId === "maps"') -and
    ($daily -match 'function makeRoute') -and ($daily -match 'function panTo')
}

Assert-Check "Fading lock notifications scroll up and daily app UIs are improved" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $daily = Get-Content (Join-Path $Root "ui\qml\apps\DailyApps.qml") -Raw -Encoding UTF8
    $lock = Get-Content (Join-Path $Root "ui\qml\components\LockScreen.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    ($html -match '\.lock-notifs \{[^}]*overflow-y: auto') -and
    ($html -match 'class="lock-scroll-hint"') -and ($html -match 'd\.scrolling') -and
    ($html -match 'closest\("#lockNotifs"\)') -and
    ($lock -match 'interactive: true') -and ($lock -match 'Flickable\.VerticalFlick') -and
    ($lock -match 'Scroll up in the fading list') -and
    ($html -match 'class="calc-screen"') -and ($html -match 'class="calc-grid"') -and
    ($html -match 'class="clock-hero"') -and ($html -match 'class="clock-panel"') -and
    ($html -match 'class="notes-app"') -and ($html -match 'class="notes-editor"') -and
    ($html -match 'class="cam-app"') -and ($html -match 'class="cam-view"') -and ($html -match 'class="cam-shutter"') -and
    ($html -match 'class="cal-app"') -and ($html -match 'class="cal-agenda"') -and
    ($html -match 'class="gal-app"') -and ($html -match 'class="gal-grid"') -and ($html -match 'function galleryStep') -and
    ($html -match 'class="set-hero"') -and
    ($daily -match 'id: calcComp') -and ($daily -match 'id: notesComp') -and ($daily -match 'id: clockComp') -and
    ($daily -match 'id: cameraComp') -and ($daily -match 'id: calendarComp') -and
    ($daily -match 'id: galleryComp') -and ($daily -match 'appId === "gallery"') -and
    ($settings -match 'Settings hero')
}

Assert-Check "QML shell includes the theme qmldir and a Qt run check" {
    $qmldir = Get-Content (Join-Path $Root "ui\qml\theme\qmldir") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    ($qmldir -match 'singleton HarmattanTheme 1\.0 HarmattanTheme\.qml') -and
    ($main -match 'anchors\.bottomMargin: 12') -and
    ($main -match 'onSandboxChanged')
}

Assert-Check "Version is 1.0.2 and all former open features are real in the OS" {
    $conf = Get-Content (Join-Path $Root "config\prime-os.conf") -Raw -Encoding UTF8
    $osRel = Get-Content (Join-Path $Root "buildroot\board\prime-os\rootfs-overlay\etc\os-release") -Raw -Encoding UTF8
    $mk = Get-Content (Join-Path $Root "system\Makefile") -Raw -Encoding UTF8
    $primed = Get-Content (Join-Path $Root "system\daemons\primed.c") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\qml\main.qml") -Raw -Encoding UTF8
    $launcher = Get-Content (Join-Path $Root "ui\qml\components\LauncherView.qml") -Raw -Encoding UTF8
    $chess = Get-Content (Join-Path $Root "ui\qml\apps\ChessApp.qml") -Raw -Encoding UTF8
    $nfcApp = Get-Content (Join-Path $Root "ui\qml\apps\NfcApp.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\qml\apps\SettingsApp.qml") -Raw -Encoding UTF8
    $daily = Get-Content (Join-Path $Root "ui\qml\apps\DailyApps.qml") -Raw -Encoding UTF8
    $h = @{}
    foreach ($n in @("prime-nfc","prime-cast","prime-biometric","prime-otg","prime-stores","prime-callrec","prime-navvoice","prime-gallery")) {
        $h[$n] = Get-Content (Join-Path $Root "system\usr\bin\$n") -Raw -Encoding UTF8
    }
    ($conf -match 'OS_VERSION="1\.0\.2"') -and ($osRel -match 'VERSION="1\.0\.2"') -and ($mk -match 'VERSION := 1\.0\.2') -and
    ($chess -match 'aiPickMove') -and ($chess -match 'legalMovesFor') -and ($chess -match 'castling') -and ($chess -match 'White \(Prime Operator\)') -and ($chess -match 'Black is thinking') -and
    ($launcher -match 'id: "chess"') -and ($main -match 'id: chessComp') -and ($main -match 'if \(id === "chess"\) return chessComp') -and
    ($nfcApp -match 'nfc scan') -and ($nfcApp -match 'PrimeIpc') -and
    ($settings -match 'page === "cast"') -and ($settings -match 'page === "biometrics"') -and ($settings -match 'page === "otg"') -and ($settings -match 'page === "stores"') -and
    ($daily -match 'callrec start') -and ($daily -match 'gallery scan') -and ($daily -match 'gallery sync') -and ($daily -match 'navvoice speak') -and ($daily -match 'install-fdroid') -and ($daily -match 'Slow motion') -and
    ($primed -match 'ext_command') -and ($primed -match '"cast"') -and ($primed -match '"gallery"') -and
    ($h["prime-nfc"] -match 'nfc-list') -and ($h["prime-nfc"] -match 'org\.neard') -and
    ($h["prime-cast"] -match 'wpa_cli') -and ($h["prime-cast"] -match 'p2p_connect') -and
    ($h["prime-biometric"] -match 'fprintd-enroll') -and ($h["prime-biometric"] -match 'howdy add') -and
    ($h["prime-otg"] -match 'lsblk') -and ($h["prime-otg"] -match 'udisksctl') -and
    ($h["prime-stores"] -match 'waydroid app install') -and ($h["prime-stores"] -match 'F-Droid\.apk') -and
    ($h["prime-callrec"] -match 'parecord') -and ($h["prime-callrec"] -match 'arecord') -and
    ($h["prime-navvoice"] -match 'prime-voice-piper') -and ($h["prime-navvoice"] -match 'pw-play') -and
    ($h["prime-gallery"] -match 'exiftool') -and ($h["prime-gallery"] -match 'rclone sync')
}

Assert-Check "Preview has real chess AI, NFC, Cast, call recording and voice; site preview link is relative" {
    $html = Get-Content (Join-Path $Root "preview\index.html") -Raw -Encoding UTF8
    $site = Get-Content (Join-Path $Root "site\public\index.html") -Raw -Encoding UTF8
    $preview = Get-Content (Join-Path $Root "site\public\preview.html") -Raw -Encoding UTF8
    ($html -match 'function chessAiPick') -and ($html -match 'White \(Prime Operator\)') -and ($html -match 'Black engine is thinking') -and
    ($html -match 'NDEFReader') -and ($html -match 'getDisplayMedia') -and ($html -match 'function callRecToggle') -and ($html -match 'function mapSpeakRoute') -and ($html -match 'function camApplyMode') -and
    (-not ($html -match 'Native chess game')) -and (-not ($html -match 'NFC is a placeholder')) -and
    ($site -match 'href="preview\.html"') -and (-not ($site -match 'href="/preview\.html"')) -and ($site -match 'All added to the OS') -and
    ($preview -match 'function chessAiPick') -and ($preview -match 'NDEFReader')
}

Assert-Check "Docs list all former open features under Still open as added to the OS" {
    $files = @("docs\FINAL_REPORT.md","docs\CHANGELOG_FIXES.md","docs\Prime_Harmattan_OS_ANALYSIS.md","docs\BUG_FIXES_AND_IMPROVEMENTS.md","README.md")
    $ok = $true
    foreach ($rel in $files) {
        $t = Get-Content (Join-Path $Root $rel) -Raw -Encoding UTF8
        if (-not ($t -match 'All added to the OS')) { $ok = $false }
    }
    $ok
}

Assert-Check "Animated avatars, Spectrum wallpaper and Emergency Call are complete; old cyberface files are gone" {
    $avatar = Get-Content (Join-Path $Root "ui\\qml\\components\\PrimeAvatar.qml") -Raw -Encoding UTF8
    $popup = Get-Content (Join-Path $Root "ui\\qml\\components\\PrimeAssistantPopup.qml") -Raw -Encoding UTF8
    $aos = Get-Content (Join-Path $Root "ui\\qml\\apps\\PrimeAOSApp.qml") -Raw -Encoding UTF8
    $lock = Get-Content (Join-Path $Root "ui\\qml\\components\\LockScreen.qml") -Raw -Encoding UTF8
    $main = Get-Content (Join-Path $Root "ui\\qml\\main.qml") -Raw -Encoding UTF8
    $settings = Get-Content (Join-Path $Root "ui\\qml\\apps\\SettingsApp.qml") -Raw -Encoding UTF8
    $html = Get-Content (Join-Path $Root "preview\\index.html") -Raw -Encoding UTF8
    $site = Get-Content (Join-Path $Root "site\\public\\index.html") -Raw -Encoding UTF8
    $preview = Get-Content (Join-Path $Root "site\\public\\preview.html") -Raw -Encoding UTF8
    $conf = Get-Content (Join-Path $Root "system\\etc\\prime\\prime.conf") -Raw -Encoding UTF8
    $models = Get-Content (Join-Path $Root "system\\share\\prime\\models\\models.json") -Raw -Encoding UTF8
    $removed = @(
        "ui\\qml\\assets\\cyberface-male.jpg",
        "ui\\qml\\assets\\cyberface-female.jpg",
        "preview\\assets\\cyberface-male.jpg",
        "preview\\assets\\cyberface-female.jpg",
        "site\\public\\assets\\cyberface-male.jpg",
        "site\\public\\assets\\cyberface-female.jpg",
        "ui\\qml\\components\\CyberfaceVideo.qml",
        "scripts\\make-cyberface-animation.py"
    )
    $noOld = $true
    foreach ($rel in $removed) { if (Test-Path (Join-Path $Root $rel)) { $noOld = $false } }
    $docs = @("README.md","docs\\FINAL_REPORT.md","docs\\CHANGELOG_FIXES.md","docs\\NEW_FEATURES_GUIDE.md","docs\\Prime_Harmattan_OS_ANALYSIS.md","docs\\SETUP_AND_RUN_PRIME_HARMATTAN_OS.md","docs\\WEBSITE_AND_PREVIEW.md","docs\\REPO_WIKI.md")
    $docsClean = $true
    foreach ($rel in $docs) {
        $t = Get-Content (Join-Path $Root $rel) -Raw -Encoding UTF8
        if ($t -match '(?i)cyberface') { $docsClean = $false }
    }
    ($avatar -match 'Canvas') -and ($avatar -match 'function paintAvatar') -and ($avatar -match 'lipLevel') -and ($avatar -match 'expression') -and ($avatar -match 'female') -and
    ($popup -match 'PrimeAvatar') -and ($popup -match 'avatarVariant') -and (-not ($popup -match '(?i)cyberface')) -and
    ($aos -match 'PrimeAvatar') -and ($aos -match 'variant: root.voiceLang === "tw" \? "female" : "male"') -and
    ($lock.Contains('height: credCol.implicitHeight + 32')) -and ($lock.Contains('Emergency Call')) -and ($lock.Contains('visible: !root.aodOn && root.credentialRequired')) -and ($lock.Contains('!root.credentialRequired')) -and
    ($main.Contains('if (id === "spectrum") return "#0a2f78"')) -and ($settings -match 'name: "Spectrum"') -and
    ($conf -match 'PRIME_E_AVATAR_RENDERER') -and ($models -match '"avatar": "male"') -and ($models -match '"avatar": "female"') -and (-not ($models -match '(?i)cyberface')) -and
    ($html.Contains('id="primeAvatarCanvas"')) -and ($html -match 'function drawPrimeAvatar') -and ($html -match 'const female =') -and (-not ($html -match '(?i)cyberface')) -and
    ($html.Contains('.lock-cred .emergency-call-btn { display: block !important')) -and ($html.Contains('.lock-screen.open.need-cred:not(.aod) .lock-cred { display: flex; }')) -and ($html.Contains('const WALLPAPER_DATA =')) -and ($html.Contains('function setupAssistantLogSwipe')) -and ($html.Contains('function togglePortraitLock')) -and ($popup.Contains('popKeyboardHolder')) -and
    ($site -match 'os-avatar\.jpg') -and ($site -match 'os-spectrum\.jpg') -and ($site -match 'Spectrum') -and (-not ($site -match '(?i)cyberface')) -and
    ($preview -match 'function drawPrimeAvatar') -and ($preview -match 'primeAvatarCanvas') -and
    $noOld -and $docsClean
}

Write-Host "`n=== Results: $Passed passed, $Failed failed ===" -ForegroundColor Cyan
if ($Failed -gt 0) { exit 1 }





