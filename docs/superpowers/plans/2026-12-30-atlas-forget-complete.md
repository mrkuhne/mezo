# Atlas memória: finish the forgetting (`mezo-r36n9.485.24`)

Owner, 2026-12-30: „Kezdd el", on the option „az elfelejtett dolog a régi válaszokból sem jön elő, és ha kifejezetten
kéred, Atlas újra megjegyzi … élesben csak az engedélyeddel kapcsol be". Switch `mezo.companion.atlas.forget-complete`
(`MEZO_ATLAS_FORGET_COMPLETE`, default off, needs `forget-v2`). Off = today's behaviour, no new read, call or write.

## What was still open (seven findings of 2026-12-19)

| # | Finding | Today | Here |
|---|---|---|---|
| 1 | an earlier answer that restates the fact, and a message that only reinforced it, stay recallable | open | A |
| 2 | „jegyezd meg" of a forgotten thing is confirmed but refused; a correction hides its message | correction fixed by 4.5 | B |
| 3 | a restatement restricts its turn less than a near hit | open | C |
| 4 | `forgetRelearned` ran after commit | fixed (`.47`) | – |
| 5 | a propagation that fails midway cannot be resumed | open | D |
| 6 | the legacy row of a hidden summary stays | fixed (5.2b/5.3) | – |
| 7 | undoing a person fact on the people page leaves its source message | open | E |

## Design

- **A. The sweep** (`RestatingTurns`, a propagation step after the veto vectors). Up to 500 of the owner's visible
  turns, closest to the forgotten text by their stored memory vector first (a turn without one goes first). Each message
  and answer is cut into sentences and clauses; a piece that contains the forgotten text, or reaches the veto similarity,
  marks the turn. A piece closer to a living fact than to the forgotten text is that fact's sentence and does not count.
  A marked turn is forgotten like a source turn (`extraction_blocked`, mentions). No link from reinforcements to messages:
  one rule covers both, for old turns too.
- **B. The lift.** A candidate inside the scope of „jegyezd meg" (verified quote) is never tombstoned: the vetoes it
  restates are removed in the write transaction and it goes on as a new fact. The person side likewise: the paraphrase
  guard does not drop it and an inactive row with the same text becomes active again.
- **C.** A forgotten restatement outside such a request blinds the turn's auto-learning, like a near hit.
- **D.** Summaries are hidden before any turn is blocked, so a replay finds what is left. What is owed = every hidden day
  or rung without a living one, whoever hid it. A rung's hidden row stays until its successor is written. A failed
  rewrite fails the job (retried); the nightly run also pays what is owed (bounded).
- **E.** The undo on the people page also blocks the message the fact came from, cleans the bell and marks the day stale.
  Its text is refused word for word only, with no paraphrase vector: an undo often means „this is wrong", and the person
  guard has no „ask him", so a vector would silently drop the correction that follows.

## Kész, ha…

- [ ] a failing test first for each of 1, 2, 3, 5, 7; green with the switch on; switch off keeps today's behaviour (test)
- [ ] the piece threshold is checked on real vectors with invented sentences, result in the baseline doc
- [ ] an eval row with the switch on is no worse than the same row without it
- [ ] focused ITs, `ArchitectureTest`, full backend suite, codemap, `lint-docs`, cheap gates
- [ ] independent review, Critical and Important fixed
- [ ] docs: `companion.md`, rollout, baseline, progress, decision log
- [ ] merged, deployed with the switch off, production version confirmed; owner asked for the switch-on
