# Boop AI gyorsítás — rövid szövegek, ételtipp, Szakértők (mezo-r36n9.486)

Owner OK 2026-12-14: „Igen, indítsd” — the narrowed round 2 of the AI cost audit (mezo-r36n9.454), framed as a
**speed** change. Spec and plan in one (small change, CLAUDE.md §Owner gates). No visible screen change → no spike.
Frequencies (night search, council days) stay with the paid tiers (mezo-r36n9.458) — out of scope.

## Baseline (prod `llm_log_history`, 14 days to 2026-12-14, mixed gpt-5.6 / gpt-6 models)

| feature/op | per day | thinking tokens | median latency |
|---|---|---|---|
| boop_brief/verdicts | 9.9 | 1797 | 19.9 s |
| meal_coach/verdict | 2.6 | 2960 | 35.6 s |
| day_review/narrate | 2.1 | 2831 | 31.1 s |
| character/propose | 10.1 | 874 | 7.3 s |
| character/monthly | 1.0 | 2651 | 24.5 s |
| character/crosstalk | 17.7 | 0 | 2.0 s |
| companion_chat/answer_attribution | 1.6 | 558 | 6.6 s |
| companion_chat/council_attribution | 2.2 | 186 | 2.5 s |
| companion_chat/follow_ups | 2.4 | 177 | 3.0 s |

## Recon findings that shaped the plan

1. **Effort override was feature-level only** (`LlmModelRouter.reasoningEffortFor`). `character` and `companion_chat`
   mix short calls with heavy ones (integrate-complex, the chat answer stream/plan), so a feature-level entry would
   hit those too. → The router now reads a `feature/operation` key first, then the bare feature.
2. **meal_coach ran 2.2× per meal, but not because of edits.** In 30 days every repeat was seconds apart, while the
   first call (~30 s) was still running: the after-save eager call and the phone's day/score-sheet read raced, each
   found no verdict and generated. → **Single-flight per meal** in `MealCoachService`: a second request joins the
   running call (waits up to 150 s) instead of starting its own. Plus the approved rule: an edit that changes only
   the **time of day or the title** keeps the tip (`MealCoachProseCarry`); day, slot, foods, amounts, units and frozen
   nutrients are material. Applied on both edit paths (`MealService.update`, the chat's `MealCorrectionService.apply`).
   The backfill re-score still clears prose (numbers may move there).
3. **Cross-talk reactions are never shown in the app** (no iOS reader; they only feed the verdict prompt and the stored
   deliberation). → Switch `mezo.character.council-debate.cross-talk` (default off, prod `false`, ITs `true`); with it
   off the round returns no reaction and makes no call, for every caller (daily council, monthly, bootstrap).

## Quality gate — before/after comparison

Replay of the 20 most recent real calls per feature/op (logged system prompt + user message, payloads never leave
the machine) on `gpt-6-luna` at the current level (`high`) and at `low`. Owner reads them side by side in a private
local page (never an artifact, never committed) and picks per feature. Cost ≈ 0.4 USD.

## Steps

1. Router `feature/operation` key + unit test. ✔
2. Cross-talk switch + unit test, test profile keeps it on. ✔
3. meal_coach single-flight + IT; prose carry on time/title-only edits + ITs. ✔
4. Comparison → owner's picks → `reasoning-effort.features` entries in `application.yml`.
5. Gates: focused ITs + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`), `gen-codemap`, `lint-docs` 0/0.
6. Docs: `docs/features/companion.md` (effort keys), meal coach + character feature docs, handbook pages (ételtipp,
   Szakértők), `_kiadasok.json`, `_dontesek.json`.
7. Merge (local `--no-ff`, push main) → deploy → pod tag = release.
8. Live check in `llm_log_history` after the next real usage day: thinking tokens and latency per touched feature vs.
   baseline, no crosstalk rows, meal_coach calls per meal ≈ 1.
9. Notion sync once, beads backup, push, Hungarian report.

## Kész, ha…

- The four changes are live (deploy green, pod tag = release); owner picked per feature.
- Live: thoughts_tokens + latency per touched feature vs. baseline; crosstalk rows stop; meal_coach ≈ 1 call/meal.
- Backend focused ITs + `ArchitectureTest` green; codemap regenerated; lint-docs 0/0.
- Docs, handbook, `_kiadasok.json`, Notion sync, beads backup, push.
- Hungarian report with before → after (cost, wait time).

## Amire most adsz engedélyt (covered by the owner's „Igen, indítsd”)

- ~0.4 USD of OpenAI calls for the comparison replay.
- Merge to main, push, deploy (backend only; no app install — nothing on the phone changes).
- No production data change. Rollback = one yml line per feature (`reasoning-effort.features`) or
  `cross-talk: true`.
