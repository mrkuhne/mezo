# 0065 — One common source for every AI feature

Accepted 2026-12-30 · mezo-r36n9.585 · spec [`2026-12-29-atlas-egy-forras-design.md`](../superpowers/specs/2026-12-29-atlas-egy-forras-design.md)

## Context

About 80 AI calls each gathered the owner's day by themselves. A new kind of log reached the features its author thought
of, a late log reached almost none of the texts already written, and the features that look for connections did not know
what another one had already found or rejected. Patching the lists would have to be repeated with every new feature.

## Decision

`feature/lifelog` is the only way logged facts reach a model.

- A domain **offers** its facts once (`FactReader`, `StandingReader`). An AI feature states only what it **leaves out and
  why** (`ContextProfile`); everything else reaches it without further work.
- Database triggers write **which day changed** into `fact_change`. Engines and texts follow that one signal, not the events
  of the application code, so a write path cannot forget it.
- Every AI call is an `AiFeature` with a freshness rule. A page text is written again when the fingerprint of its facts
  changed, for 14 days, at most 20 a day; messages that were sent stay as they were.
- What a feature found goes on one findings shelf. Others may tell it; none may count it as evidence, and a forgotten,
  muted or rejected finding never appears.
- Tests, not agreements, keep it so: an unsorted table, a table without a signal, an unnamed AI call and a feature that
  reads another domain's rows each fail the build. An exception needs a name and a written reason.

## Consequences

Prompts got longer: Ma's words from about 1 600 to 2 900 input tokens, a daily message from about 8 000 to 10 700. Load and
nutrition numbers moved once (every kind of workout counts, warm-up sets do not, the eaten amount counts instead of the
label's portion). A profile, not a second query, is the place to shorten a prompt.

Changing the shape of a text means raising its `form`, which rewrites the last 14 days once.

## Alternatives

**Application events for freshness** were rejected: they exist only where somebody remembered to publish them, which was the
original defect. **An event store** was rejected: the domain tables already hold the truth, and the signal is enough.
**Repairing the lists feature by feature** was rejected by the owner in favour of the common source.
