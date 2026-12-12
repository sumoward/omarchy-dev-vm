#!/usr/bin/env bash
# 02: Install Ghostty (default terminal), PyCharm Community, and Zed + omazed + vulkan-swrast.
set -euo pipefail

pkgs=()

# Default terminal: Ghostty (with Foot kept as lightweight fallback)
if [[ "${DEFAULT_TERMINAL:-ghostty}" == "ghostty" ]]; then
  pkgs+=(ghostty)
fi

if [[ "${INSTALL_PYCHARM:-true}" == "true" ]]; then
  pkgs+=(pycharm-community-edition)
fi

if [[ "${INSTALL_ZED:-true}" == "true" ]]; then
  # Pre-install vulkan-swrast BEFORE zed so pacman does not pick nvidia-580xx-utils on VMs
  pkgs+=(vulkan-swrast zed omazed)
fi

if ((${#pkgs[@]} > 0)); then
  run_sudo pacman -S --needed --noconfirm "${pkgs[@]}"
fi

# Configure Ghostty with Omarchy defaults and set as default xdg-terminal-exec
if [[ "${DEFAULT_TERMINAL:-ghostty}" == "ghostty" ]]; then
  if [[ ! -e "$HOME/.config/ghostty" && -e "$OMARCHY_PATH/config/ghostty" ]]; then
    cp -Rpf "$OMARCHY_PATH/config/ghostty" "$HOME/.config/"
  fi
  cat > "$HOME/.config/xdg-terminals.list" <<'EOF'
# Terminal emulator preference order for xdg-terminal-exec
com.mitchellh.ghostty.desktop
foot.desktop
EOF
fi

# Sync Zed theme & font with active Omarchy theme
if [[ "${INSTALL_ZED:-true}" == "true" ]] && command -v omazed >/dev/null 2>&1; then
  omazed setup || true
fi
