# Windows helper: set up Prime OS dual-boot on any Android phone (root or Termux).
# Pushes the rootfs image and the prime-dualboot program to the phone, then runs "install".
param(
    [string]$RootfsImage = "$PSScriptRoot\..\out\android\prime-os-rootfs.img",
    [ValidateSet("prime", "android")]
    [string]$Next = "prime",
    [switch]$SkipPush
)

$ErrorActionPreference = "Stop"
Write-Host "=== Prime OS - Dual-Boot Setup for any Android phone ===" -ForegroundColor Cyan

$adb = Get-Command adb -ErrorAction SilentlyContinue
if (-not $adb) {
    Write-Error "adb is required. Install via: winget install Google.PlatformTools"
    exit 1
}

$devices = & adb devices | Select-String -Pattern "device$"
if (-not $devices) {
    Write-Error "No Android phone found. Connect USB and turn on USB debugging."
    exit 1
}

$program = Join-Path $PSScriptRoot "..\dualboot\prime-dualboot"

Write-Host "[1/4] Detecting phone..." -ForegroundColor Yellow
& adb shell "getprop ro.product.brand; getprop ro.product.model; getprop ro.build.version.release; getprop ro.product.cpu.abi"

Write-Host "[2/4] Pushing prime-dualboot to /sdcard/PrimeOS/..." -ForegroundColor Yellow
& adb shell "mkdir -p /sdcard/PrimeOS"
& adb push $program /sdcard/PrimeOS/prime-dualboot

if (-not $SkipPush) {
    if (-not (Test-Path $RootfsImage)) {
        Write-Error "Missing '$RootfsImage'. Run 'make build-android' in WSL2 first."
        exit 1
    }
    Write-Host "[3/4] Pushing prime-os-rootfs.img (this takes a few minutes)..." -ForegroundColor Yellow
    & adb push $RootfsImage /sdcard/PrimeOS/prime-os-rootfs.img
} else {
    Write-Host "[3/4] Skipped image push (-SkipPush)." -ForegroundColor DarkGray
}

Write-Host "[4/4] Installing the restart hook..." -ForegroundColor Yellow
$hasRoot = (& adb shell "su -c id" 2>$null | Select-String "uid=0")
if ($hasRoot) {
    & adb shell "su -c 'sh /sdcard/PrimeOS/prime-dualboot install'"
    & adb shell "su -c 'sh /sdcard/PrimeOS/prime-dualboot next $Next'"
} else {
    Write-Host "No root found. Running the Termux path (needs Termux + proot + Termux:Boot)." -ForegroundColor Yellow
    & adb shell "sh /sdcard/PrimeOS/prime-dualboot install"
    & adb shell "sh /sdcard/PrimeOS/prime-dualboot next $Next"
}

Write-Host "Done. Restart the phone: Prime OS starts when next=$Next." -ForegroundColor Green
Write-Host "To go back to Android: prime-dualboot recover" -ForegroundColor Green
