---
title: Embedding provider for Boop after adding Claude
type: query
updated: 2026-12-16
tags: [ai, backend, tooling]
related: [../../features/companion.md, ../comparisons/claude-openai-boop-2026-12.md]
sources: [raw/articles/2026-12-15-anthropic-embeddings.md, raw/articles/2026-12-15-voyage-pricing.md, raw/articles/2026-12-15-openai-embedding-small.md]
confidence: high
---

# Embedding provider for Boop after adding Claude

Anthropic's Claude API has **no first-party embedding model**. Its documentation points to
Voyage AI as one external option. Voyage `voyage-4-lite` supports 768 dimensions and lists
$0.02 per million tokens after a 200-million-token free allocation. OpenAI's current
`text-embedding-3-small` also lists $0.02 per million tokens, and Boop already uses it with
768 dimensions in production.

Changing embedding models is more than changing a key: old vectors and new vectors cannot be
compared reliably. Boop versions its canonical vectors and has a re-embedding path, but the
change still needs a retrieval-quality test on Hungarian personal-history questions, then a
backfill and a controlled serving switch. A Voyage account and separate secret would also be
needed. The [Claude generation comparison](../comparisons/claude-openai-boop-2026-12.md) therefore
keeps the existing OpenAI embedding path and measures generation separately. The existing
embedding spend is negligible relative to generation, so switching it offers little immediate
benefit for the owner's remaining OpenAI balance.

A read-only aggregate of Boop's production call ledger on 2026-12-15 found 190 successful
`text-embedding-3-small` calls in the preceding 14 days, with an estimated total of **$0.000597**.
This is the app's recorded estimate, not the OpenAI invoice, and it does not project future
growth. The owner's limited API balance is therefore exposed mainly to generation, not embeddings.

Sources: [Anthropic embedding guide](../raw/articles/2026-12-15-anthropic-embeddings.md),
[Voyage pricing](../raw/articles/2026-12-15-voyage-pricing.md),
[OpenAI embedding model](../raw/articles/2026-12-15-openai-embedding-small.md).
