set dotenv-load := true

# List available recipes
default:
    @just --list

# --- Full Omarchy Desktop VM (VirtualBox + Dockerized Provisioner) ---

# Create and configure the Omarchy VirtualBox VM (Linux/macOS; on Windows use vm/windows/create-vm.ps1)
vm-create:
    bash vm/unix/create-vm.sh

# Provision the running Omarchy VM over SSH using the Dockerized provisioner
vm-provision modules="":
    ONLY_MODULES="{{modules}}" docker compose --profile provision run --rm provision

# Provision the running Omarchy VM directly over SSH (without Docker on the host)
vm-provision-ssh host="omarchy" modules="":
    tar -cf - config provision projects | ssh {{host}} "rm -rf /tmp/omarchy-provision && mkdir -p /tmp/omarchy-provision && tar -C /tmp/omarchy-provision -xf - && ONLY_MODULES='{{modules}}' bash /tmp/omarchy-provision/provision/provision.sh && rm -rf /tmp/omarchy-provision"

# --- Standalone Docker Compose Dev Stack (no VM required) ---

# Start Ollama sidecar and pull configured local models
stack-up:
    docker compose up -d ollama
    docker compose run --rm ollama-init

# Open an interactive shell in the standalone Arch dev container
stack-shell:
    docker compose run --rm dev

# Run the Python local-LLM PoC unit tests inside the standalone dev container
stack-test:
    docker compose run --rm dev bash -lc "uv sync --all-groups && uv run ruff check . && uv run pytest -v"

# Shut down the standalone Docker Compose stack
stack-down:
    docker compose down

# --- Local Validation ---

# Validate docker-compose.yml and shell syntax
validate:
    docker compose --profile provision --profile qemu config --quiet
    bash -n vm/unix/create-vm.sh provision/entrypoint.sh provision/provision.sh provision/modules/*.sh container/ollama-init.sh
