#!/usr/bin/env bash
# Master idempotent Omarchy VM provisioner.
# Runs directly on an Omarchy host or remotely via `docker compose --profile provision run --rm provision`.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
export PATH="/usr/share/omarchy/bin:$HOME/.local/state/omarchy/agent-accounts/bin:$HOME/.local/share/mise/shims:$HOME/.cargo/bin:$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/bin"

# Load declarative defaults
if [[ -f "$REPO_ROOT/config/omarchy.env" ]]; then
  # shellcheck disable=SC1091
  source "$REPO_ROOT/config/omarchy.env"
fi

# Helper for sudo (supports passwordless sudo or VM_SUDO_PASSWORD env var)
run_sudo() {
  if sudo -n true 2>/dev/null; then
    sudo "$@"
  elif [[ -n "${VM_SUDO_PASSWORD:-}" ]]; then
    printf '%s\n' "$VM_SUDO_PASSWORD" | sudo -S "$@"
  else
    sudo "$@"
  fi
}
export -f run_sudo

ONLY_MODULES="${ONLY_MODULES:-}"

for mod in "$SCRIPT_DIR"/modules/*.sh; do
  name="$(basename "$mod")"
  if [[ -n "$ONLY_MODULES" ]] && [[ ",$ONLY_MODULES," != *",$name,"* ]] && [[ ",$ONLY_MODULES," != *",${name%.sh},"* ]]; then
    echo "--- Skipping module: $name ---"
    continue
  fi
  echo ""
  echo "============================================================"
  echo "==> Running module: $name"
  echo "============================================================"
  bash "$mod"
done

echo ""
echo "==> Omarchy provisioning complete!"
