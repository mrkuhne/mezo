---
title: Claude versus OpenAI for Boop (2026-12)
type: comparison
updated: 2026-12-17
tags: [ai, backend, tooling]
related: [../../features/companion.md, ../../decisions/0061-central-claude-provider-evaluation.md, companion-chat-model-rebaseline-2026-09.md]
sources: [raw/articles/2026-12-15-claude-api-pricing.md, raw/articles/2026-12-15-claude-models.md, raw/articles/2026-12-15-openai-api-pricing.md]
confidence: medium
---

# Claude versus OpenAI for Boop

## List prices and capabilities

USD per million input/output tokens at standard first-party API rates, captured 2026-12-15.
Prompt caching and long-context pricing make the effective bill different. Anthropic says its
newer tokenizer produces about 30% more tokens for the same text, depending on workload; thus
compare **measured dollars per Boop task**, not token rates alone.

| Model | Input | Output | Cache read | 5-minute cache write | Relevant role |
| --- | ---: | ---: | ---: | ---: | --- |
| GPT-6 Luna | $0.10 | $0.50 | $0.01 | $0.125 (30 min) | Current cheap tier |
| GPT-6.1 Terra | $1 | $5 | $0.05 | $1.25 (30 min) | Current smart tier |
| Claude Haiku 5.5, prompt ≤100k | $0.10 | $0.50 | $0.01 | $0.125 | Cheap candidate |
| Claude Haiku 5.5, prompt >100k | $0.50 | $2.50 | $0.05 | $0.625 | Large-context risk |
| Claude Sonnet 5.5 | $2 | $10 | $0.10 | $2.50 | Smart candidate |
| Claude Opus 5.5 | $4 | $20 | $0.20 | $5 | Quality ceiling candidate |

The OpenAI page lists higher rates for longer contexts; Boop's comparison logs the prompt size
and actual cost per request. Anthropic lists a 1M-token context and 128k maximum output for all
three candidates, with text and image input, multilingual output and tool use. None is used for
Boop's audio transcription; that path remains separate. These are provider capabilities, **not**
evidence that a model follows Boop's prompts correctly.

## Boop-specific measurement

The opt-in suite uses invented four-week user histories and current production prompt paths:
92 cases across nine AI functions per arm, 79 action-card cases per arm, and a separate 39-case
tool-selection probe. OpenAI Luna/Terra are the incumbent arms. Claude Haiku/Sonnet/Opus are
candidate arms. The feature suite logs real served
model, per-item errors, cached tokens, cost and latency; a blind answer judge scores factual
accuracy, rule following, usefulness and Hungarian expression. Deterministic checks score cards,
fact merging, energy estimates and required personal-context facts. Tool selection separately
counts correct hits, exact matches and critical wrong-domain calls.

Interpret these alongside repeatability across identical prompts, false personal or medical
claims, failure recovery, cache hit rate, first visible answer time and cost per **usable** task.
The current harness covers most of these; streaming first-token time and failure recovery need
separate targeted probes before a provider switch.

For a production choice, also check whether the model invents an action it did not actually
create (a "card is below" answer without a card), whether it respects account-specific tool
boundaries, and how often a provider timeout or rate limit forces a retry. The phone's perceived
wait and the per-user spending fuse matter more than raw tokens per second. A provider switch
also changes where personal health context is sent, so retention and contractual terms require
an operations review before any real user traffic moves.

The [corrected five-arm result](../../superpowers/research/claude-compare/) recommended keeping OpenAI as
Boop's production provider. The owner then chose Claude to use an expiring API credit
([ADR 0063](../../decisions/0063-claude-credit.md)), so **production runs Claude since 2026-12-16**.
The deep-chat facts scores are weaker evidence than they look, because the judge did not see the tool
results; the ranking holds without them (see the result page). The expert council's final ruling was measured
separately: [Sonnet versus Opus](../../superpowers/research/claude-compare/council-chair.md). Claude Haiku matched the cheap OpenAI model's 95% fact-merge check
and 70/79 action-card result, but cost more for both. In 52 blind text cases, the judge rated
all three Claude models lower on factual grounding, instructions and Hungarian expression than
the two OpenAI candidates. Claude Sonnet/Opus did include more requested personal facts in deep
chat, yet also made more unsupported claims. A tool-routing probe found many extra wrong-domain
calls with the larger Claude models. The small synthetic sets and 63.6% judge winner stability
limit certainty; [ADR 0061](../../decisions/0061-central-claude-provider-evaluation.md) records
the provider switch and rollback route.
Claude does not supply embeddings; the separate [embedding assessment](../queries/boop-embedding-provider-2026-12.md)
explains why this measurement retains Boop's existing OpenAI vector model.

## Sources

- [Anthropic pricing capture](../raw/articles/2026-12-15-claude-api-pricing.md)
- [Anthropic model overview capture](../raw/articles/2026-12-15-claude-models.md)
- [OpenAI pricing capture](../raw/articles/2026-12-15-openai-api-pricing.md)
