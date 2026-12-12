#!/usr/bin/env bash
# 03: Install declarative dev packages (packages.txt), mise runtimes (Python/Node/Go),
# Rust via rustup, and wire git-delta + direnv + cargo PATH.
set -euo pipefail

mapfile -t pkgs < <(grep -vE '^\s*(#|$)' "$REPO_ROOT/config/packages.txt")
if ((${#pkgs[@]} > 0)); then
  run_sudo pacman -S --needed --noconfirm "${pkgs[@]}"
fi

# Global runtimes via mise (Python, Node, Go)
if command -v mise >/dev/null 2>&1; then
  mise use --global python@latest node@latest go@latest
fi

# Rust via rustup
if [[ "${INSTALL_RUST:-true}" == "true" ]] && ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi

# Configure git-delta side-by-side diffs
if command -v delta >/dev/null 2>&1; then
  git config --global core.pager delta
  git config --global interactive.diffFilter "delta --color-only"
  git config --global delta.navigate true
  git config --global delta.side-by-side true
  git config --global merge.conflictStyle zdiff3
fi

# Shell hooks (idempotent)
touch "$HOME/.bashrc"
grep -q 'direnv hook bash' "$HOME/.bashrc" 2>/dev/null \
  || echo 'eval "$(direnv hook bash)"' >> "$HOME/.bashrc"
grep -q '\.cargo/env' "$HOME/.bashrc" 2>/dev/null \
  || echo '[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"' >> "$HOME/.bashrc"
