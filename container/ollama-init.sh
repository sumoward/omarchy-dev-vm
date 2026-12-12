#!/usr/bin/env sh
# Pulls declarative Ollama models into the Dockerized Ollama service.
set -eu

OLLAMA_HOST="${OLLAMA_HOST:-http://ollama:11434}"
MODELS_FILE="${MODELS_FILE:-/config/ollama-models.txt}"

echo "Waiting for Ollama API at ${OLLAMA_HOST}..."
i=0
while [ "$i" -lt 60 ]; do
  if ollama list >/dev/null 2>&1; then
    break
  fi
  i=$((i + 1))
  sleep 2
done

while IFS= read -r model || [ -n "$model" ]; do
  case "$model" in
    ""|"#"*) continue ;;
  esac
  echo "==> Pulling model into Docker Ollama: $model"
  ollama pull "$model"
done < "$MODELS_FILE"

ollama list
