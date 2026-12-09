# Plan — Boop deeper context in the chat (`mezo-r36n9.321`)

Spec: `docs/superpowers/specs/2026-12-09-boop-melyebb-kontextus-design.md`. Server only, no iOS change.
Branch `feat/boop-melyebb-kontextus` from origin/main, in worktree `melyebb-kontextus-917a3d`.

## Steps

1. **Chat context.** ChatService conversation branch passes `memory.graphBlock()`; `conversationContext` appends
   `characterBlock(userId)`. ITs: extend `ChatServiceGraphBlockIT` so the conversation path (conversation mode on)
   carries the graph block in the recorded system context, and `ChatServiceAmbientRecallIT` (or a new small IT) so
   [Karakter] is present when the dossier has a claim and absent when the bean is off. Commit.
2. **Watch metrics.** `MetricKey` `STEPS, RESTING_HR, ACTIVE_KCAL, EXERCISE_MIN, HRV_MS` + `MetricSeriesService`
   cases from `DailyMetricRepository` (null and zero-step days = missing). Fix any exhaustive switch or label map the
   compiler or tests flag. IT: `MetricSeriesServiceIT` cases. Commit.
3. **Capacity metric.** `CapacityContextPort.ratioSeries(owner, from, to)` → `CapacityContextAdapter` over
   `CapacityDayService.history` (verdict ratio; days without data omitted; never throws). `MetricKey.DAY_CAPACITY`
   + series case. ITs: `CapacityContextAdapterIT` + series case. Commit.
4. **Pairs.** Eight pairs in `mezo.companion.patterns.pairs` (spec §5.2), with Hungarian texts in the house style.
   Test: the pair-config validation / `PatternDetectionService` IT seeds steps + sleep quality and finds the pair.
   Commit.
5. **Docs.** `docs/features/companion.md` (context blocks, new metrics, stale tool count fixed),
   `docs/features/boop-ios.md` only if it lists the chat context. Boop handbook page for the chat's background
   knowledge, `_funkciok.json` row(s), `_dontesek.json` (money/mail later; approach A), `_kiadasok.json` after the
   merge. `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`. Follow-up bd issue: money and mail tools when
   those areas return. Commit.
6. **Gates.** Focused ITs above + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`; companion and
   capacity IT packages. Final fresh-context review (most capable model).
7. **Ship.** Rebase on origin/main, local `--no-ff` merge, push main, regenerate CODEMAP, delete the branch; the
   deploy for that commit is green and the pod runs the new version.
8. **Live check (read-only).** On the owner's next real chat question, `llm_log_history.system_prompt` of that
   turn contains the [Karakter] block (and a graph block when one resolved). After the next 02:40 run,
   `pattern` shows whether a new watch or capacity pair was evaluated (rows or log lines). The per-question cost in
   `llm_log_history` stays within ~+$0.01. Notion once at the end, close the issue.

## Kész, ha…
- [ ] The conversation path's system context carries [Karakter] and the graph block (IT evidence, both paths share
      `routeAndAssemble`)
- [ ] Watch metrics and day capacity produce series (IT evidence), and the eight pairs load and are evaluated by the
      nightly job (test + a production log or row after the first night)
- [ ] No visible change in the app. The answer trace is unchanged. No money or mail data in any prompt
- [ ] Gates: focused ITs + `ArchitectureTest` with Testcontainers green; CODEMAP regenerated; lint-docs 0 errors /
      0 stale
- [ ] Docs: companion feature doc, handbook page, `_funkciok` / `_dontesek` / `_kiadasok` rows; Notion synced once
- [ ] Shipped: merged to main, deploy green, pod on the new version; one real question's log shows the new blocks;
      the cost increase is ≤ ~$0.01 per question
- [ ] Follow-up issue filed for money and mail tools

## Amire most adsz engedélyt
- Merge to main and push. Deploy of the server (automatic after the push).
- No phone install (nothing changes in the app), no production data change, no new spending beyond ~3 Ft per chat
  question.
- The live check only reads the log of your next real question. I do not write in your chat.
- Rebase over the chat-photo session's work if it lands first (agreed with that session).
