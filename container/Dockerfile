# Standalone headless Arch Linux developer container matching the Omarchy VM's CLI stack.
# Runs alongside the Ollama sidecar via `docker compose up -d ollama && docker compose run --rm dev`.
FROM archlinux:latest

ENV LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    UV_LINK_MODE=copy \
    PATH="/root/.local/share/mise/shims:/root/.cargo/bin:/root/.local/bin:/usr/local/bin:/usr/bin"

RUN pacman -Syu --noconfirm --needed \
    base-devel \
    bash-completion \
    bat \
    bun \
    clang \
    curl \
    direnv \
    eza \
    fd \
    fzf \
    gemini-cli \
    git \
    git-delta \
    github-cli \
    graft \
    ipython \
    jq \
    just \
    lazygit \
    mise \
    neovim \
    nodejs \
    npm \
    openssh \
    pre-commit \
    python \
    python-pytest \
    ripgrep \
    ruff \
    sqlite \
    tmux \
    uv \
    xh \
    zoxide \
  && pacman -Scc --noconfirm

# Global language runtimes via mise (matching config/mise.toml)
COPY config/mise.toml /root/.config/mise/config.toml
RUN mise trust /root/.config/mise/config.toml && mise install --yes

# Git delta & shell hooks
RUN git config --global core.pager delta \
  && git config --global interactive.diffFilter "delta --color-only" \
  && git config --global delta.navigate true \
  && git config --global delta.side-by-side true \
  && git config --global merge.conflictStyle zdiff3 \
  && printf '\n%s\n%s\n%s\n' \
       'eval "$(mise activate bash)"' \
       'eval "$(direnv hook bash)"' \
       'eval "$(zoxide init bash)"' \
     >> /root/.bashrc

WORKDIR /workspace
CMD ["bash", "-l"]
