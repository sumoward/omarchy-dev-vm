#!/usr/bin/env bash
# 07: Sync starter projects (e.g. local-llm-poc) into ~/projects and sync Python deps with uv.
set -euo pipefail

SRC_POC="$REPO_ROOT/projects/local-llm-poc"
DST_POC="$HOME/projects/local-llm-poc"

if [[ -d "$SRC_POC" ]]; then
  mkdir -p "$DST_POC"
  if command -v rsync >/dev/null 2>&1; then
    rsync -a --exclude='.venv' --exclude='.git' --exclude='__pycache__' "$SRC_POC/" "$DST_POC/"
  else
    cp -a "$SRC_POC/." "$DST_POC/"
  fi

  if [[ ! -d "$DST_POC/.git" ]]; then
    git -C "$DST_POC" init -q
  fi

  if command -v uv >/dev/null 2>&1; then
    (cd "$DST_POC" && uv sync --all-groups)
  fi
fi
