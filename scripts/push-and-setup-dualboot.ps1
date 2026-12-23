# Windows Helper: Push Prime OS rootfs image onto Infinix Smart 20 storage & flash Dual-Boot Chooser
param(
    [string]$RootfsImage = "$PSScriptRoot\..\out\android\prime-os-rootfs.img",
    [string]$DualBootImage = "$PSScriptRoot\..\out\android\boot-dualboot-prime-os.img",
    [string]$VbmetaImage = "$PSScriptRoot\..\out\android\stock-vbmeta.img",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
Write-Host "=== Prime OS — Phone Storage Copy & Dual-Boot Setup ===" -ForegroundColor Cyan

$adb = Get-Command adb -ErrorAction SilentlyContinue
$fastboot = Get-Command fastboot -ErrorAction SilentlyContinue
if (-not $adb -or -not $fastboot) {
    Write-Error "adb and fastboot are required. Install via: winget install Google.PlatformTools"
    exit 1
}

if (-not (Test-Path $RootfsImage)) {
    Write-Error "Missing '$RootfsImage'. Run 'make build-android' in WSL2 first."
    exit 1
}
if (-not (Test-Path $DualBootImage)) {
    Write-Error "Missing '$DualBootImage'. Run 'bash scripts/build-dualboot-image.sh out/android/stock-boot.img' in WSL2 first."
    exit 1
}

if ($DryRun) {
    Write-Host "[DryRun] Step 1: adb shell mkdir -p /sdcard/PrimeOS" -ForegroundColor Green
    Write-Host "[DryRun] Step 2: adb push `"$RootfsImage`" /sdcard/PrimeOS/prime-os-rootfs.img" -ForegroundColor Green
    Write-Host "[DryRun] Step 3: adb reboot bootloader" -ForegroundColor Green
    Write-Host "[DryRun] Step 4: fastboot --disable-verity --disable-verification flash vbmeta `"$VbmetaImage`"" -ForegroundColor Green
    Write-Host "[DryRun] Step 5: fastboot flash boot `"$DualBootImage`"" -ForegroundColor Green
    Write-Host "[DryRun] Step 6: fastboot reboot  (Phone displays Prime OS vs Android chooser)" -ForegroundColor Green
    exit 0
}

Write-Host "[1/5] Copying prime-os-rootfs.img to /sdcard/PrimeOS/ on phone..." -ForegroundColor Yellow
& $adb shell "mkdir -p /sdcard/PrimeOS"
& $adb push $RootfsImage /sdcard/PrimeOS/prime-os-rootfs.img

$confirm = Read-Host "Rootfs copied to phone. Reboot to bootloader and flash Dual-Boot menu? Type YES to continue"
if ($confirm -ne "YES") {
    Write-Host "Stopped before flashing. Rootfs remains on /sdcard/PrimeOS/." -ForegroundColor Yellow
    exit 0
}

Write-Host "[2/5] Rebooting phone into fastboot..." -ForegroundColor Yellow
& $adb reboot bootloader
Start-Sleep -Seconds 5

if (Test-Path $VbmetaImage) {
    Write-Host "[3/5] Flashing vbmeta with verity disabled..." -ForegroundColor Yellow
    & $fastboot --disable-verity --disable-verification flash vbmeta $VbmetaImage
}

Write-Host "[4/5] Flashing dual-boot boot image..." -ForegroundColor Yellow
& $fastboot flash boot $DualBootImage

Write-Host "[5/5] Rebooting phone! Use Volume Up/Down + Power to pick Prime OS or Android." -ForegroundColor Green
& $fastboot reboot
