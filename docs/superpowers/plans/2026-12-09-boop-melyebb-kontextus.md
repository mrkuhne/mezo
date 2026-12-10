# Plan — Boop deeper context in the chat (`mezo-r36n9.321`)

Spec: `docs/superpowers/specs/2026-12-09-boop-melyebb-kontextus-design.md`. Server + one small app change (#222).
Spike: `spike/boop-szakertok-ikon` (`fe0ee3661`) — carry its iOS files over in step 5.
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
5. **„Szakértők” icon.** Server: `CharacterPromptSource.claims` + `CharacterPromptAssembler` impl;
   `CouncilAttribution` (background, FollowUpSuggester pattern, cheap model, slug `companion_chat/council_attribution`)
   started from `finishAnswer` (sync + streamed); narrow repository update appending `council_claim` items to the
   answer row's recalled disclosure. Tests: a unit test for parsing the model's numbers (none / out of range /
   garbage → nothing); an IT with the fake LLM: used claim → item on the answer row; fast mode / no dossier → no
   call. App: carry the spike (model split, pill, sheet, icon, preview); the after-answer poll also refreshes
   `council`; `BoopCoreTests` cases for the split and the poll. Commit.
6. **Docs.** `docs/features/companion.md` (context blocks, new metrics, stale tool count fixed),
   `docs/features/boop-ios.md` only if it lists the chat context. Boop handbook page for the chat's background
   knowledge, `_funkciok.json` row(s), `_dontesek.json` (money/mail later; approach A), `_kiadasok.json` after the
   merge. `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`. Follow-up bd issue: money and mail tools when
   those areas return. Commit.
7. **Gates.** Focused ITs above + `ArchitectureTest` with `-Dmezo.test.use-testcontainers=true`; companion and
   capacity IT packages; `xcodebuild test` for BoopKit and Boop. Final fresh-context review (most capable model).
8. **Ship.** Rebase on origin/main, local `--no-ff` merge, push main, regenerate CODEMAP, delete the branch; the
   deploy for that commit is green and the pod runs the new version. Install the app on the phone
   (`ios/scripts/install-on-phone.sh`, exclusive — announced to the other sessions first).
9. **Live check (read-only).** On the owner's next real chat question, `llm_log_history.system_prompt` of that
   turn contains the [Karakter] block (and a graph block when one resolved). After the next 02:40 run,
   `pattern` shows whether a new watch or capacity pair was evaluated (rows or log lines). The per-question cost in
   `llm_log_history` stays within ~+$0.01. On that answer's row, `recalled_memories` holds `council_claim` items
   when a claim matched, and the phone shows the „Szakértők” icon. Notion once at the end, close the issue.

## Kész, ha…
- [ ] The conversation path's system context carries [Karakter] and the graph block (IT evidence, both paths share
      `routeAndAssemble`)
- [ ] Watch metrics and day capacity produce series (IT evidence), and the eight pairs load and are evaluated by the
      nightly job (test + a production log or row after the first night)
- [ ] „Szakértők”: the fourth icon appears only on answers the AI judged to rely on a council view, 1–3 s after the
      answer; the sheet lists expert + verdict;
      Dynamic Type at the largest size, VoiceOver label, smallest iPhone width (reactions on their own line), both
      appearances; older answers without it still load. No other visible change; no money or mail data in any prompt
- [ ] Gates: focused ITs + `ArchitectureTest` with Testcontainers green; `xcodebuild test` BoopKit + Boop green; CODEMAP regenerated; lint-docs 0 errors /
      0 stale
- [ ] Docs: companion feature doc, `boop-ios.md` chat section, handbook page, `_funkciok` / `_dontesek` / `_kiadasok` rows; Notion synced once
- [ ] Shipped: merged to main, deploy green, pod on the new version, app installed on the phone; one real question's log shows the new blocks;
      the cost increase is ≤ ~$0.01 per question including the
      attribution call
- [ ] Follow-up issue filed for money and mail tools

## Amire most adsz engedélyt
- Merge to main and push. Deploy of the server (automatic after the push).
- Phone install of the new app version (the fourth icon). No production data change, no new spending beyond
  about 3.5 Ft per chat question (context + the after-answer AI check).
- The live check only reads the log of your next real question. I do not write in your chat.
- Rebase over the chat-photo session's work if it lands first (agreed with that session).
