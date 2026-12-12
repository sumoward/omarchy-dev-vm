#!/usr/bin/env bash
# 01: VirtualBox display, VMSVGA software rendering, Guest Additions, idle & 1x scale.
set -euo pipefail

is_vbox=false
if grep -qiE 'VirtualBox|innotek' /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor 2>/dev/null \
  || [[ "${FORCE_VIRTUALBOX_FIXES:-false}" == "true" ]]; then
  is_vbox=true
fi

if [[ "$is_vbox" != "true" ]]; then
  echo "Not running inside VirtualBox (set FORCE_VIRTUALBOX_FIXES=true to override). Skipping."
  exit 0
fi

echo "VirtualBox guest detected — applying VMSVGA display and Guest Additions setup..."

# 1. Software OpenGL rendering so greetd/Hyprland/Quickshell never hit VMSVGA 3D black screens
run_sudo bash -c '
  grep -q "^LIBGL_ALWAYS_SOFTWARE=1$" /etc/environment 2>/dev/null || echo "LIBGL_ALWAYS_SOFTWARE=1" >> /etc/environment
  mkdir -p /etc/systemd/system/greetd.service.d
  cat <<EOF > /etc/systemd/system/greetd.service.d/99-software-render.conf
[Service]
Environment=LIBGL_ALWAYS_SOFTWARE=1
EOF
'

mkdir -p "$HOME/.config/uwsm"
grep -q 'LIBGL_ALWAYS_SOFTWARE=1' "$HOME/.config/uwsm/env" 2>/dev/null \
  || echo 'export LIBGL_ALWAYS_SOFTWARE=1' >> "$HOME/.config/uwsm/env"

# 2. VirtualBox Guest Additions (clipboard sharing & guest display resize)
run_sudo pacman -Sy --needed --noconfirm virtualbox-guest-utils
run_sudo systemctl enable --now vboxservice.service
run_sudo systemctl daemon-reload

# Restart greetd only if it failed on first boot
if ! systemctl is-active --quiet greetd.service; then
  run_sudo systemctl reset-failed greetd.service || true
  run_sudo systemctl restart greetd.service
fi

# 3. Disable Omarchy idle DPMS screen-blanking inside VM if requested
if [[ "${DISABLE_VM_IDLE:-true}" == "true" ]] && command -v omarchy >/dev/null 2>&1; then
  omarchy plugin disable omarchy.idle || true
fi

# 4. Set clean display scale on Virtual-1 so top bar and widgets never overlap
SCALE="${VM_DISPLAY_SCALE:-1}"
MONITORS_LUA="$HOME/.config/hypr/monitors.lua"
if [[ -f "$MONITORS_LUA" ]] && ! grep -q 'output = "Virtual-1"' "$MONITORS_LUA"; then
  cat >> "$MONITORS_LUA" <<EOF

-- VirtualBox display: use ${SCALE}x scale so top bar and windows have full room
hl.monitor({ output = "Virtual-1", mode = "preferred", position = "auto", scale = ${SCALE} })
hl.env("GDK_SCALE", "${SCALE}")
EOF
fi

if [[ -n "${XDG_RUNTIME_DIR:-}" || -d "/run/user/$(id -u)/hypr" ]]; then
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  export HYPRLAND_INSTANCE_SIGNATURE="${HYPRLAND_INSTANCE_SIGNATURE:-$(ls "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1 || true)}"
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null 2>&1 || true
  fi
fi
