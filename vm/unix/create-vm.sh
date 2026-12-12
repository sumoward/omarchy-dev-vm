#!/usr/bin/env bash
# Creates and configures an Omarchy VirtualBox VM on Linux/macOS, downloads the
# latest x86_64 ISO, sets up NAT SSH port forwarding (127.0.0.1:2222 -> 22),
# and creates ~/.ssh/omarchy_ed25519 + ~/.ssh/config entry (`ssh omarchy`).

set -euo pipefail

VM_NAME="${VM_NAME:-Omarchy}"
RAM_MB="${VM_RAM_MB:-8192}"
CPUS="${VM_CPUS:-4}"
DISK_MB="${VM_DISK_MB:-51200}"
SSH_PORT="${VM_SSH_PORT:-2222}"
SSH_USER="${VM_SSH_USER:-$USER}"
ISO_URL="${ISO_URL:-}"
ISO_PATH="${ISO_PATH:-}"

command -v VBoxManage >/dev/null 2>&1 || {
  echo "Error: VBoxManage not found. Install Oracle VirtualBox first." >&2
  exit 1
}

if [[ -z "$ISO_URL" ]]; then
  echo "Discovering latest Omarchy x86_64 ISO from https://omarchy.org/ ..."
  ISO_URL=$(curl -fsSL https://omarchy.org/ | grep -oE 'https://iso\.omarchy\.org/omarchy-[0-9.]+-x86\.iso' | head -n 1)
  [[ -n "$ISO_URL" ]] || { echo "Could not auto-discover ISO URL. Set ISO_URL." >&2; exit 1; }
fi

ISO_FILE=$(basename "$ISO_URL")
ISO_PATH="${ISO_PATH:-$HOME/Downloads/$ISO_FILE}"
mkdir -p "$(dirname "$ISO_PATH")"

if [[ ! -f "$ISO_PATH" ]]; then
  echo "Downloading $ISO_URL -> $ISO_PATH ..."
  curl -fL -C - -o "$ISO_PATH" "$ISO_URL"
else
  echo "Using existing ISO: $ISO_PATH"
fi

if VBoxManage list vms | grep -q "\"$VM_NAME\""; then
  echo "VM '$VM_NAME' already exists. Skipping creation."
else
  VM_DIR="$HOME/VirtualBox VMs/$VM_NAME"
  VDI_PATH="$VM_DIR/$VM_NAME.vdi"

  echo "Creating VirtualBox VM '$VM_NAME' (${RAM_MB} MB RAM, ${CPUS} vCPUs, ${DISK_MB} MB disk)..."
  VBoxManage createvm --name "$VM_NAME" --ostype ArchLinux_64 --register
  VBoxManage modifyvm "$VM_NAME" \
    --memory "$RAM_MB" \
    --cpus "$CPUS" \
    --ioapic on \
    --pae on \
    --rtcuseutc on \
    --firmware efi \
    --tpm-type 2.0 \
    --graphicscontroller vmsvga \
    --vram 128 \
    --accelerate3d off \
    --mouse usbtablet \
    --usb-xhci on \
    --clipboard-mode bidirectional \
    --drag-and-drop bidirectional \
    --nic1 nat \
    --nictype1 virtio \
    --natpf1 "ssh,tcp,127.0.0.1,${SSH_PORT},,22" \
    --audio-enabled on \
    --audio-controller hda \
    --audio-out on \
    --boot1 disk \
    --boot2 dvd \
    --boot3 none \
    --boot4 none
  VBoxManage createmedium disk --filename "$VDI_PATH" --size "$DISK_MB" --format VDI --variant Standard
  VBoxManage storagectl "$VM_NAME" --name SATA --add sata --controller IntelAhci --portcount 2 --hostiocache on
  VBoxManage storageattach "$VM_NAME" --storagectl SATA --port 0 --device 0 --type hdd --medium "$VDI_PATH" --nonrotational on --discard on
  VBoxManage storageattach "$VM_NAME" --storagectl SATA --port 1 --device 0 --type dvddrive --medium "$ISO_PATH"
fi

mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
KEY_PATH="$HOME/.ssh/omarchy_ed25519"
if [[ ! -f "$KEY_PATH" ]]; then
  ssh-keygen -t ed25519 -f "$KEY_PATH" -N "" -C "omarchy-dev-vm"
fi

ALIAS_NAME=$(echo "$VM_NAME" | tr '[:upper:]' '[:lower:]')
if ! grep -qE "^Host[[:space:]]+${ALIAS_NAME}\b" "$HOME/.ssh/config" 2>/dev/null; then
  cat >> "$HOME/.ssh/config" <<EOF

Host ${ALIAS_NAME}
    HostName 127.0.0.1
    Port ${SSH_PORT}
    User ${SSH_USER}
    IdentityFile ~/.ssh/omarchy_ed25519
EOF
fi

echo "VM '$VM_NAME' is ready. Boot it in VirtualBox, install Omarchy, enable sshd, then run:"
echo "  docker compose --profile provision run --rm provision"
