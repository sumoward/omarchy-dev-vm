#!/usr/bin/env bash
# 08: Install & enable Tailscale mesh VPN, Taildrop receiver, and the Omarchy bar plugin.
# Optionally runs non-interactive `tailscale up` if TAILSCALE_AUTHKEY is provided in the environment.
set -euo pipefail

if [[ "${INSTALL_TAILSCALE:-true}" != "true" ]]; then
  echo "INSTALL_TAILSCALE is false. Skipping."
  exit 0
fi

echo "==> Installing Tailscale..."
run_sudo pacman -S --needed --noconfirm tailscale

echo "==> Enabling tailscaled.service and setting operator to ${USER}..."
run_sudo systemctl enable --now tailscaled.service
run_sudo tailscale set --operator="${USER}" || true

echo "==> Enabling Taildrop receiver and Omarchy Tailscale bar widget..."
systemctl --user enable --now omarchy-tailscale-receive.service 2>/dev/null || true
omarchy plugin enable omarchy.tailscale 2>/dev/null || omarchy-plugin-enable omarchy.tailscale 2>/dev/null || true

if [[ -n "${TAILSCALE_AUTHKEY:-}" ]]; then
  echo "==> Connecting to Tailnet via TAILSCALE_AUTHKEY..."
  run_sudo tailscale up --authkey="${TAILSCALE_AUTHKEY}" --accept-routes
else
  echo "==> Tailscale installed. Run 'sudo tailscale up --accept-routes' (or Omarchy menu -> Install -> Service -> Tailscale) to sign in."
fi
