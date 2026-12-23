# Windows Helper: Flash Prime OS onto Infinix Smart 20 (MediaTek Helio G81 Ultimate)
# WARNING: Unlocking the bootloader wipes all user data. Back up stock boot.img & vbmeta.img first!

param(
    [string]$BootImage = "$PSScriptRoot\..\out\android\boot-prime-os.img",
    [string]$VbmetaImage = "$PSScriptRoot\..\out\android\stock-vbmeta.img",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

Write-Host "=== Prime OS — Infinix Smart 20 Fastboot Flasher ===" -ForegroundColor Cyan

$fastboot = Get-Command fastboot -ErrorAction SilentlyContinue
$adb = Get-Command adb -ErrorAction SilentlyContinue

if (-not $fastboot) {
    Write-Error "fastboot not found. Install Android Platform Tools (winget install Google.PlatformTools)."
    exit 1
}

if (-not (Test-Path $BootImage)) {
    Write-Error "Boot image not found at '$BootImage'. Build ARM64 Android target first ('make build-android' in WSL2)."
    exit 1
}

if ($adb) {
    Write-Host "[1/5] Checking ADB connection..." -ForegroundColor Yellow
    & $adb devices
}

Write-Host "[2/5] Verify fastboot device..." -ForegroundColor Yellow
& $fastboot devices

if ($DryRun) {
    Write-Host "[DryRun] Would execute:" -ForegroundColor Green
    Write-Host "  fastboot --disable-verity --disable-verification flash vbmeta `"$VbmetaImage`""
    Write-Host "  fastboot flash boot `"$BootImage`""
    Write-Host "  fastboot reboot"
    exit 0
}

$confirm = Read-Host "Have you backed up stock boot.img/vbmeta.img and unlocked the bootloader? Type YES to flash"
if ($confirm -ne "YES") {
    Write-Host "Aborted safely. No partitions were modified." -ForegroundColor Yellow
    exit 0
}

if (Test-Path $VbmetaImage) {
    Write-Host "[3/5] Disabling AVB verity on vbmeta..." -ForegroundColor Yellow
    & $fastboot --disable-verity --disable-verification flash vbmeta $VbmetaImage
} else {
    Write-Warning "stock-vbmeta.img not provided; skipping vbmeta patch (boot may fail if AVB2.0 is active)."
}

Write-Host "[4/5] Flashing Prime OS boot image..." -ForegroundColor Yellow
& $fastboot flash boot $BootImage

Write-Host "[5/5] Rebooting Infinix Smart 20 into Prime OS..." -ForegroundColor Green
& $fastboot reboot
