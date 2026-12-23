# Windows Helper: Install WSL2 (Ubuntu) + QEMU for compiling and running Prime OS
# Run from an elevated (Administrator) PowerShell terminal.

Write-Host "[Prime OS] Installing WSL2 (Ubuntu) and QEMU..." -ForegroundColor Cyan

wsl --install -d Ubuntu
winget install --id SoftwareFreedomConservancy.QEMU -e --source winget

Write-Host ""
Write-Host "Next steps after rebooting (if WSL2 requested a restart):" -ForegroundColor Green
Write-Host "  1. Open Ubuntu (WSL2) and install build prerequisites:"
Write-Host "     sudo apt update && sudo apt install -y build-essential bc bison flex libssl-dev libelf-dev cpio unzip rsync curl python3 xorriso grub-pc-bin grub-efi-amd64-bin"
Write-Host "  2. cd /mnt/c/Users/redst/.gemini/antigravity/scratch/PrimeOS && make build"
Write-Host "  3. Back in Windows PowerShell: .\scripts\run-qemu.ps1"
