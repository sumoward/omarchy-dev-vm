"""Lightweight local RAG engine over Markdown/text files using Ollama embeddings."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Protocol

from local_llm_poc.client import cosine_similarity


class LLMBackend(Protocol):
    """Minimal protocol required by LocalRAG (easy to mock in unit tests)."""

    def embed(self, text: str) -> list[float]: ...

    def embed_batch(self, texts: list[str]) -> list[list[float]]: ...

    def chat(
        self,
        messages: list[dict[str, str]],
        *,
        temperature: float = 0.2,
        max_tokens: int | None = None,
    ) -> str: ...


@dataclass(frozen=True)
class Chunk:
    """A slice of text from a local document paired with its embedding."""

    source: str
    index: int
    text: str
    embedding: list[float]


@dataclass(frozen=True)
class SearchResult:
    """A retrieved chunk ranked by cosine similarity."""

    chunk: Chunk
    score: float


def chunk_text(text: str, *, max_chars: int = 600, overlap: int = 80) -> list[str]:
    """Split text into overlapping chunks, preferring paragraph boundaries."""
    cleaned = text.strip()
    if not cleaned:
        return []
    if len(cleaned) <= max_chars:
        return [cleaned]

    chunks: list[str] = []
    start = 0
    while start < len(cleaned):
        end = min(start + max_chars, len(cleaned))
        if end < len(cleaned):
            split_at = cleaned.rfind("\n\n", start, end)
            if split_at <= start:
                split_at = cleaned.rfind(" ", start, end)
            if split_at > start:
                end = split_at
        piece = cleaned[start:end].strip()
        if piece:
            chunks.append(piece)
        if end >= len(cleaned):
            break
        start = max(end - overlap, start + 1)
    return chunks


class LocalRAG:
    """In-memory vector store and RAG pipeline backed by a local Ollama model."""

    def __init__(self, llm: LLMBackend) -> None:
        self.llm = llm
        self.chunks: list[Chunk] = []

    def index_directory(self, directory: Path) -> int:
        """Index all .md and .txt files under a directory in a single batched call."""
        paths = sorted(
            p for p in directory.rglob("*") if p.is_file() and p.suffix in {".md", ".txt"}
        )
        pending: list[tuple[str, int, str]] = []
        for path in paths:
            content = path.read_text(encoding="utf-8")
            rel = str(path.relative_to(directory))
            for idx, piece in enumerate(chunk_text(content)):
                pending.append((rel, idx, piece))

        if not pending:
            return 0

        vectors = self.llm.embed_batch([piece for _, _, piece in pending])
        for (rel, idx, piece), vec in zip(pending, vectors, strict=True):
            self.chunks.append(Chunk(source=rel, index=idx, text=piece, embedding=vec))
        return len(pending)

    def search(self, query: str, *, top_k: int = 3) -> list[SearchResult]:
        """Return the top_k most relevant chunks for a query."""
        if not self.chunks:
            return []
        query_vec = self.llm.embed(query)
        scored = [
            SearchResult(chunk=chunk, score=cosine_similarity(query_vec, chunk.embedding))
            for chunk in self.chunks
        ]
        scored.sort(key=lambda r: r.score, reverse=True)
        return scored[:top_k]

    def answer(self, question: str, *, top_k: int = 3) -> tuple[str, list[SearchResult]]:
        """Retrieve relevant local context and generate a grounded answer."""
        hits = self.search(question, top_k=top_k)
        context = "\n\n".join(
            f"[Source: {h.chunk.source}#{h.chunk.index} | score={h.score:.2f}]\n{h.chunk.text}"
            for h in hits
        )
        messages = [
            {
                "role": "system",
                "content": (
                    "You are a concise developer assistant. Answer the question using ONLY "
                    "the provided local context. Cite source filenames when relevant. "
                    "If the context does not contain the answer, say so clearly."
                ),
            },
            {
                "role": "user",
                "content": f"Context:\n{context}\n\nQuestion: {question}",
            },
        ]
        reply = self.llm.chat(messages, temperature=0.1)
        return reply, hits
