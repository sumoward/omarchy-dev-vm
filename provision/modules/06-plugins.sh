#!/usr/bin/env bash
# 06: Install and enable declarative Omarchy shell plugins from config/plugins.txt.
set -euo pipefail

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
export HYPRLAND_INSTANCE_SIGNATURE="${HYPRLAND_INSTANCE_SIGNATURE:-$(ls "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1 || true)}"

mkdir -p "$HOME/projects"

while IFS= read -r repo_url; do
  [[ -z "$repo_url" || "$repo_url" =~ ^[[:space:]]*# ]] && continue
  repo_name="$(basename "$repo_url" .git)"
  checkout="$HOME/projects/$repo_name"

  echo "==> Syncing plugin repo: $repo_url -> $checkout"
  if [[ -d "$checkout/.git" ]]; then
    git -C "$checkout" pull --ff-only || true
  else
    git clone "$repo_url" "$checkout"
  fi

  if [[ -x "$checkout/install.sh" ]]; then
    echo "==> Running $repo_name/install.sh..."
    (cd "$checkout" && ./install.sh)
  elif [[ -f "$checkout/manifest.json" ]] && command -v omarchy >/dev/null 2>&1; then
    echo "==> Adding native plugin via omarchy plugin add..."
    omarchy plugin add "$checkout" --enable --yes
  else
    echo "Warning: $repo_name has neither install.sh nor manifest.json — skipping install."
  fi
done < "$REPO_ROOT/config/plugins.txt"
