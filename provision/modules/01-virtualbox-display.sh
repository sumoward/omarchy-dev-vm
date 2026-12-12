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

# 5. Force software cursor rendering in Hyprland so desktop mouse stays visible on VMSVGA
INPUT_LUA="$HOME/.config/hypr/input.lua"
if [[ -f "$INPUT_LUA" ]] && ! grep -q 'no_hardware_cursors' "$INPUT_LUA"; then
  cat >> "$INPUT_LUA" <<'EOF'

-- VirtualBox mouse & cursor fix: software cursor avoids invisible/offset pointer on VMSVGA
hl.config({
  cursor = {
    no_hardware_cursors = 1,
  },
  input = {
    follow_mouse = 1,
    accel_profile = "flat",
    sensitivity = 0,
  },
})
EOF
fi

# 6. Prevent Intel HDA power-save pops/dropouts and set clean output volume
run_sudo bash -c '
  cat <<EOF > /etc/modprobe.d/snd-hda-intel.conf
options snd-hda-intel power_save=0 power_save_controller=N
EOF
  if [[ -w /sys/module/snd_hda_intel/parameters/power_save ]]; then
    echo 0 > /sys/module/snd_hda_intel/parameters/power_save
  fi
'
amixer -c 0 sset 'Auto-Mute Mode' Disabled >/dev/null 2>&1 || true
if command -v wpctl >/dev/null 2>&1; then
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
  wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
  wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.70 >/dev/null 2>&1 || true
fi

if [[ -n "${XDG_RUNTIME_DIR:-}" || -d "/run/user/$(id -u)/hypr" ]]; then
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  export HYPRLAND_INSTANCE_SIGNATURE="${HYPRLAND_INSTANCE_SIGNATURE:-$(ls "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -n 1 || true)}"
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null 2>&1 || true
  fi
fi
