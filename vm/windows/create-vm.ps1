<#
.SYNOPSIS
    Creates and configures an Omarchy VirtualBox VM on Windows, downloads the
    latest x86_64 ISO, sets up NAT SSH port forwarding (127.0.0.1:2222 -> 22),
    and creates a dedicated SSH key + ~/.ssh/config entry (`ssh omarchy`).

.EXAMPLE
    .\vm\windows\create-vm.ps1 -VmName Omarchy -RamMB 8192 -Cpus 4 -DiskMB 51200
#>
[CmdletBinding()]
param(
    [string]$VmName = "Omarchy",
    [int]$RamMB = 8192,
    [int]$Cpus = 4,
    [int]$DiskMB = 51200,
    [int]$SshPort = 2222,
    [string]$SshUser = $env:USERNAME,
    [string]$IsoUrl = "",
    [string]$IsoPath = "",
    [switch]$StartVm
)

$ErrorActionPreference = "Stop"

$vboxManage = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
if (-not (Test-Path $vboxManage)) {
    throw "VirtualBox not found at '$vboxManage'. Install it first: winget install -e --id Oracle.VirtualBox"
}

function Invoke-VBox {
    param([string[]]$Arguments)
    & $vboxManage @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "VBoxManage failed ($LASTEXITCODE): $($Arguments -join ' ')"
    }
}

# 1. Discover latest x86_64 ISO URL from omarchy.org if not supplied
if (-not $IsoUrl) {
    Write-Host "Discovering latest Omarchy x86_64 ISO from https://omarchy.org/ ..." -ForegroundColor Cyan
    $links = (Invoke-WebRequest -UseBasicParsing "https://omarchy.org/").Links |
        Where-Object { $_.href -match 'omarchy-.*-x86\.iso$' } |
        Select-Object -ExpandProperty href -Unique
    $IsoUrl = $links | Select-Object -First 1
    if (-not $IsoUrl) {
        throw "Could not auto-discover Omarchy ISO URL. Pass -IsoUrl explicitly."
    }
}

$isoFileName = Split-Path $IsoUrl -Leaf
if (-not $IsoPath) {
    $IsoPath = Join-Path "$env:USERPROFILE\Downloads" $isoFileName
}

# 2. Download ISO (resumable via curl.exe)
if (-not (Test-Path $IsoPath)) {
    Write-Host "Downloading $IsoUrl -> $IsoPath ..." -ForegroundColor Cyan
    curl.exe -L --fail --continue-at - -o $IsoPath $IsoUrl
    if ($LASTEXITCODE -ne 0) { throw "Failed to download ISO from $IsoUrl" }
} else {
    Write-Host "Using existing ISO: $IsoPath" -ForegroundColor Green
}

# 3. Create & configure VirtualBox VM (if it doesn't already exist)
$existing = & $vboxManage list vms
if ($existing -match "`"$VmName`"") {
    Write-Host "VM '$VmName' already exists. Skipping creation." -ForegroundColor Yellow
} else {
    $vmDir = Join-Path "$env:USERPROFILE\VirtualBox VMs" $VmName
    $vdiPath = Join-Path $vmDir "$VmName.vdi"

    Write-Host "Creating VirtualBox VM '$VmName' ($RamMB MB RAM, $Cpus vCPUs, $DiskMB MB disk)..." -ForegroundColor Cyan
    Invoke-VBox @("createvm", "--name", $VmName, "--ostype", "ArchLinux_64", "--register")
    Invoke-VBox @(
        "modifyvm", $VmName,
        "--memory", "$RamMB",
        "--cpus", "$Cpus",
        "--ioapic", "on",
        "--pae", "on",
        "--rtcuseutc", "on",
        "--firmware", "efi",
        "--tpm-type", "2.0",
        "--graphicscontroller", "vmsvga",
        "--vram", "128",
        "--accelerate3d", "off",
        "--mouse", "usbtablet",
        "--usb-xhci", "on",
        "--clipboard-mode", "bidirectional",
        "--drag-and-drop", "bidirectional",
        "--nic1", "nat",
        "--nictype1", "virtio",
        "--natpf1", "ssh,tcp,127.0.0.1,$SshPort,,22",
        "--audio-enabled", "on",
        "--audio-controller", "hda",
        "--audio-out", "on",
        "--boot1", "disk",
        "--boot2", "dvd",
        "--boot3", "none",
        "--boot4", "none"
    )
    Invoke-VBox @("createmedium", "disk", "--filename", $vdiPath, "--size", "$DiskMB", "--format", "VDI", "--variant", "Standard")
    Invoke-VBox @("storagectl", $VmName, "--name", "SATA", "--add", "sata", "--controller", "IntelAhci", "--portcount", "2", "--hostiocache", "on")
    Invoke-VBox @("storageattach", $VmName, "--storagectl", "SATA", "--port", "0", "--device", "0", "--type", "hdd", "--medium", $vdiPath, "--nonrotational", "on", "--discard", "on")
    Invoke-VBox @("storageattach", $VmName, "--storagectl", "SATA", "--port", "1", "--device", "0", "--type", "dvddrive", "--medium", $IsoPath)
    Write-Host "VM '$VmName' created successfully." -ForegroundColor Green
}

# 4. Generate dedicated SSH key and add `Host omarchy` to ~/.ssh/config
$sshDir = Join-Path $env:USERPROFILE ".ssh"
if (-not (Test-Path $sshDir)) { New-Item -ItemType Directory -Path $sshDir | Out-Null }
$keyPath = Join-Path $sshDir "omarchy_ed25519"
if (-not (Test-Path $keyPath)) {
    ssh-keygen.exe -t ed25519 -f $keyPath -N '""' -C "omarchy-dev-vm"
}

$sshConfig = Join-Path $sshDir "config"
$aliasName = $VmName.ToLower()
if (-not (Test-Path $sshConfig) -or -not ((Get-Content $sshConfig -Raw) -match "(?m)^Host\s+$aliasName\b")) {
    $entry = @"

Host $aliasName
    HostName 127.0.0.1
    Port $SshPort
    User $SshUser
    IdentityFile ~/.ssh/omarchy_ed25519
"@
    Add-Content -Path $sshConfig -Value $entry
    Write-Host "Added 'Host $aliasName' to $sshConfig" -ForegroundColor Green
}

if ($StartVm) {
    Invoke-VBox @("startvm", $VmName, "--type", "gui")
}

Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  1. Open Oracle VirtualBox and start '$VmName' to run the Omarchy installer (~1 min)."
Write-Host "  2. On first boot (if screen is black on VMSVGA), press Ctrl+Alt+F2 for TTY2 and run:"
Write-Host "     .\vm\windows\ssh-bootstrap.ps1 -VmName $VmName -User $SshUser"
Write-Host "  3. Provision the entire dev/AI/Ollama/plugins stack:"
Write-Host "     docker compose --profile provision run --rm provision"
