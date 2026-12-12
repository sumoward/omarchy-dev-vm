#!/usr/bin/env bash
# 04: Install Claude Code/Desktop, Antigravity/CLI, and Gemini CLI;
# wire Omarchy agent launchers & set Omarchy default OS agent (agy).
set -euo pipefail

run_sudo pacman -S --needed --noconfirm \
  claude-code \
  claude-desktop \
  antigravity \
  antigravity-cli \
  gemini-cli

for agent in claude agy; do
  if command -v omarchy-agent-account-dispatch >/dev/null 2>&1; then
    omarchy-agent-account-dispatch "$agent" || true
  fi
  if command -v omarchy-agent-integrate-herdr >/dev/null 2>&1; then
    omarchy-agent-integrate-herdr "$agent" || true
  fi
  if command -v omarchy-agent-launcher >/dev/null 2>&1; then
    omarchy-agent-launcher "$agent" || true
  fi
  if command -v omarchy-agent-instructions >/dev/null 2>&1; then
    omarchy-agent-instructions "$agent" >/dev/null 2>&1 || true
  fi
done

DEFAULT_AGENT="${DEFAULT_AGENT:-agy}"
if command -v omarchy-default-agent >/dev/null 2>&1; then
  omarchy-default-agent --select "$DEFAULT_AGENT"
  echo "Omarchy default OS agent set to: $(omarchy-default-agent)"
fi
