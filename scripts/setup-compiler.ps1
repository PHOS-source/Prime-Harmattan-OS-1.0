# Prime OS: install the portable C compiler (Zig) for this user.
# No administrator rights and no reboot are needed.
# Zig can cross-compile the Linux targets Prime OS uses: ARM64 phones and x86_64 PCs.
$ErrorActionPreference = "Stop"

$ToolDir = Join-Path $env:LOCALAPPDATA "prime-toolchain"
$ZigDir = Join-Path $ToolDir "zig"
$Zig = Join-Path $ZigDir "zig.exe"

if (Test-Path $Zig) {
    Write-Host "[OK] Compiler already installed: $(& $Zig version)" -ForegroundColor Green
    Write-Host "     Path: $Zig"
    exit 0
}

Write-Host "=== Prime OS compiler setup (portable Zig) ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $ToolDir | Out-Null

$index = Invoke-RestMethod -Uri "https://ziglang.org/download/index.json" -UseBasicParsing
$ver = ($index.PSObject.Properties.Name | Where-Object { $_ -ne "master" })[0]
$pkg = $index.$ver.'x86_64-windows'
Write-Host "Downloading Zig $ver ($([math]::Round($pkg.size / 1MB)) MB)..."
$zip = Join-Path $ToolDir "zig.zip"
Invoke-WebRequest -Uri $pkg.tarball -OutFile $zip -UseBasicParsing

if ($pkg.shasum) {
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $pkg.shasum.ToLower()) { throw "Download checksum does not match." }
}

Write-Host "Extracting..."
Expand-Archive -Path $zip -DestinationPath $ToolDir -Force
Remove-Item $zip -Force

$inner = Get-ChildItem $ToolDir -Directory | Where-Object { $_.Name -like "zig-*" } | Select-Object -First 1
if (-not $inner) { throw "The Zig folder was not found after extraction." }
if (Test-Path $ZigDir) { Remove-Item $ZigDir -Recurse -Force }
Move-Item $inner.FullName $ZigDir

Write-Host "[OK] Installed: $(& $Zig version)" -ForegroundColor Green
Write-Host "     Path: $Zig"
Write-Host "Next: powershell -ExecutionPolicy Bypass -File .\scripts\compile-all.ps1"
