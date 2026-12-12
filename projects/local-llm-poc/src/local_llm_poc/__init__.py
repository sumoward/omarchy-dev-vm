"""Local LLM proof-of-concept using Ollama's OpenAI-compatible API."""

from local_llm_poc.client import LLMConfig, LocalLLMClient
from local_llm_poc.rag import Chunk, LocalRAG, SearchResult

__all__ = ["Chunk", "LLMConfig", "LocalLLMClient", "LocalRAG", "SearchResult"]
