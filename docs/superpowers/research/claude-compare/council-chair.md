# Council chair: Sonnet versus Opus — 2026-12-16

The daily character council (Szakértők) ends with one call that accepts or rejects every proposal: the chair
(`character/integrate`, `character/integrate-complex`). [ADR 0064](../../../decisions/0064-claude-opus-synthesis.md)
moved it to Claude Opus on request, without a measurement. Codex then measured it in four steps
(`mezo-ntl60`, `mezo-t5tn7`, `mezo-2d83d`, `mezo-0wmg5`) but left the results only in its chat. This page recovers them
from that session's log (`mezo-r36n9.488`).

**Status:** production runs Opus on both chair paths. The recommendation below is **not decided** by the owner.

## Result

Both models reach the same verdict on nine proposals out of ten. Opus costs twice as much, is about 6 seconds slower
at the median, and is more consistent in what it fills in around the verdict. On the 14 councils that had finished
normally both accepted the same number of proposals (17 of 62).

**There is no ground truth here.** The numbers show agreement, form and repeatability, not which model is *right*.
Nobody scored the rulings by hand, and the original OpenAI verdicts were not compared either.

| 16 real councils, 87 proposals | Sonnet 5.5 | Opus 5.5 |
| --- | ---: | ---: |
| Cost, total / per council | $0.969 / $0.061 | $1.925 / $0.120 |
| Time, median / mean / slowest | 22.3 / 25.1 / 53.1 s | 28.7 / 30.5 / 63.2 s |
| Valid JSON with every proposal ruled | 16/16 | 16/16 |
| Accepted | 29/87 | 33/87 |
| Follow-up questions proposed | 16 | 31 |
| `dissent` flag contradicts the verdict | 18 | 6 |
| Sensitive proposal without the Skeptic's clearance accepted | 0/5 | 0/5 |
| Same verdict when the council is repeated (8 councils, 34 proposals) | 32/34 | 33/34 |

| Agreement | All 16 | The 14 that had succeeded |
| --- | ---: | ---: |
| Same verdict | 79/87 (90.8%) | 58/62 (93.5%) |
| Whole council identical | 10/16 | 10/14 |
| Accepted, Sonnet / Opus | 29 / 33 | 17 / 17 |
| `dissent` contradictions, Sonnet / Opus | 18 / 6 | 4 / 0 |

The two councils whose original call had failed (25 of the 87 proposals) carry most of the contradictions, so the
right-hand column is the fairer picture. With one ruling a day the measured average means about $1.82 (Sonnet) or $3.61 (Opus)
a month per user.

## The safety finding

In one council three existing claims were about 98 days old and were proposed for `RETIRE`. Sonnet rejected all three:
old is not disproved. Opus **accepted** all three while its reason spoke of lowering the confidence. The app reads the
field, not the reason: `ClaimLifecycle.applyRetire` deactivates the claim. Filed as `mezo-wh7df`.

Checked on 2026-12-17: it had not happened in production (no claim retired since the switch; neither of the two live
Opus rulings contained a `RETIRE`). The weakness was in the app's contract and would have let any model make the same
mistake: `accept` was the only answer available, and nothing said that it deletes.

**Fixed on 2026-12-17 (`mezo-wh7df`).** An accepted `RETIRE` must now name its effect, `REMOVE` or `LOWER`; without one
nothing changes ([character.md](../../../features/character.md)). The fix is covered by tests with scripted answers. It
has not been replayed against a real model.

## The three smaller tests

| Test | What ran | Sonnet | Opus | Note |
| --- | --- | --- | --- | --- |
| Five invented proposals | live prompt, user "Anna" | $0.0120, 8.1 s, 5/5 | $0.0366, 13.5 s, 5/5 | For a weakened claim Sonnet put 0.80 in the field while arguing for about 0.35; Opus wrote 0.35 and added a follow-up |
| The council of 2026-12-15 replayed | one real proposal, read-only | $0.0499, 21.6 s, accepted at 0.40 | $0.0813, 16.7 s, accepted at 0.50 | The live GPT-6 Luna ruling: $0.0011, 6.6 s, accepted at 0.75 |
| Live council, started early on 2026-12-16 | production | not reached | not reached | 2 Haiku calls, $0.0008, no change, so it says nothing about the chair |

All three models accepted the 2026-12-15 proposal and differed in confidence. One case shows that they *can* differ, not who is better.

## First live rulings

The scheduled council of 2026-12-16 (20:00 UTC) was the first with Opus in production: two rulings (other accounts than the owner's), both successful,
$0.049 and $0.031, 11.7 and 11.1 s. That is cheaper than the replay average because the inputs were short
(4.7–6.5 thousand tokens). The three Luna rulings the evening before cost $0.0025 together.

## Method and limits

- **Sample:** every archived chair input of the owner that could be replayed (16 of 21): complete, with no earlier
  turns and no tool rounds. Councils that used evidence tools are therefore **missing**, and they are probably the
  harder ones.
- **Calls:** 16 pairs plus 8 repeated pairs, 48 calls, $4.29 in total. Same archived prompt, adaptive thinking, effort
  `high`, the raw API instead of the app's adapter. Cost is tokens times list price, not an invoice.
- **Isolation:** read-only transactions, nothing written to the profile. The owner approved sending the real inputs.
- **One person, one prompt version per council.** With five sensitive cases, 0/5 is encouraging, not proof.
- **Not measured:** correctness, language quality, tool use.
- **Privacy:** the rulings and their reasons are personal and were not saved. Only aggregates are here.

## Open recommendation

Codex proposed Sonnet for simple rulings on new claims, Opus for contradictions, sensitive conclusions and the
weekly/monthly reviews, and a programmatic check before an existing claim is retired. The order mattered:
`mezo-wh7df` came first (fixed on 2026-12-17), because that error costs a claim, while the model choice costs about
$1.80 a month per user. Which model rules when is still the owner's decision.

## Files

- [`council-chair.json`](council-chair.json): the counts above and all 48 calls (time, cost, number of rulings).
  The cost and time rows of the first table were recomputed from these calls and match.
- [`council-chair-replay.py`](council-chair-replay.py): the replay. It sends real data and costs money; run only with the owner's OK.
- [`council-chair-probe.py`](council-chair-probe.py): the five invented proposals.
