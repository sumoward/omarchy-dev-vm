# Python Workflow in Omarchy

- **Runtime Management:** `mise` manages global runtimes (Python 3.15, Node, Go), while `uv` manages fast per-project virtual environments and lockfiles.
- **Code Quality:** Use `ruff check` for linting, `ruff format` for formatting, and `pytest` for unit tests.
- **Task Runner:** Use `just` (`just test`, `just lint`, `just chat`, `just rag "..."`) to run repeatable project commands.
