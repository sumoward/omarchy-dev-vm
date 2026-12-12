"""OpenAI-compatible client wrapper for local Ollama inference and embeddings."""

from __future__ import annotations

import math
import os
from collections.abc import Iterator
from dataclasses import dataclass

from openai import OpenAI


@dataclass(frozen=True)
class LLMConfig:
    """Configuration for connecting to a local Ollama server."""

    base_url: str = os.getenv("OLLAMA_BASE_URL", "http://127.0.0.1:11434/v1")
    api_key: str = os.getenv("OLLAMA_API_KEY", "ollama")
    chat_model: str = os.getenv("CHAT_MODEL", "qwen2.5-coder:3b")
    embed_model: str = os.getenv("EMBED_MODEL", "all-minilm")


class LocalLLMClient:
    """Thin wrapper around the OpenAI SDK pointed at Ollama."""

    def __init__(self, config: LLMConfig | None = None) -> None:
        self.config = config or LLMConfig()
        self._client = OpenAI(base_url=self.config.base_url, api_key=self.config.api_key)

    def chat(
        self,
        messages: list[dict[str, str]],
        *,
        temperature: float = 0.2,
        max_tokens: int | None = None,
    ) -> str:
        """Run a non-streaming chat completion."""
        response = self._client.chat.completions.create(
            model=self.config.chat_model,
            messages=messages,  # type: ignore[arg-type]
            temperature=temperature,
            max_tokens=max_tokens,
        )
        return response.choices[0].message.content or ""

    def stream_chat(
        self,
        messages: list[dict[str, str]],
        *,
        temperature: float = 0.2,
        max_tokens: int | None = None,
    ) -> Iterator[str]:
        """Yield streamed content tokens from the local chat model."""
        stream = self._client.chat.completions.create(
            model=self.config.chat_model,
            messages=messages,  # type: ignore[arg-type]
            temperature=temperature,
            max_tokens=max_tokens,
            stream=True,
        )
        for chunk in stream:
            delta = chunk.choices[0].delta.content if chunk.choices else None
            if delta:
                yield delta

    def embed(self, text: str) -> list[float]:
        """Generate an embedding vector for a single string."""
        return self.embed_batch([text])[0]

    def embed_batch(self, texts: list[str]) -> list[list[float]]:
        """Generate embedding vectors for multiple strings in one request."""
        if not texts:
            return []
        response = self._client.embeddings.create(
            model=self.config.embed_model,
            input=texts,
        )
        return [list(item.embedding) for item in response.data]


def cosine_similarity(vec_a: list[float], vec_b: list[float]) -> float:
    """Compute cosine similarity between two equal-length vectors."""
    if len(vec_a) != len(vec_b) or not vec_a:
        raise ValueError("Vectors must be non-empty and have identical lengths.")
    dot = sum(a * b for a, b in zip(vec_a, vec_b, strict=True))
    norm_a = math.sqrt(sum(a * a for a in vec_a))
    norm_b = math.sqrt(sum(b * b for b in vec_b))
    if norm_a == 0.0 or norm_b == 0.0:
        return 0.0
    return dot / (norm_a * norm_b)
