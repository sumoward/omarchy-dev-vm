# omarchy-dev-vm

[![CI](https://github.com/sumoward/omarchy-dev-vm/actions/workflows/ci.yml/badge.svg)](https://github.com/sumoward/omarchy-dev-vm/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-1f7a4c.svg)](LICENSE)
[![Omarchy](https://img.shields.io/badge/Omarchy-4.6%20Quattro-2b6777.svg)](https://omarchy.org)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ed.svg)](docker-compose.yml)

A reproducible, code-defined setup for a full **Omarchy 4.6 (Quattro)** developer VM **plus** a standalone Docker Compose CLI/Ollama dev stack. Fixes all the usual VirtualBox + Hyprland paper cuts (VMSVGA black screens, invisible hardware cursor, DPMS blanking, scaling, Intel HDA audio pops) automatically and idempotently.

## Architecture

```mermaid
flowchart LR
    Host[Host Machine<br/>Windows / macOS / Linux]

    Host -->|Path 1: create-vm.ps1 / .sh| VBox[VirtualBox VM<br/>Omarchy 4.6 Quattro<br/>UEFI · TPM 2.0 · VMSVGA]
    Host -->|docker compose --profile provision| Prov[Dockerized SSH Provisioner<br/>01..07 idempotent modules]
    Prov -->|SSH 127.0.0.1:2222| VBox

    Host -->|Path 2: docker compose up| Dev[Arch Linux Dev Container<br/>Python · Node · Go · uv · ruff]
    Dev <--> Ollama[Ollama Sidecar<br/>qwen2.5-coder:3b · embeddings]

    Host -->|Path 3: --profile qemu| QEMU[Dockerized QEMU/KVM<br/>Browser VNC :8006 · SSH :2222]
    Prov -.->|SSH :2222| QEMU
```

## Which Path Should I Pick?

| Path | Best for | Host OS | Needs VM? |
| --- | --- | --- | --- |
| **Path 1 — VirtualBox Desktop VM** | Full Omarchy 4.6 Hyprland desktop + Ghostty/Zed/PyCharm + local Ollama + plugins | Windows, macOS, Linux | Yes (VirtualBox) |
| **Path 2 — Standalone Docker Stack** | Fast Arch CLI + Ollama + Python RAG starter without booting a desktop VM | Windows, macOS, Linux | No (Docker only) |
| **Path 3 — Dockerized QEMU/KVM** | Booting the official Omarchy ISO in a container with browser VNC (`:8006`) | Linux with `/dev/kvm` | In Docker |

Everything configured in this environment is declarative, idempotent, and version-controlled:

- **Full Omarchy Desktop VM (`vm/` + `provision/`):** VirtualBox VM creation (UEFI, TPM 2.0, VMSVGA, NAT SSH forwarding `127.0.0.1:2222 -> 22`) + a **Dockerized SSH provisioner** (`provision/Dockerfile`) that configures a fresh Omarchy install end-to-end—including all VirtualBox display/cursor/audio fixes, editors, runtimes, AI coding agents, Ollama local models, custom Omarchy shell plugins, and the starter Python PoC.
- **Standalone Docker Compose Dev Stack (`container/` + `docker-compose.yml`):** An Arch Linux dev container + Ollama sidecar container so you can spin up the same Python/Node/Go/AI/Ollama workflow purely in Docker without booting a VM.
- **Optional Linux/KVM QEMU Profile (`--profile qemu`):** Boots the official Omarchy ISO inside a Dockerized QEMU/KVM container with browser VNC (`http://localhost:8006`).

---

## What Gets Installed & Configured

| Layer | Included Tools & Settings |
| --- | --- |
| **VirtualBox & Display** | `LIBGL_ALWAYS_SOFTWARE=1` fix for VMSVGA (`greetd`, `uwsm`, `/etc/environment`), Hyprland software cursor (`no_hardware_cursors = 1`), Intel HDA `power_save=0` audio fix, `virtualbox-guest-utils`, `omarchy.idle` disabled (prevents DPMS blank screens), `Virtual-1` set to `1x` scale in `~/.config/hypr/monitors.lua` |
| **Terminal & Editors** | **Ghostty** (default `Super + Return`, Foot fallback), **PyCharm Community**, **Zed** + **`omazed`** (live Omarchy theme sync) + **`vulkan-swrast`** (CPU Vulkan inside VMs) |
| **Runtimes & Python** | `mise` (**Python**, **Node.js**, **Go**), **Rust** (`rustup` + `clang`), **`uv`**, `npm`/`bun`, `ruff`, `pytest`, `ipython`, `pre-commit` |
| **CLI & Git Utilities** | `gh` (GitHub CLI), `git-delta` (side-by-side diffs), `lazydocker`, `just`, `direnv`, `xh`, `graft` *(alongside Omarchy built-ins: `lazygit`, `docker`, `nvim`, `tmux`, `rg`, `fd`, `fzf`, `bat`, `eza`, `zoxide`)* |
| **AI Agents** | **Claude Code** + **Claude Desktop**, **Google Antigravity** + **`agy` CLI** (configured as Omarchy's default OS agent via `omarchy-default-agent --select agy`), **Gemini CLI** |
| **Local LLM (Ollama)** | `ollama.service` (tuned with `OLLAMA_MAX_TRANSFER_STREAMS=1` for VirtualBox NAT), **`qwen2.5-coder:3b`**, **`all-minilm`**, and **`nomic-embed-text`** |
| **Omarchy Shell Plugins** | Declaratively managed in [`config/plugins.txt`](config/plugins.txt) — includes [`sumoward/omarchy-pomodoro`](https://github.com/sumoward/omarchy-pomodoro) (with CLI + Hyprland shortcuts) |
| **Starter Project** | [`projects/local-llm-poc`](projects/local-llm-poc) — Python streaming chat + local RAG PoC using `openai`, `rich`, `uv`, `pytest`, and `ruff` |

---

## Path 1: Replicate the Full Omarchy Desktop VM

### 1. Create the VirtualBox VM

**Windows (PowerShell):**
```powershell
# Install VirtualBox once if needed:
# winget install -e --id Oracle.VirtualBox

.\vm\windows\create-vm.ps1 -VmName Omarchy -RamMB 8192 -Cpus 4 -DiskMB 51200
```

**macOS / Linux:**
```bash
bash vm/unix/create-vm.sh
```

This downloads the latest official Omarchy x86_64 ISO, creates the VirtualBox VM (UEFI, TPM 2.0, VMSVGA, NAT port forward `127.0.0.1:2222 -> 22`), generates `~/.ssh/omarchy_ed25519`, and adds `Host omarchy` to `~/.ssh/config`.

### 2. Run the Omarchy Installer (~1 minute)
1. Open **Oracle VirtualBox** and start **Omarchy**.
2. Press **Enter** and complete the short interactive installer, then reboot into the installed disk.
3. On first boot in VirtualBox (before the software-rendering fix is applied), press **`Ctrl + Alt + F2`** to open TTY2, log in, and run the SSH bootstrap printed by:
   ```powershell
   .\vm\windows\ssh-bootstrap.ps1
   ```
4. Verify SSH from your host: `ssh omarchy`.

### 3. Provision Everything Inside the VM

Copy `.env.example` to `.env` (and set `VM_SSH_USER` / `VM_SSH_KEY_PATH` / optional `VM_SUDO_PASSWORD`), then run the **Dockerized provisioner**:

```bash
cp .env.example .env
docker compose --profile provision run --rm provision
```

Or run individual modules (e.g., just plugins or Ollama):
```bash
ONLY_MODULES="06-plugins" docker compose --profile provision run --rm provision
```

**No Docker on your host?** Run the exact same provisioner directly over SSH:
```bash
just vm-provision-ssh
```

> **One-time sign-ins inside Omarchy:** Run `omarchy agent account add agy` (or click the robot Agents icon in the top bar) to sign in to Antigravity, and `gh auth login` to connect GitHub CLI.

---

## Path 2: Standalone Docker Compose Dev Stack (No VM Needed)

If you just want the Arch Linux CLI dev environment, Ollama local LLM, and Python `local-llm-poc` purely in Docker:

```bash
# Start Ollama and pull qwen2.5-coder:3b + all-minilm + nomic-embed-text
docker compose up -d ollama
docker compose run --rm ollama-init

# Open a shell inside the Arch dev container (mounted at /workspace/projects/local-llm-poc)
docker compose run --rm dev

# Inside the container:
uv sync --all-groups
just test
just ask "Write a Python dataclass with JSON serialization"
just rag "What is the default terminal and which local models are installed?"
```

---

## Path 3: Optional Dockerized QEMU/KVM Runner (Linux Hosts)

On a Linux host with `/dev/kvm`, you can boot the official Omarchy ISO inside a Dockerized QEMU VM with browser VNC on `http://localhost:8006` and SSH on port `2222`:

```bash
docker compose --profile qemu up -d omarchy-qemu
```

Then provision it using the same `docker compose --profile provision run --rm provision` command.

---

## Customizing Your Setup

- **Add/remove packages:** Edit [`config/packages.txt`](config/packages.txt)
- **Add/remove Omarchy plugins:** Edit [`config/plugins.txt`](config/plugins.txt)
- **Add/remove Ollama models:** Edit [`config/ollama-models.txt`](config/ollama-models.txt)
- **Change default agent/terminal/scale:** Edit [`config/omarchy.env`](config/omarchy.env)

Re-run the provisioner anytime—every module is designed to be idempotent.

---

## VirtualBox + Hyprland Fixes Included Automatically

<details>
<summary>See the VirtualBox paper cuts solved by <code>01-virtualbox-display.sh</code> and <code>05-ollama.sh</code></summary>

- **Black screen on boot (VMSVGA + greetd/Hyprland):** Sets `LIBGL_ALWAYS_SOFTWARE=1` in `/etc/environment`, `greetd.service.d`, and `~/.config/uwsm/env`.
- **Invisible or offset mouse pointer:** Forces software cursor rendering (`no_hardware_cursors = 1`) with flat acceleration in `~/.config/hypr/input.lua`.
- **Top bar / widget overlap:** Pins `Virtual-1` to `1x` scale in `~/.config/hypr/monitors.lua` (`VM_DISPLAY_SCALE`).
- **Random VM screen blanking:** Disables `omarchy.idle` DPMS blanking inside VirtualBox guests.
- **Audio pops / muted sink:** Disables `snd-hda-intel` power-save (`power_save=0`) and unmutes PipeWire default sink.
- **Ollama pulls stalling over VirtualBox NAT:** Configures `OLLAMA_MAX_TRANSFER_STREAMS=1` on `ollama.service`.

</details>

## Documentation

- [Project wiki](https://github.com/sumoward/omarchy-dev-vm/wiki)
- [Contributing](CONTRIBUTING.md)
- [Security policy](SECURITY.md)
- [Code of Conduct](CODE_OF_CONDUCT.md)

## License

MIT — see [LICENSE](LICENSE).
