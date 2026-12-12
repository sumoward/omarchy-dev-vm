<#
.SYNOPSIS
    Prints or injects the one-time SSH bootstrap command inside a freshly
    installed Omarchy VM (enables sshd, opens UFW port 22/tcp, and authorizes
    ~/.ssh/omarchy_ed25519.pub).

.EXAMPLE
    # Just print the command to run inside Omarchy:
    .\vm\windows\ssh-bootstrap.ps1

    # Or inject it directly into a focused TTY/terminal inside VirtualBox:
    .\vm\windows\ssh-bootstrap.ps1 -InjectIntoVm -VmName Omarchy
#>
[CmdletBinding()]
param(
    [string]$VmName = "Omarchy",
    [string]$KeyPubPath = "$env:USERPROFILE\.ssh\omarchy_ed25519.pub",
    [switch]$InjectIntoVm
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $KeyPubPath)) {
    throw "Public key not found at '$KeyPubPath'. Run .\vm\windows\create-vm.ps1 first."
}

$pubKey = (Get-Content $KeyPubPath -Raw).Trim()
$cmd1 = "mkdir -p ~/.ssh && chmod 700 ~/.ssh && echo '$pubKey' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
$cmd2 = "sudo pacman -S --needed --noconfirm openssh && sudo systemctl enable --now sshd && (sudo ufw allow 22/tcp || true)"

if (-not $InjectIntoVm) {
    Write-Host "Run these two commands inside your Omarchy TTY (Ctrl+Alt+F2) or terminal:" -ForegroundColor Cyan
    Write-Host ""
    Write-Host $cmd1 -ForegroundColor Yellow
    Write-Host $cmd2 -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Then verify from Windows: ssh omarchy" -ForegroundColor Green
    exit 0
}

$vboxManage = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
if (-not (Test-Path $vboxManage)) {
    throw "VirtualBox not found at '$vboxManage'."
}

Write-Host "Sending SSH key authorization to focused terminal/TTY in '$VmName'..." -ForegroundColor Cyan
& $vboxManage controlvm $VmName keyboardputstring "$cmd1`n"
Start-Sleep -Seconds 1
& $vboxManage controlvm $VmName keyboardputstring "$cmd2`n"
Write-Host "Done. Enter your sudo password inside the VM window if prompted, then run: ssh omarchy" -ForegroundColor Green
