# 0061 — Central Claude provider with measured rollout

- **Status:** Accepted
- **Date:** 2026-12-15
- **Driver:** mezo-wx6vq

## Context

Boop's generation path currently uses OpenAI in production. The owner has Anthropic API credit and asked to evaluate Claude against the recently optimized OpenAI setup. The app already chooses models per feature on the server. A user facing provider picker would make quality, cost, and support harder to control while providing no necessary product capability.

## Decision

Add Claude as a server selected `CompanionLlm` provider. Keep OpenAI as the production default until synthetic, feature level and tool selection evaluations establish a safe feature routing choice. Keep audio transcription and embeddings on their existing dedicated providers. Log native Claude cache reads and writes so the cost ledger and per user limits use the right rates. Compare actual Boop prompts and synthetic accounts under an aggregate $50 experiment cap, with OpenAI as the incumbent.

## Consequences

One server configuration change can switch the central provider, without changing the iPhone app or user accounts. Anthropic needs a production secret before such a switch. Maintaining three chat adapters and their pricing rows adds work when model APIs or rates change. The evaluation must include tool calls, errors, Hungarian answer quality, factual grounding, latency and cost per usable result; list prices alone do not decide the rollout.

## Alternatives considered

- Expose a provider picker in Boop: declined because provider choice is an operations and quality decision for this product.
- Replace OpenAI immediately: declined because the recent model optimization has only a short production observation window and Claude's behavior on Boop prompts is not established yet.
