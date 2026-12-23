# Windows Helper: Launch Prime OS ISO in QEMU
param(
    [string]$IsoPath = "$PSScriptRoot\..\out\prime-os.iso"
)

$qemu = Get-Command qemu-system-x86_64 -ErrorAction SilentlyContinue
if (-not $qemu -and (Test-Path "C:\Program Files\qemu\qemu-system-x86_64.exe")) {
    $qemu = "C:\Program Files\qemu\qemu-system-x86_64.exe"
}
if (-not $qemu) {
    Write-Error "QEMU not found. Run .\scripts\setup-wsl-and-qemu.ps1 first."
    exit 1
}
if (-not (Test-Path $IsoPath)) {
    Write-Error "Prime OS ISO not found at '$IsoPath'. Build it inside WSL2 with 'make build' first."
    exit 1
}

& $qemu -m 2048 -smp 2 -cdrom $IsoPath -boot d -vga virtio -netdev user,id=net0 -device virtio-net-pci,netdev=net0
