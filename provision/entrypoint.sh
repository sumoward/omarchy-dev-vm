#!/usr/bin/env bash
set -euo pipefail

SSH_HOST="${VM_SSH_HOST:-host.docker.internal}"
SSH_PORT="${VM_SSH_PORT:-2222}"
SSH_USER="${VM_SSH_USER:-sumow}"
SSH_KEY_SRC="${VM_SSH_KEY_IN_CONTAINER:-/run/secrets/ssh_key}"
ONLY_MODULES="${ONLY_MODULES:-}"

if [[ ! -f "$SSH_KEY_SRC" ]]; then
  echo "Error: SSH private key not mounted at $SSH_KEY_SRC" >&2
  echo "Mount your ~/.ssh/omarchy_ed25519 key (see docker-compose.yml)." >&2
  exit 1
fi

install -m 700 -d /root/.ssh
install -m 600 "$SSH_KEY_SRC" /root/.ssh/id_ed25519

SSH_OPTS=(
  -i /root/.ssh/id_ed25519
  -p "$SSH_PORT"
  -o StrictHostKeyChecking=accept-new
  -o BatchMode=yes
  -o ConnectTimeout=10
)

echo "==> Connecting to ${SSH_USER}@${SSH_HOST}:${SSH_PORT}..."
ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SSH_HOST}" "hostname && uname -r"

echo "==> Syncing provisioner bundle to remote /tmp/omarchy-provision..."
ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SSH_HOST}" "rm -rf /tmp/omarchy-provision && mkdir -p /tmp/omarchy-provision"
tar -C /workspace -cf - config provision projects \
  | ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SSH_HOST}" "tar -C /tmp/omarchy-provision -xf -"

echo "==> Running Omarchy provisioner remotely..."
ssh "${SSH_OPTS[@]}" "${SSH_USER}@${SSH_HOST}" \
  "VM_SUDO_PASSWORD='${VM_SUDO_PASSWORD:-}' ONLY_MODULES='${ONLY_MODULES}' bash /tmp/omarchy-provision/provision/provision.sh && rm -rf /tmp/omarchy-provision"
