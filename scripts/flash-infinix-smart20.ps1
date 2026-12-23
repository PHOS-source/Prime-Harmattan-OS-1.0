# Windows helper: install Prime OS dual-boot on Infinix Smart 20.
# Copies prime-os-rootfs.img to /sdcard/PrimeOS/ and flashes the dual-boot image.
# Do NOT flash boot-prime-os.img to a phone: it holds the whole OS in the RAM disk
# and does not fit the boot partition.
# WARNING: Unlocking the bootloader wipes all user data. Back up stock boot.img & vbmeta.img first!

param(
    [string]$RootfsImage = "$PSScriptRoot\..\out\android\prime-os-rootfs.img",
    [string]$DualBootImage = "$PSScriptRoot\..\out\android\boot-dualboot-prime-os.img",
    [string]$VbmetaImage = "$PSScriptRoot\..\out\android\stock-vbmeta.img",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

Write-Host "=== Prime OS - Infinix Smart 20 Dual-Boot Installer ===" -ForegroundColor Cyan

$fastboot = Get-Command fastboot -ErrorAction SilentlyContinue
$adb = Get-Command adb -ErrorAction SilentlyContinue

if (-not $fastboot -or -not $adb) {
    Write-Error "adb and fastboot are required (winget install Google.PlatformTools)."
    exit 1
}

if (-not (Test-Path $RootfsImage)) {
    Write-Error "Missing '$RootfsImage'. Run 'make build-android' in WSL2 first."
    exit 1
}

if (-not (Test-Path $DualBootImage)) {
    Write-Error "Missing '$DualBootImage'. Run 'make build-dualboot' in WSL2 first (uses your stock boot.img)."
    exit 1
}

if ($DryRun) {
    Write-Host "[DryRun] Step 1: adb shell mkdir -p /sdcard/PrimeOS" -ForegroundColor Green
    Write-Host "[DryRun] Step 2: adb push `"$RootfsImage`" /sdcard/PrimeOS/prime-os-rootfs.img" -ForegroundColor Green
    Write-Host "[DryRun] Step 3: adb reboot bootloader" -ForegroundColor Green
    Write-Host "[DryRun] Step 4: fastboot --disable-verity --disable-verification flash vbmeta `"$VbmetaImage`"" -ForegroundColor Green
    Write-Host "[DryRun] Step 5: fastboot flash boot `"$DualBootImage`"" -ForegroundColor Green
    Write-Host "[DryRun] Step 6: fastboot reboot  (choose Prime OS or Android with Volume keys + Power)" -ForegroundColor Green
    exit 0
}

Write-Host "[1/5] Copying prime-os-rootfs.img to /sdcard/PrimeOS/ on the phone..." -ForegroundColor Yellow
& $adb shell "mkdir -p /sdcard/PrimeOS"
& $adb push $RootfsImage /sdcard/PrimeOS/prime-os-rootfs.img

$confirm = Read-Host "Have you backed up stock boot.img/vbmeta.img and unlocked the bootloader? Type YES to flash the dual-boot image"
if ($confirm -ne "YES") {
    Write-Host "Stopped safely. prime-os-rootfs.img is on /sdcard/PrimeOS/. No partition was changed." -ForegroundColor Yellow
    exit 0
}

Write-Host "[2/5] Rebooting phone into fastboot..." -ForegroundColor Yellow
& $adb reboot bootloader
Start-Sleep -Seconds 5

Write-Host "[3/5] Verify fastboot device..." -ForegroundColor Yellow
& $fastboot devices

if (Test-Path $VbmetaImage) {
    Write-Host "[4/5] Disabling AVB verity on vbmeta and flashing the dual-boot image..." -ForegroundColor Yellow
    & $fastboot --disable-verity --disable-verification flash vbmeta $VbmetaImage
} else {
    Write-Warning "stock-vbmeta.img not provided; skipping vbmeta patch (boot may fail if AVB2.0 is active)."
    Write-Host "[4/5] Flashing the dual-boot image..." -ForegroundColor Yellow
}

& $fastboot flash boot $DualBootImage

Write-Host "[5/5] Rebooting phone. Use Volume Up/Down + Power to pick Prime OS or Android." -ForegroundColor Green
& $fastboot reboot
