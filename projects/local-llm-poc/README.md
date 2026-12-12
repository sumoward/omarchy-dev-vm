# Local LLM PoC (Python + Ollama)

A starter Python proof-of-concept demonstrating streaming chat and local Retrieval-Augmented Generation (RAG) against your Omarchy VM's local Ollama models (`qwen2.5-coder:3b` + `all-minilm`) using the standard `openai` Python SDK.

## Quick Start

```bash
cd ~/projects/local-llm-poc

# Single streaming prompt
uv run llm-poc ask "Write a Python dataclass for a Book with a JSON serializer"

# Interactive multi-turn chat
uv run llm-poc chat

# Local RAG Q&A over ./docs
uv run llm-poc rag "What is the default terminal and what local models are installed?"

# Run tests and lint
just test
just lint
```

## Open in IDE
- **PyCharm:** `pycharm ~/projects/local-llm-poc` (select `.venv/bin/python` as the interpreter)
- **Zed:** `zeditor ~/projects/local-llm-poc`
