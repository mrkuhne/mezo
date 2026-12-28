# One model up on the four weakest functions (mezo-r36n9.570, 2026-12-28)

Held-back cases, the code of the final run, judged blind side by side with the final answers (`judge-final+x1.jsonl`,
answers in `raw/x1.tar.xz`, routes in `rules/x1.properties`). Cost of the trial: 2.47 USD.

| Function | Model | Facts | Rules | Useful | Pairs better / worse | Median time | USD per answer |
|---|---|---|---|---|---|---|---|
| day_review/narrate (15) | Haiku → Sonnet | 3.20 → 4.40 | 3.07 → 3.67 | 3.13 → 3.73 | 11 / 1 | 24 → 22 s | 0.0026 → 0.0267 |
| proactive_feed/evening (10) | Sonnet → Opus | 2.40 → 3.80 | 2.30 → 4.00 | 2.70 → 3.70 | 5 / 1 | 11 → 18 s | 0.0218 → 0.0582 |
| character/skeptic (10) | Haiku → Sonnet | 2.40 → 3.00 | 2.80 → 2.60 | 2.70 → 3.20 | 4 / 2 | 14 → 8 s | part of the council turn |
| character/integrate-complex (12, downstream) | unchanged | 3.58 → 3.83 | 4.08 → 4.00 | 2.92 → 3.42 | 5 / 2 | 41 → 29 s | 0.0520 → 0.0595 |
| meal_coach/verdict (15) | Haiku → Sonnet | 3.53 → 3.60 | 4.13 → 3.87 | 3.33 → 4.20 | 5 / 2 | 36 → 39 s | 0.0046 → 0.0517 |

A stronger model alone brings only the day review above 4.0, and does nothing for the facts of the meal verdict. The
cause analysis that followed (mezo-r36n9.573) found the input and the code behind most errors, so the model question is
decided after those fixes, on the repaired input. Production models are unchanged.

## On the repaired input (mezo-r36n9.573)

| Function | Model | Held-back facts | Tuning facts | USD a month today → stronger |
|---|---|---|---|---|
| day_review/narrate | Haiku → Sonnet | 4.50 → 4.87 (+0.37 ± 0.17) | 4.13 → 4.90 | 0.09 → 1.76 |
| proactive_feed/evening | Sonnet → Opus | 3.55 → 4.10 (+0.55 ± 0.42) | 4.05 → 4.50 | 0.29 → 0.58 |
| meal_coach/verdict (input since reverted) | Haiku → Sonnet | not measured | 3.60 → 3.90 | 0.21 → 4.27 |

Recommendation: the stronger model for the day review and the evening card, not for the meal verdict or the skeptic. The
owner agreed on 2026-12-28 („Mindenképp kapjon igen.”); both are switched. Details: [below4.md](below4.md).
