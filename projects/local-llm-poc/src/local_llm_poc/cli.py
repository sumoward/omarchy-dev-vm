"""Command-line interface for the local LLM PoC (ask, chat, rag)."""

from __future__ import annotations

import argparse
from pathlib import Path

from rich.console import Console
from rich.markdown import Markdown
from rich.panel import Panel
from rich.table import Table

from local_llm_poc.client import LLMConfig, LocalLLMClient
from local_llm_poc.rag import LocalRAG

console = Console()


def cmd_ask(client: LocalLLMClient, prompt: str) -> None:
    """Send a single streaming prompt to the local LLM."""
    console.print(f"[dim]Model: {client.config.chat_model} @ {client.config.base_url}[/dim]\n")
    for token in client.stream_chat([{"role": "user", "content": prompt}]):
        console.print(token, end="", markup=False, highlight=False)
    console.print()


def cmd_chat(client: LocalLLMClient) -> None:
    """Run an interactive multi-turn streaming chat session."""
    console.print(
        Panel(
            f"Connected to [bold]{client.config.chat_model}[/bold] via Ollama.\n"
            "Type [bold]exit[/bold] or press Ctrl+C to quit.",
            title="Local LLM Chat PoC",
            border_style="green",
        )
    )
    history: list[dict[str, str]] = [
        {"role": "system", "content": "You are a helpful, concise Python & Linux coding assistant."}
    ]
    while True:
        try:
            user_input = console.input("\n[bold cyan]You>[/bold cyan] ").strip()
        except (EOFError, KeyboardInterrupt):
            console.print("\n[dim]Bye![/dim]")
            break
        if not user_input or user_input.lower() in {"exit", "quit"}:
            break

        history.append({"role": "user", "content": user_input})
        console.print("[bold green]LLM>[/bold green] ", end="")
        chunks: list[str] = []
        for token in client.stream_chat(history):
            chunks.append(token)
            console.print(token, end="", markup=False, highlight=False)
        console.print()
        history.append({"role": "assistant", "content": "".join(chunks)})


def cmd_rag(client: LocalLLMClient, question: str, docs_dir: Path, top_k: int) -> None:
    """Index local docs and answer a grounded question."""
    rag = LocalRAG(client)
    with console.status(f"Indexing {docs_dir} with {client.config.embed_model}..."):
        count = rag.index_directory(docs_dir)
    if count == 0:
        console.print(f"[yellow]No .md or .txt files found in {docs_dir}[/yellow]")
        return

    with console.status(f"Answering with {client.config.chat_model}..."):
        reply, hits = rag.answer(question, top_k=top_k)

    table = Table(title=f"Retrieved Context ({count} chunks indexed)", show_lines=False)
    table.add_column("Source", style="cyan")
    table.add_column("Score", justify="right", style="magenta")
    table.add_column("Preview", overflow="fold")
    for hit in hits:
        preview = hit.chunk.text.replace("\n", " ")[:90] + "..."
        table.add_row(f"{hit.chunk.source}#{hit.chunk.index}", f"{hit.score:.3f}", preview)

    console.print(table)
    console.print(Panel(Markdown(reply), title="Answer", border_style="green"))


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="llm-poc",
        description="Local LLM chat & RAG PoC backed by Ollama.",
    )
    parser.add_argument("--model", help="Override chat model (default: CHAT_MODEL env var)")
    sub = parser.add_subparsers(dest="command", required=True)

    p_ask = sub.add_parser("ask", help="Run a single streaming prompt")
    p_ask.add_argument("prompt", help="Prompt to send to the local LLM")

    sub.add_parser("chat", help="Start an interactive multi-turn chat")

    p_rag = sub.add_parser("rag", help="Ask a question grounded in local docs/")
    p_rag.add_argument("question", help="Question to answer using local docs")
    p_rag.add_argument("--docs", type=Path, default=Path("docs"), help="Directory of .md/.txt docs")
    p_rag.add_argument("--top-k", type=int, default=3, help="Number of chunks to retrieve")
    return parser


def main() -> None:
    parser = build_parser()
    args = parser.parse_args()
    default_cfg = LLMConfig()
    config = LLMConfig(
        base_url=default_cfg.base_url,
        api_key=default_cfg.api_key,
        chat_model=args.model or default_cfg.chat_model,
        embed_model=default_cfg.embed_model,
    )
    client = LocalLLMClient(config)

    if args.command == "ask":
        cmd_ask(client, args.prompt)
    elif args.command == "chat":
        cmd_chat(client)
    elif args.command == "rag":
        cmd_rag(client, args.question, args.docs, args.top_k)


if __name__ == "__main__":
    main()
