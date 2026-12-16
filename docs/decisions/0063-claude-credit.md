# 0063 — Use Claude generation during the credit period

Accepted 2026-12-16 · mezo-7cmi2 · supersedes ADR 0062 for production routing.

## Context

The owner prioritizes drawing down Anthropic credit expiring December 30 over the steady-state price and quality ranking in the [comparison](../superpowers/research/claude-compare/README.md).

## Decision

Select Claude centrally in the backend Deployment. Use the existing Haiku and Sonnet tiers including feature overrides. Keep OpenAI embeddings, Gemini transcription and existing user spending limits.

## Consequences

Claude receives the context for generation and vision. Watch for tool overuse, unsupported claims and higher nominal spend. Review available credit before expiry. Routing persists until changed explicitly.

## Alternative

Returning to OpenAI requires changing the Deployment provider back to `openai`. No client update is needed.
