# 0064 — Reserve Opus for four synthesis tasks

Accepted 2026-12-16 · mezo-egxck · extends ADR 0063

## Context

The [synthetic comparison](../superpowers/research/claude-compare/README.md) favored Opus over Sonnet for weekly reviews, memoirs and profiles on four examples each. The owner also requested a trial for the final joint expert ruling. Its incremental cost and quality were unmeasured at the time of this decision.

## Decision

Use Opus 5.5 for those three features and both final council operations, including the path with evidence tools. The router checks the provider's feature/operation key before the feature key, after capability, budget and fast-mode checks. Keep other character work, predictions, challenges and weekly suggestions on Haiku. Sonnet handles deep chat, the feed and overnight hypotheses.

## Consequences

Review served models, cost and failures for character/integrate and character/integrate-complex separately. Removing both keys returns the final ruling to the character default. A blanket character override to Opus would also raise the cost of proposals and skepticism.

## Measured afterwards (2026-12-16)

The [council chair measurement](../superpowers/research/claude-compare/council-chair.md) replayed 16 real councils: Opus
and Sonnet agreed on 79 of 87 proposals, Opus cost twice as much ($0.120 against $0.061 a ruling) and was more consistent
in form. It also accepted three `RETIRE` proposals while explaining a downgrade (`mezo-wh7df`, fixed on 2026-12-17). Splitting the chair
between Sonnet and Opus was proposed and is not decided; this ADR stays in force.
