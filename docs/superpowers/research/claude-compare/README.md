# Claude provider comparison — 2026-12-15–16

This run compares GPT-6 Luna and GPT-6.1 Terra with Claude Haiku, Sonnet and Opus 5.5 on
Boop's actual server prompts and invented account histories. The evaluation has a $50 overall
cap and a separate $10 OpenAI cap across the session (including the blind judge; $0.50 reserved
for embedding side calls). `summary.json` is written here by
`scripts/eval/model-compare.sh --claude` after the run. The decision criteria and current
list prices are in [the research comparison](../../../research/comparisons/claude-openai-boop-2026-12.md).

The provider remains OpenAI in production while the measurement is reviewed.

The first broad sweep was invalid for Claude quality: Spring AI 2.0.1 placed private thinking
before the visible text in separate `Generation` entries, and the adapter read the first entry.
The one-case Sonnet weekly review changed from an empty result to a usable answer after the
adapter fix. The current report replaces those Claude outputs while retaining the OpenAI baseline.

## Result and production choice

The final corrected sweep has 92 cases per arm across nine Boop functions. Costs are estimates
from returned usage and the captured standard API rates; they are not provider invoices. Latency
includes the entire server task, and the p95 includes slow background hypothesis calls. The blind
GPT-6.2 Sol judge scored 52 distinct text cases on facts, instructions, usefulness and Hungarian
from 1 to 5; failed answers were excluded from the criterion mean and counted in the error column.

| Arm | Usable / 92 | Generation cost | Median / p95 task time | Judge facts | Judge Hungarian |
| --- | ---: | ---: | ---: | ---: | ---: |
| GPT-6 Luna | 92 | $0.110 | 4.1 / 38.6 s | 3.65 | 4.15 |
| GPT-6.1 Terra | 89 | $0.680 | 9.3 / 111.2 s | 4.06 | 4.76 |
| Claude Haiku 5.5 | 92 | $0.199 | 8.5 / 45.8 s | 1.92 | 3.29 |
| Claude Sonnet 5.5 | 90 | $2.473 | 5.9 / 35.0 s | 1.96 | 3.30 |
| Claude Opus 5.5 | 92 | $6.168 | 10.5 / 56.2 s | 1.52 | 3.67 |

Keep OpenAI as the production provider. The Claude arms did mention more of the exact requested
personal facts in deep chat (Haiku 23/38, Sonnet and Opus 27/38 versus 18/38 for both OpenAI
arms), but the blind judge found substantially more unsupported claims and weaker instruction
following in the longer Claude answers. Median deep-chat answer length was 260–278 characters
for OpenAI, versus 609 for Haiku, 947 for Sonnet and 1,117 for Opus. A reviewed weight-trend
answer added an unsupported target date; the factuality score is a judge assessment, not a
manually verified hallucination incidence. The 39-case tool probe also found substantially more
extra wrong-domain calls with Claude. The current production hypothesis model is GPT-6.2 Sol,
which was **not** an arm of this comparison, so the four-case hypothesis result cannot justify
changing that feature's model.

`summary.json.recommended` is the older automatic “cheapest within five quality points”
heuristic, not this rollout decision. It nominates Haiku for meal drafts because Luna's 88.4
score is 0.1 point outside its cutoff below the best 93.5; Haiku scores 89.0 but costs more.
That boundary is too narrow and the 20-case meal sample too small to justify a production move.
The partial action-card archive and the unmeasured current hypothesis arm have no automatic
recommendation.

These are synthetic histories and one judging model. The same candidate won only 7 of 11
repeat-judged items (position consistency 63.6%); the small weekly/profile/hypothesis sets have
four cases each. First visible streamed token, provider rate-limit behaviour, clinical safety and
real user satisfaction remain unmeasured. Claude vision was wired through the shared image path
but was not part of this text-focused live replay; audio stays on Gemini. The run spent an
estimated $9.642 on generation plus
$1.079 on the OpenAI judge; the separate, earlier experiments are outside that run total.

Across the earlier adapter diagnosis, corrected retest, tool probe and small repeatability
check, the captured Claude estimates add roughly another $18–19, for about $27–28 total Claude
experiment cost. Their temporary raw files were lost, so this cumulative number is approximate;
the provider invoice is authoritative. OpenAI generation and judging were guarded separately
throughout; the retained estimates and worst-case limit of the one lost tool probe leave the
session below the owner's $10 OpenAI test ceiling. No more OpenAI calls are needed for this
decision.

## Action-card probe

The 79-case probe checks whether the app can parse and display the model's proposed action.
The earlier four-arm raw files were lost in the same temporary-directory cleanup; their
preserved aggregate is in [`chat-actions-baseline.json`](chat-actions-baseline.json). Haiku's
raw results are in [`raw/CH55/chat_actions.jsonl`](raw/CH55/chat_actions.jsonl).

| Arm | Valid action cases | Failed requests | Generation cost for 79 cases |
| --- | ---: | ---: | ---: |
| GPT-6 Luna | 70/79 | 0 | $0.0098 |
| GPT-6.1 Terra | 73/79 | 0 | $0.0932 |
| Claude Haiku 5.5 | 70/79 | 0 | $0.0127 |
| Claude Sonnet 5.5 | 74/79 | 0 | $0.1679 |
| Claude Opus 5.5 | 74/79 | 0 | $0.5154 |

## Separate tool-selection probe

The 39-case tool-routing probe was run after the adapter fix. Its raw files were lost during a
Maven `clean` of the temporary evaluation directory; these are the captured aggregate results,
so they cannot be independently re-scored from this archive. “Wrong-domain” counts extra tool
calls outside the narrow expected domain; some of those calls may have been useful rather than
harmful. An empty answer is counted separately.

| Arm | Expected tool hit | Exact tool set | Extra wrong-domain calls | Empty answers | Median latency |
| --- | ---: | ---: | ---: | ---: | ---: |
| GPT-6 Luna | 38/39 | 27/39 | 5 | 1 | 12.97 s |
| Claude Haiku 5.5 | 37/39 | 25/39 | 15 | 0 | 10.01 s |
| Claude Sonnet 5.5 | 39/39 | 15/39 | 52 | 0 | 13.02 s |
| Claude Opus 5.5 | 39/39 | 14/39 | 43 | 0 | 15.52 s |

GPT-6.1 Terra's tool-routing result was not preserved. No Terra tool-routing conclusion is drawn.

## Limited repeatability check

One synthetic weight-trend question was asked three times of each Claude model after the adapter
fix. All nine answers included both required measurements (92.1 and 90.1 kg). Median latency was
10.09 s for Haiku, 14.08 s for Sonnet and 16.27 s for Opus. The raw repeat files were lost in the
temporary-directory cleanup, so this is a narrow captured observation, not a population-wide
consistency estimate. The main 92-case comparison uses different prompts, one call per model.
