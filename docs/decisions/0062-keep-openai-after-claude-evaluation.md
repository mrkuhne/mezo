# 0062 — Keep OpenAI as Boop's production generation provider

- **Status:** Superseded for production routing by [ADR 0063](0063-claude-credit.md) on 2026-12-16
- **Date:** 2026-12-16
- **Driver:** mezo-wx6vq

## Context

ADR 0061 added Claude as a centrally configurable server provider. The corrected evaluation
compared GPT-6 Luna and GPT-6.1 Terra with Claude Haiku, Sonnet and Opus 5.5 on 92 synthetic
Boop tasks per model, plus action-card and tool-routing probes. The blind judge used GPT-6.2 Sol.
The [research result](../superpowers/research/claude-compare/README.md) records the prices,
per-feature quality, errors, latency and limitations. The first Claude sweep was invalid because
Spring AI returned a thinking generation before the visible answer; the corrected run followed
an adapter fix and a targeted live verification.

## Decision

Keep `MEZO_COMPANION_LLM_PROVIDER=openai` in production. Deploy the Claude adapter, price ledger
and encrypted credential so a later server-side experiment or rollback is possible, but do not
route user generation through Claude now. Keep OpenAI `text-embedding-3-small` for the separate
embedding path and Gemini for audio transcription. Do not expose a provider choice in the iPhone
app.

## Consequences

The current user experience and per-user cost fuse continue on the measured OpenAI models.
Claude's extra personal-fact mentions in deep chat are insufficient to offset its lower blind
factual-grounding and instruction scores, extra wrong-domain tool calls, and higher measured
cost per usable task. The synthetic and small-sample evidence cannot rule out a future
Claude advantage for a narrower task. A later change must measure that task, review real-user
data handling and use the same central configuration rather than a phone release.

## Alternatives considered

- Switch all generation to Claude: rejected on the corrected Boop comparison.
- Route cheap fact merging or action cards to Haiku: those deterministic results matched Luna
  while costing more; the tool probe did not show a compensating reliability gain.
- Switch only long background tasks: the four-case weekly/profile/hypothesis samples and the
  current GPT-6.2 Sol hypothesis route do not support that change.
