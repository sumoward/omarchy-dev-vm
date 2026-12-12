"""Unit tests for chunking, cosine similarity, and LocalRAG retrieval."""

from __future__ import annotations

from pathlib import Path

import pytest

from local_llm_poc.client import cosine_similarity
from local_llm_poc.rag import LocalRAG, chunk_text


class FakeLLM:
    """Deterministic fake backend for fast offline unit tests."""

    def __init__(self) -> None:
        self.last_messages: list[dict[str, str]] = []

    def embed(self, text: str) -> list[float]:
        lower = text.lower()
        return [
            1.0 if "ghostty" in lower or "terminal" in lower else 0.0,
            1.0 if "pytest" in lower or "ruff" in lower else 0.0,
            0.1,
        ]

    def embed_batch(self, texts: list[str]) -> list[list[float]]:
        return [self.embed(t) for t in texts]

    def chat(
        self,
        messages: list[dict[str, str]],
        *,
        temperature: float = 0.2,
        max_tokens: int | None = None,
    ) -> str:
        self.last_messages = messages
        return "Ghostty is the default terminal (omarchy-setup.md)."


def test_cosine_similarity_identical_and_orthogonal() -> None:
    assert cosine_similarity([1.0, 0.0], [1.0, 0.0]) == pytest.approx(1.0)
    assert cosine_similarity([1.0, 0.0], [0.0, 1.0]) == pytest.approx(0.0)


def test_chunk_text_splits_long_document() -> None:
    text = ("Alpha paragraph about Python tooling.\n\n" * 30).strip()
    chunks = chunk_text(text, max_chars=200, overlap=20)
    assert len(chunks) > 1
    assert all(len(c) <= 200 for c in chunks)


def test_rag_indexes_and_retrieves_relevant_source(tmp_path: Path) -> None:
    (tmp_path / "terminals.md").write_text("Ghostty is the default terminal.", encoding="utf-8")
    (tmp_path / "testing.md").write_text("Use pytest and ruff for Python.", encoding="utf-8")

    fake = FakeLLM()
    rag = LocalRAG(fake)
    assert rag.index_directory(tmp_path) == 2

    reply, hits = rag.answer("What is the default terminal?", top_k=1)
    assert "Ghostty" in reply
    assert len(hits) == 1
    assert hits[0].chunk.source == "terminals.md"
    assert "terminals.md" in fake.last_messages[1]["content"]
