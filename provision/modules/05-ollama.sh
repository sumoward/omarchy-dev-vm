#!/usr/bin/env bash
# 05: Install & tune Ollama (single transfer stream for VirtualBox NAT reliability)
# and pull declarative models from config/ollama-models.txt.
set -euo pipefail

if [[ "${INSTALL_OLLAMA:-true}" != "true" ]]; then
  echo "INSTALL_OLLAMA is false. Skipping."
  exit 0
fi

run_sudo pacman -S --needed --noconfirm ollama

# Avoid TCP resets on VirtualBox NAT by keeping model transfer streams to 1
run_sudo bash -c '
  mkdir -p /etc/systemd/system/ollama.service.d
  cat <<EOF > /etc/systemd/system/ollama.service.d/override.conf
[Service]
Environment="OLLAMA_MAX_TRANSFER_STREAMS=1"
EOF
  systemctl daemon-reload
  systemctl enable --now ollama.service
'

for _ in $(seq 1 20); do
  if curl -sf http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

while IFS= read -r model; do
  [[ -z "$model" || "$model" =~ ^[[:space:]]*# ]] && continue
  echo "==> Pulling Ollama model: $model"
  ollama pull "$model"
done < "$REPO_ROOT/config/ollama-models.txt"

ollama list
