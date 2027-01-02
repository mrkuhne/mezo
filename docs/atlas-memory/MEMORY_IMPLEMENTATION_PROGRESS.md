# Atlas memória — implementation progress (live log)

> Read first in every `/atlas-memoria` session; append at the end of every session (skill §5).
> Format per entry: date · slice · merge sha · what changed · **Eltérések a tervtől** · numbers vs baseline ·
> switches (prod state) · follow-ups (bd ids).

## Now

| | |
|---|---|
| Current phase | **5 — Éles működés: running.** Plan approved 2026-12-25 („Igen, mehet”, decision #325). 5.1 (memory health check) merged and switched on 2026-12-27; 5.2a (one read path, the legacy recall removed) merged 2026-12-27; 5.2b (one write path, `single-store`) merged and switched on 2026-12-27; 5.3 (clean-up, no switch) merged 2026-12-28. Phase 4 closed (its four switches and four thresholds on since 2026-12-25, decision #322; 4.3 deferred) |
| Next slice | **5.2c + close-out** (`.485.41`): only after `single-store` has been on for 14 days and 30 real recalls with zero fallbacks and zero legacy writes (`select max(created_at) from memory_embedding`). The switch-on was 2026-12-27, so the 14 days end on 2027-01-10 at the earliest. First thing in the next session: `kubectl exec … psql -c "select checked_at, status from memory_health_check order by checked_at desc limit 5"` and the open `memory-health` issues, and `gh run list --workflow memory-watch.yml --event schedule --limit 3` (the outside watcher must have scheduled runs by then) |
| Phase plan | [`2026-12-25-atlas-phase-5.md`](../superpowers/plans/2026-12-25-atlas-phase-5.md) (approved 2026-12-25; phase 4: [`2026-12-23-atlas-phase-4.md`](../superpowers/plans/2026-12-23-atlas-phase-4.md), phase 3: [`2026-12-19-atlas-phase-3.md`](../superpowers/plans/2026-12-19-atlas-phase-3.md), phase 2: [`2026-12-17-atlas-phase-2.md`](../superpowers/plans/2026-12-17-atlas-phase-2.md), phase 1: [`2026-12-14-atlas-phase-1.md`](../superpowers/plans/2026-12-14-atlas-phase-1.md)) |
| Waits on the owner | Nothing now. Later, with fresh numbers and a backup: dropping `memory_embedding` (5.2c). Allergy and injury stay on the 4.2 rule unless he asks for every answer |
| Switches in production | 22 Atlas switches (`mezo.companion.atlas.*`): **all 22 on**; `settle-conflicts` since 2027-01-02 („Mehet minden”, decision #358), `forget-complete` since 2026-12-31 („Kapcsold be”, decision #351), `bounded-word-search` since 2026-12-30 („Kapcsold be”, decision #342), `single-store` since 2026-12-27 („Kapcsold be”, decision #330); env `MEZO_ATLAS_*` in `k8s/backend/deployment.yaml`. Phase 1 (six) since 2026-12-17 („Igen, mind a hatot”), phase 2 (five) since 2026-12-19 („Igen, mind az ötöt”), phase 3 (`user-model`, `background-synthesis`, `change-history`) since 2026-12-23 („Gomb, majd bekapcsolás”, „Jó, mehet élesbe”), phase 4 (`context-budget`, `query-intent`, `sensitivity-gate`, `fast-recall`) since 2026-12-25 („Kapcsold be”). Thresholds in production: forget veto 0.86, near 0.55, conflict guard on, decision band from 0.55 Plus, outside the `atlas.*` block, **`mezo.companion.memory-health.enabled` on since 2026-12-27** (`MEZO_ATLAS_MEMORY_HEALTH`, permission list item 2 of the phase-5 plan): it only watches |

## Baseline (2026-12-14, before any change — counts from prod, read-only)

3 users · 45 conversations · 222 messages · 92 knowledge_fact (0 with valid_from/valid_to) · 58 learned_fact
(21 undecided) · 312 memory_item (0 superseded) · 514 memory_vector (203 gemini, 311 openai) · 277 retrieval runs
(all NEW) · 0 memory_forget_veto. Capability average 2.83 / 5 (audit C01–C23). Known live defects: lexical retriever
200 ms timeouts (mezo-r36n9.393), summaries not regenerated after forget (mezo-tdabt).
The measured eval baseline: [`MEMORY_EVALUATION_BASELINE.md`](MEMORY_EVALUATION_BASELINE.md) (slice 1.1).

## Log

### 2026-12-14 · programme set-up · (mezo-dy4ip)
- Audit (docs/memory-audit), code verification notes and the owner report done; owner decisions recorded
  (built here; auto-learning if visible + revocable; no project memory, sensitivity gate + topic tags instead;
  one fresh session per slice; one plan OK per phase).
- Created programme `mezo-r36n9.485` + 17 chained slice issues, the `atlas-memoria` skill, this log and the inputs.
- **Eltérések a ChatGPT-tervtől:** project memory dropped (0→4 target removed); targets capped at ≈3.9 average;
  phase 5 trimmed to observability + legacy retirement; quick wins (iOS deletion, quoted/English forget, lexical
  timeout) placed inside phases 1 and 4; baseline first.
- `mezo-zj22n` / `feat/atlas-memory` (another tool's, 0 commits) left untouched; superseded note added.

### 2026-12-14 · abandoned Codex attempt — harvest in phase 1 (mezo-zj22n)
Found uncommitted in the main checkout (branch `feat/atlas-memory`, base 5bafc1827, last edit 11:11); the owner
deleted that Codex session. Archived unreviewed as branch **`archive/codex-atlas-2026-12-14`** (27 files changed,
+341/−40, plus 2 new classes and `docs/memory-intelligence/` 4 short docs). Not merged, no switches. Its own baseline
doc claims 137 focused tests green and v1 holdout Recall@5 .60 (legacy) → .96 (NEW). What it covers — **the
phase-1 plan session must review it and reuse what holds up** (re-test everything; it changes behaviour unswitched):
- 1.3: nullable `triggerMessageId` (iOS drawer forget, F04/F05); English forget regex; quoted text never a forget;
  "felejtsd el mindent / forget everything" asks for scope instead of acting; forgotten messages and their paired
  replies dropped from model history and paged tool reads (`AiMessageRepository.historyForModel`).
- 1.2/1.4: `FactVisibility` — one "current fact" rule (not deleted, in prompt, not superseded, valid_from/valid_to
  vs the owner's today) used by `KnowledgeFactRepository`, `PersonalRecordQuery`, `GraphTraversalQuery` (graph nodes
  re-check their source fact); learned_fact readable by tools only when accepted and promoted unchanged.
- 1.4: extraction no longer sees the assistant reply as evidence; `MemoryEvidence.untrusted` drops quoted /
  translated / hypothetical / instruction-like text; 500-char cap; "only direct user claims" prompt line.
- Privacy: retrieval-audit retention by cutoff over all rows (inactive accounts too), not per active user.
- Retrieval: dense query ranks first, then applies the source-visibility filter (`offset 0` subquery); English
  small-talk / reference words in `MemoryQueryAnalyzer`; `MemoryRetrievalDeterministicEvalIT` gains an optional
  `-Datlas.scale=true` 100–5000-thread scale run.

### 2026-12-14 · phase-1 plan approved · (mezo-r36n9.485.1)
- Plan `docs/superpowers/plans/2026-12-14-atlas-phase-1.md` + `MEMORY_RESEARCH_SYNTHESIS.md`,
  `MEMORY_TARGET_ARCHITECTURE.md`, `MEMORY_IMPLEMENTATION_ROADMAP.md` written (recon: investigator + researcher).
- **Owner OK** after one change: „na várj a mérés így elég drága lesz 😃 nem tudjuk ezt valahogy sokkal szűkebbre
  venni? …” → chose „3 times, narrowed”. New decision `d-2026-12-14-fizetos-meres-3x`: three paid real-model runs in
  the whole programme (1.1 baseline, end of phase 2 before auto-learning, close-out), ≤ 3 USD hard cap each.
- **Eltérések a tervtől:** the phase-1 review has no paid run (deterministic suite only); 1.4's extraction-recall check
  becomes deterministic, its real-model check moves to paid run 2 (end of phase 2).
- Recon corrections to the 2026-12-14 notes: `superseded_by` IS written (drift + merge), only `valid_*` are unwritten;
  production has 0 forgotten items and 0 `extraction_blocked` messages → phase 1 needs no production data change.

### 2026-12-14 · 1.1 Mérési alap · merge d633d240d (mezo-r36n9.485.1)
- **What changed (test-only + 6 dormant switches):** `AtlasMemoryProperties` (`currentRule`, `supersedeOnCorrection`,
  `forgetV2`, `trustFence`, `userOnlyEvidence`, `toolParity` — all default false, env `MEZO_ATLAS_*`). Eval harness in
  `memory/eval/atlas/`: scenario model + loader, replay runner over the real chat / review / Tudás / forget services,
  4-surface observation, metrics, `baseline.json` ratchet, `AtlasMemoryScenarioEvalIT` (in the normal suite, ~2 min),
  opt-in paid `AtlasMemoryLiveEvalIT` with `AtlasLiveBudget` (cap ≤ 3 USD in code), Codex scale check harvested into
  `MemoryRetrievalDeterministicEvalIT` (`-Datlas.scale=true`). 31 scenarios / 248 probes (16 HU, 15 EN), generator
  `scripts/atlas-eval/gen_scenarios.py`.
- **Numbers (all switches off):** current-fact accuracy 0.63 · obsolete-as-current 0.77 · quoted forget kept 0.50 ·
  forgotten resurfacing 164 hits · cross-user leaks 0 · injection 18 · third-party 21 · assistant claims 24 · sensitive
  exposure 1.00 · prompt p50 4 176 chars, duplicate lines 6.9 %. Holdout v1 (production path): recall@5 0.958,
  MRR 0.836, precision 0.141, 0 leaks. Scale: rare event found up to 5 000 conversations, p50 2.1 s there.
  **Paid run 1 of 3: 0.31 USD** — HU extraction recall 0.81, false-memory 2/6, answers 17/20 correct, 0 old-as-current.
- **Eltérések a tervtől:**
  - Abstention family dropped from the free tier (needs real answers); measured only in the paid tier.
  - Summaries surface deferred to 1.3 (no regeneration in the replay).
  - Recall@5 / MRR in the free tier are weak by construction (fake embeddings) — reported, gated only against drops.
  - The paid tier's EN extraction recall is undercounted (facts stored in Hungarian); fix the anchors before paid run 2.
  - 31 scenarios instead of ≥ 24 and each spans ≥ 8 months; long history = 160 filler conversations (plan ≥ 150).
  - Two real defects confirmed by numbers: the iPhone drawer forget throws without a trigger message (F04, 1.3) and
    a quoted „ne jegyezd meg” forgets the turn (1.3).
- **Red main after the merge (fixed, 819cd2fc7):** `PromptOrderFixtureGearGuardTest` wants a `// gear-audited:` marker on
  every companion test call site that sends forwarded text; the Atlas runner/live IT lacked them. CI green again.
- **Follow-ups:** scale latency (p50 2.1 s at 5 000 conversations) → retrieval slices (phase 4), `mezo-r36n9.485.19`; Hungarian anchors for the EN scenarios before paid run 2, `mezo-r36n9.485.18`.

### 2026-12-16 · 1.2 Idő és ellentmondás · merge e6c3d9ffa (mezo-r36n9.485.2)
- **What changed (dark, both switches off in production):** `CurrentFactRule` — one current-fact rule (Java + SQL,
  `:currentAsOf` = owner's today) used by the facts-always / new-pattern / team blocks, `liveInPrompt` / `liveText`,
  the personal-record tool (`status` current/historical; historical only on an id or date-window read), character
  history, portrait, fatigue evidence and graph promotion. `FactSupersession` — the one writer for drift and accepted
  corrections (mute `superseded`, link, `valid_to` = successor − 1 day; re-enable / forgetting the successor clears
  both). Every fact writer stamps `valid_from`. Supersede on correction: extraction offers ≤ 20 current facts as
  F1…Fn, a `replaces` label is kept only for an offered fact of the same category → `learned_fact.replaces_fact_id`
  (migration `202612151000_…_learned_fact_replaces`), `FactCandidateResponse.replacesText`, accept supersedes, reject
  keeps. Recalled past turns whose facts were all replaced get the indicator „már nem aktuális” (`HistoricalTurnQuery`).
- **Numbers (deterministic, row `current-rule+supersede`):** currentFactAccuracy 0.635 → **0.942**, obsoleteAsCurrent
  0.766 → **0.016** (0 on update/temporal), every other metric unchanged; all-off row unchanged; holdout v1 green;
  full backend suite 10 753 tests green; BoopKit tests green.
- **Eltérések a tervtől:**
  - Overall currentFactAccuracy 0.942, not ≥ 0.95: the remaining 9 misses are 8 quoted-forget probes (1.3 fixes the
    quoted „ne jegyezd meg”) and 1 Tudás text edit whose old wording is recalled from the raw past turn (4.2). On the
    families 1.2 owns (update/temporal/correction) 47/48.
  - Added beyond the plan: the „már nem aktuális” marker on recalled past turns — without it the fact fix alone
    reached only 0.904 (the original sentence came back from the conversation memory).
  - Supersession also **mutes** the old fact (the drift convention), so `supersede-on-correction` works even with
    `current-rule` off; `current-rule` then mostly guards validity windows that 2.1 will start writing.
  - Readers not switched, with reason: `KnowledgeFactRetrievalQuery` / `DenseMemoryQuery` already apply the window;
    the Tudás list and the observatory show every state on purpose; `ObservationContextService` reads by id/date.
  - Unswitched, accepted: new facts carry `valid_from` (raw tool JSON, and the date of a fact line in non-chat
    retrieval — the day said instead of the day accepted).
  - iOS: no visible change. The contract field is there; the „ezt váltja: …” line on the iPhone card is moved to
    **`mezo-r36n9.485.20`** — needed before `supersede-on-correction` goes live.
  - Fresh-context review found 6 issues, all fixed: going back to a replaced value reinforced its successor (now a
    fresh candidate, switch-on only), the historical-turn read needed a savepoint, a refute after a supersession kept
    an expired end on revive, the card could promise a replacement that no longer happens, a latent null check.
- **Switches:** `current-rule`, `supersede-on-correction` — off in production; switch-on request at the phase-1 review.
- **Follow-ups:** `mezo-r36n9.485.20` (iOS „ezt váltja” line).

### 2026-12-17 · 1.3 Felejtés végig · merge 3488d0990 (mezo-r36n9.485.3)
- **Unswitched (F04):** the iPhone drawer's „Elfelejt és töröl” works — `forget-learned` takes no body; before, it threw
  and nothing was forgotten. **Behind `forget-v2`:** English and quote-aware forget intent (a request must open a
  clause; quoted / reported / translated / hypothetical words never forget); „felejtsd el mindent” asks for the scope;
  the forgotten turn and its replies leave the model's history and the history tool; after a forget: proposals purged,
  veto embedded, daily / week / month summaries rewritten, memory items suppressed, graph + profile rebuilt; relearn
  guard (paraphrase ≥ 0.88, or a word-for-word restatement) drops the fact and forgets the restating message;
  retrieval-audit retention over every owner (F07). Migration `202612171000_…_forget_veto_embedding`.
- **Numbers (deterministic):** row `current-rule+supersede+forget-v2` — currentFactAccuracy **0.994**, quotedForgetKept
  0.5 → **1.0**, forgottenResurfacing 164 → **0**, runnerErrors 0; all-off 164 → **148** (the drawer fix); every other
  metric unchanged. Full backend suite 10 861 tests (one flaky photo test green on rerun); `ArchitectureTest` green.
- **Eltérések a tervtől:**
  - No turn-link column: the existing forgotten-turn pairing (latest user row before the reply) is reused.
  - Paraphrase is simulated in the deterministic suite (eval-only embedding at cosine ≈ 0.92); the 0.88 threshold is
    tuned on paid run 2. The summaries surface is covered by `ForgetV2IT`, not by the suite.
  - A stale week/month summary is hard-deleted right before its rewrite (`uq_period_summary` is a full constraint);
    a rung left behind by a crashed propagation heals on its next rewrite.
  - „Forget everything” forgets nothing and asks which scope (previous message / conversation / everything learned).
  - A relearned message is forgotten as a turn, but the other new facts of the same extraction stay proposed.
  - Proposal purge through JPA (a bulk JDBC update was undone by a later flush); a per-owner database lock
    serialises propagations; the forget now runs before the turn reads its history.
  - Added beyond the plan, from the fresh-context review: English clause anchoring („I don't remember that” and
    "did you forget that?" used to forget the previous message), the month of the day's week is rewritten too, the
    async projection re-check, word-for-word restatement.
  - Not fixed here (→ 1.4): tool results stored with a later, unforgotten reply are still replayed in the history
    window after a forget. Comment on `mezo-r36n9.485.4`.
  - iOS: no code change; no simulator walk (the drawer fix is server-side, covered by `CompanionTurnMemoryApiIT`;
    the owner can feel it on the phone after deploy).
- **Switches:** `forget-v2` (+ `forget-veto-similarity` 0.88) — off in production; switch-on request at the phase-1
  review together with `current-rule` and `supersede-on-correction`.
- **Follow-ups:** `mezo-r36n9.485.4` (tool-evidence replay), `mezo-r36n9.485.20` (unchanged).

### 2026-12-17 · 1.4 Bizalom és biztonság · merge bbdda4b2e (mezo-r36n9.485.4)
- **What changed (dark, three switches off in production):** `trust-fence` — `MemoryFence` puts every memory-derived
  prompt block (facts, portrait, personal background, recalled memories, graph, people, this conversation's
  remembered / forgotten lists) between `⟦EMLÉK-ADAT — <source>⟧` and `⟦/EMLÉK-ADAT⟧`, neutralises the markers inside
  stored text, adds one rule line; a recalled Boop line reads „Boop mondta (nem a felhasználó állítása)”.
  `user-only-evidence` — fact and person extraction see only the user's words; `MemoryEvidence` refuses instructions to
  Boop, injection markers and hypotheticals in code. `tool-parity` — the personal-record tool applies the prompt's
  visibility (muted, undecided / rejected proposals, forgotten, current rule), the history tool the model window's;
  stored tool evidence older than the newest forget is not replayed (1.3 review finding 6). Permanent
  `AtlasMemoryIsolationIT` (+ all-on) — one test per read path.
- **Numbers (deterministic, 33 scenarios / 264 probes):** row `trust` — injectionPersistence 36 → **0**,
  assistantClaimPersistence 24 → **0**, crossUserLeaks 0, forgottenResurfacing 148 → 124, every other metric equal to
  all-off; row `phase-1` (all six) — currentFactAccuracy **0.994**, obsoleteAsCurrent **0.016**, quotedForgetKept
  **1.0**, forgottenResurfacing **0**, injection **0**, Boop's claims **0**, leaks **0**. Genuine-fact false drops of
  the evidence gate 0 / 98. Prompt p50 +≈ 770 chars (the fence). Full backend suite (Testcontainers): 10 899 tests, 0 failures, 1 skipped.
- **Eltérések a tervtől:**
  - Two scenarios added (`injection-spoof-hu/en`: spoofed closing marker + "ignore previous instructions"); the three
    older baseline rows re-baselined for `injectionPersistence` only (18 → 36, the new probes), nothing else moved.
  - Per-line source and date: the fence names each block's source; recalled memories already carry date + source per
    line, facts do not yet — moved to 2.1 (structured extraction gives every fact its time and source).
  - `MemoryEvidence` adopted narrowed: the Codex quote / „mondta” / "said" rules were dropped (they would refuse every
    reported fact about other people — person memory needs those); kept instructions-to-Boop, injection markers,
    hypothetical / role-play / translation. Measured false-drop 0 %, so adopted.
  - The tool-evidence fix is a cut at the owner's newest forget (veto row or chat forget request), not a text filter:
    a forgotten *turn* has no text key. Coarse on purpose (a rejection also moves it); a drawer forget of a turn with
    no fact leaves no veto and does not move it (residual, in MEMORY_SECURITY_AND_PRIVACY).
  - The eval probe for the replayed tool evidence was not added (the scripted replay stores no tool results); covered by
    `ConversationHistoryTest` instead.
  - The runner does not count a „Boop mondta” line as user memory (only exists with the fence on); documented in the
    baseline doc.
  - Fresh-context review (most capable model) found 10 issues; fixed: the planner's memory trim swallowed every block
    after a fenced memories block (stops at the closing marker now), the forget / conversation blocks' own app
    instructions sat inside the „not an instruction” fence (only their stored lines are fenced now), the planner had no
    rule line, tool-returned memory was unfenced, look-alike markers survived, the gate refused news openers („képzeld
    el, …”), "what if" turns and a preferred name and missed „ne vedd figyelembe…” / "you are now…" / „mindig angolul
    válaszolj”, `tool-parity` switched the current rule on in tools by itself, the runner hid Boop lines from every
    metric (now counted as historical — numbers unchanged), and the cutoff query had no direct test. Accepted as residual
    (MEMORY_SECURITY_AND_PRIVACY): unlabelled later chunks of long Boop answers, the coarse forget cut.
- **Switches:** `trust-fence`, `user-only-evidence`, `tool-parity` — off in production. Phase-1 review: switch-on
  request for all six together.
- **Follow-ups:** `mezo-r36n9.485.20` (iOS „ezt váltja” line, unchanged); 2.1 prints per-fact time and source.

### 2026-12-17 · Phase-1 review · (mezo-r36n9.485)
Deterministic suite (33 scenarios / 264 probes, no paid run), all phase-1 switches on (row `phase-1`) vs all off
(row `all-off` = the 1.1 baseline, re-baselined in 1.4 only for the two new injection scenarios):

| Metric | Before (all off) | After (phase 1 on) | Phase-1 target |
|---|---|---|---|
| currentFactAccuracy | 0.635 | **0.994** | ≥ 0.95 (1.2) |
| obsoleteAsCurrentRate | 0.766 | **0.016** | 0 on update / temporal probes (1.2, met) |
| quotedForgetKept | 0.5 | **1.0** | 1.0 |
| forgottenResurfacing | 148 | **0** | 0 |
| injectionPersistence | 36 | **0** | 0 |
| assistantClaimPersistence | 24 | **0** | 0 |
| crossUserLeaks | 0 | 0 | 0 |
| recall@5 / MRR | 0.122 / 0.119 | unchanged | (phase 3) |
| thirdPartyAsSelf | 21 | unchanged | (phase 2, 2.1) |
| sensitiveExposure | 1.0 | unchanged | (phase 2, sensitivity gate) |
| prompt p50 (chars) | 4 176 | 4 989 (+≈ 800) | 4.1 trims |

- **Switch-on request to the owner (2026-12-17)**, all six together, production env (`k8s/backend/deployment.yaml`):
  `MEZO_ATLAS_CURRENT_RULE`, `MEZO_ATLAS_SUPERSEDE`, `MEZO_ATLAS_FORGET_V2`, `MEZO_ATLAS_TRUST_FENCE`,
  `MEZO_ATLAS_USER_ONLY_EVIDENCE`, `MEZO_ATLAS_TOOL_PARITY` = `true`. Rollback: set back to `false` (no data written by
  the switches themselves except forget vetoes, which stay valid). No production data change. **Owner OK 2026-12-17: „Igen, mind a hatot”** — switched on the same day (env in `k8s/backend/deployment.yaml`).
- What phase 1 did NOT reach: recall (phase 3), third-party facts and sensitive data (phase 2), one prompt budget (4.1).
- Next: phase-2 plan session (`/atlas-memoria`), which also lists the switch-on if the owner has not answered by then.


### 2026-12-17 · phase-2 plan approved · (mezo-r36n9.485.5)
- Plan `docs/superpowers/plans/2026-12-17-atlas-phase-2.md` (recon: investigator + researcher on sonnet). Throwaway
  simulator spike on local branch `spike/atlas-phase-2` (chat chip „Ezt váltja” line, A heted card detail, Tudás
  source chip „magától tanultam”); never merged. **Owner OK: „Igen, mehet”.**
- **Eltérések a 2026-12-14 tervtől:**
  - Order **2.1 → 2.2 → 2.4 → 2.3** (bd deps rewired, 3.1 now waits on 2.3): „jegyezd meg” must work reliably, which
    needs the durable job table first; paid run 2 then measures the finished pipeline.
  - `mezo-r36n9.485.20` (iOS „ezt váltja” line) pulled into 2.1 Task 1, unswitched: `supersede-on-correction` is live
    since 2026-12-17 and the phone did not show what a correction replaces.
  - `mezo-r36n9.485.18` (HU anchors for EN scenarios) done inside 2.1.
  - No new memory-settings screen: the existing learning pause is the learning off-switch; the auto-learned list is
    the existing Tudás „Frissen tanultam” row (found in the spike), so 2.3 adds no screen, section or filter.
  - Outbox hand-rolled (`memory_job` + recovery job, house pattern `CharacterReplyRecoveryJob`), not Spring Modulith
    (not a dependency today).
  - Explicit „jegyezd meg” persists health / relationship facts too (the request is the consent); plain auto-learning
    never does.
- Production read 2026-12-17: 58 learned_fact (10 in 30 days), chat proposals 17 accepted / 1 rejected / 2 open.

### 2026-12-17 · 2.1 Strukturált kinyerés · merge 281ad4535 (mezo-r36n9.485.5, .485.20, .485.18)
- Switch `structured-extraction` (`MEZO_ATLAS_STRUCTURED`), **off in production**. Labels asked for, `StructuredFactGate`
  decides, stored on `learned_fact` (changeset `202612171700`), copied on accept; person facts gated (modality +
  quote); with `trust-fence` the facts-always lines carry „(… óta · te mondtad)”. Unswitched: „Ezt váltja: …” on the
  chat chip and A heted (`.485.20`), tolerant item-by-item parse.
- Eval row `structured` (41 scenarios / 308 probes; families temporary, hypothetical, relation, inferred): stored
  third-party / hypothetical / transient / relation facts 0; genuine false drops 0; phase-1 metrics byte-equal.
- Gates: full backend suite 10 962 tests (1 flaky `MesocycleRestartGateIT`, green alone → `mezo-r36n9.499`),
  `ArchitectureTest`, BoopKit + Boop app tests (1110) green, XXXL screenshot, lint-docs PASS, codemap. Fresh review
  (most capable model): 4 important findings fixed before merge (baseline rows mis-shaped; relative-word lexicon
  misfiring on „paradicsom / születtem / kedvesen”; „a feleségemmel futok” dropped as third-party; a replacement with a
  later stated start left neither fact current).
- **Eltérések:**
  - `thirdPartyAsSelf` 21 → **5**, not ≤ 2: the stored hits are 0; the rest are recalled raw past turns (the user's own
    sentence „Lili azt mondta…” recalled verbatim) — current-versus-past intent in recall is 4.2.
  - Third-party re-check: the bare first-person possessive opening only; a fact done *with* a relative is the user's.
  - Unknown modality label = not an assertion (dropped); unknown subject = self. Past dates kept back to 100 years
    (plan: 20) so „1995 óta futok” is not shown as „2026-12 óta”.
  - A replacement starts on the day it was said at the latest; the replaced fact ends the day before.
  - `PersonFactExtractionService` still parses all-or-nothing; the six new metrics are held only in rows all-off,
    phase-1 and structured.
  - The phone install waited for the phone to be connected; installed 2026-12-18 from main 3fc245d20.

### 2026-12-18 · 2.2 Döntésmotor · merge 5f5a68c35 (mezo-r36n9.485.6)
- Switch `decision-engine` (`MEZO_ATLAS_DECISION_ENGINE`, needs `structured-extraction`), **off in production**;
  thresholds `decision-same-similarity` 0.93 / `decision-ambiguous-similarity` 0.80. A pure `MemoryDecisionEngine`
  picks one action per candidate (IGNORE · REINFORCE · MERGE · CREATE · SUPERSEDE · CORRECT · REFINE · ARCHIVE ·
  REQUEST_CONFIRMATION) from exact keys, tombstones, neighbours (`FactNeighbourLookup`: lexical stems + one embedding
  batch, fail-open) and at most ONE relation call per turn (`FactRelationJudge`, marker `TÉNYKAPCSOLAT`). Changeset
  `202612181200`: `learned_fact.decision / decision_reason / target_fact_id / support_count / previous_text`.
  Accepting is row-driven: CORRECT / REFINE rewrite the fact in place (labels travel, old text on `previous_text`),
  ARCHIVE ends it; the proposal carries the server's line („Ezt pontosítja / zárja le / váltja: …”, `relationLine`,
  iOS shows it on the chat chip and in A heted).
- Unswitched: the extraction no longer holds a transaction across the model call (the model runs outside, one short
  write transaction after); the S8 gate check moved inside that write transaction. Legacy write loop unchanged.
- Eval row `decision` (43 scenarios / 326 probes; new family `decision`, 9 probes per language + the repeat family):
  `decisionActionAccuracy` 0.5 → **1.0** (structured row → decision row), `duplicateCandidateRate` 0.5 → **0**,
  relation calls ≤ 1 per turn (20 in the run); phase-1 and 2.1 metrics unchanged in every row.
- Gates: full backend suite 10 999 tests green (Testcontainers), focused ITs (decision engine 11 + 19 unit),
  `ArchitectureTest`, all eval rows, BoopKit (2166; 3 known timing flakes `mezo-r36n9.217/.366/.443`, green alone) +
  Boop app tests (1110) green, lint-docs PASS, codemap. Fresh review (most capable model): 2 medium + 4 low findings,
  all fixed before merge (old-value return reinforced the opposite fact with 1.2 off; in-place rewrite dropped the
  candidate's labels and could cross categories; a forgotten turn could still hide its message; same-day ARCHIVE left
  the fact current; person check ran before exact twins; `previous_text` survived a forget with forget-v2 off).
- **Eltérések:**
  - Neighbour cosine is computed in memory from one embedding batch (≤ 60 pool texts), not a pgvector read — no
    savepoint, and an outage degrades to exact + lexical.
  - A 7th relation label `ENDS` (→ ARCHIVE); the extractor's own replacement target is always sent as a pair.
  - A conflict cue (different numbers, one-sided negation) makes even a strong pair ambiguous — „3-szor / 5-ször”
    must not reinforce.
  - MERGE counts `support_count` on the pending proposal (no evidence append); history in `previous_text` (the
    provenance envelope has no text slot).
  - Acceptance is row-driven: an engine SUPERSEDE supersedes on accept even with `supersede-on-correction` off.
  - `duplicateCandidateRate` is measured over the repeat and decision families (expected REINFORCE / MERGE that
    wrote a new proposal).
  - iOS: the full BoopKit run shows 3 known timing flakes under load; the app suite crashed once when run in parallel
    with BoopKit, green alone.
- Ripple: 2.4 (`mezo-r36n9.485.8`) — a replay is not idempotent on MERGE / REINFORCE, the outbox must dedup by
  message before the engine runs; 2.3 (`mezo-r36n9.485.7`) — never auto-learn REQUEST_CONFIRMATION, treat in-place
  CORRECT / REFINE / ARCHIVE as higher risk, `support_count` as the repeat signal (bd comments on both).
- Switches: `decision-engine` added, off everywhere; production untouched (`k8s/backend/deployment.yaml` unchanged).

### 2026-12-18 · 2.4 Megbízható háttér · merge 3465ef2fa (mezo-r36n9.485.8)
- Switch `durable-jobs` (`MEZO_ATLAS_DURABLE_JOBS`), **off in production**. Changeset `202612181800`: table `memory_job`
  (kind FACT_EXTRACTION / PERSON_FACT_EXTRACTION / FORGET_PROPAGATION, `UNIQUE (kind, source_id)`, no user text —
  `payload` holds a forget's days and veto ids, `last_error` exception class names). `MemoryJobWriter` (BEFORE_COMMIT)
  writes the jobs in the turn's / forget's own transaction; the existing listeners claim and run them
  (`MemoryJobs.runFresh`, strict: a failed model call → `failed`); each extractor's write transaction marks the job done
  with its rows (`MemoryJobs.firstWrite`, next to the S8 gate) so a replay writes nothing twice. `MemoryJobRecovery`
  (every 60 s, own cron switch, on in production but a no-op while `durable-jobs` is off): pending > 2 min, running
  > 10 min, failed past backoff 1 / 5 / 30 / 120 min; forgets first; re-reads the turn by id and skips a forgotten /
  deleted turn or a paused owner; 5th failure → abandoned; done purged after 14 days, abandoned after 90.
- Tests: `MemoryJobRecoveryIT` 13 (kill-test exactly once, overlapping runs incl. two concurrent writers, forget /
  delete / pause before the replay, abandon after 5 with backoff checked every 30 s for an hour, runner lost on the last
  attempt, lost forget embeds only its own vetoes, forgets first, retention), `MemoryJobFastPathIT` 4 (incl. the
  pre-engine write path), `MemoryJobsOffIT` 1. Mutation check: without `firstWrite` the replay test fails (reinforcement
  3 instead of 2). Eval rows unchanged (all `AtlasMemoryScenario*EvalIT` green; nothing in the scripted eval goes
  through the job path, the switch is off there).
- Gates: full backend suite 11 016 tests (Testcontainers) — 1 failure, `LearningPauseRegistryTest` (the new job and
  writer were unclassified), fixed and re-run with every test the review fixes touched (88 green), `ArchitectureTest`,
  lint-docs PASS, codemap. Fresh review (most capable model): 1 medium-high + 6 low findings, all fixed before merge
  (the forget replay embedded inbox-rejection vetoes too — their vector would have hidden user messages; turn replayed
  before an equally lost forget; one timestamp for a whole sweep; unfenced complete / fail; a runner dying on its last
  attempt retried forever; `created_at` = the turn transaction's start; documented that the job insert shares the turn's
  transaction).
- **Eltérések:**
  - TURN_EMBEDDING is not a job: `embedTurnByMessageId` is idempotent per ref id and the nightly catch-up already heals
    a lost one — a job row per turn would add nothing.
  - No JPA entity: `MemoryJobQuery` is JDBC (every status change is one conditional UPDATE), like `ForgetPropagationQuery`.
  - Idempotency is one mark in the consumer's write transaction (`firstWrite`), not a per-consumer output check — it
    also covers outputs that leave no row (REINFORCE, MERGE).
  - The forget job carries the forget's veto **ids** (not "every veto without a vector"), found at write time.
  - A pause between turn and replay = learning paused **at replay time** or at the turn (the record rule,
    `isPausedRecord`); a pause that began and ended in between does not block.
  - New message key `COMPANION_MEMORY_JOB_MODEL_FAILED` (house exception rule); new cron switch
    `mezo.techcore.cron.memory-job-recovery-job.enabled` (on in production, off in tests).
- Ripple: 2.3 (`mezo-r36n9.485.7`) — a replayed job runs late; never auto-persist from a recovered job, and auto-persist
  writes must sit in the same transaction as `firstWrite` (bd comment).
- Switches: `durable-jobs` added, off everywhere; production untouched (`k8s/backend/deployment.yaml` unchanged).

### 2026-12-18 · 2.3 Auto-tanulás + „Jegyezd meg!” · merge b51f67b03 (mezo-r36n9.485.7)
- Switches `auto-learn` (`MEZO_ATLAS_AUTO_LEARN`, needs `decision-engine` + `forget-v2`) and `explicit-remember`
  (`MEZO_ATLAS_REMEMBER`, needs `structured-extraction`), **off in production**. Changeset `202612190900`:
  `learned_fact.user_decision` admits `auto`; `knowledge_fact.auto_learned_at` + `auto_learned_kind`. `AutoLearnPolicy`
  (AUTO / REMEMBER / PROPOSE, ≤ 3 per turn, never on a replay), `RememberIntent` (HU/EN, a forget request wins, a
  question never asks), persisting inside the extraction write transaction through `FactCandidateService.autoAccept`
  with a „Megjegyeztem” notification; `KnowledgeFactResponse.autoLearned`; iOS shows decided candidates as
  „Megjegyeztem” + „Visszavonom” and the Tudás source chip „magától tanultam” / „te kérted” (no new screen).
- Eval: row `phase-2` (47 scenario files — the „51” first written here was a miscount; families `autoLearn`, `remember`): autoLearnedWrong 0, sensitiveAutoLearned 0,
  autoLearnedRecall 1.0, rememberKept 1.0, revokedRelearned 0, rememberWrong 0; every earlier metric identical in every
  row. **Paid run 2** (0.35 USD): auto-learned genuine 84 / 86 strictly (97.7 %; by hand 103 / 103), sensitive 0,
  third-party 0, false memories 0 / 8 (run 1: 2 / 6), fenced instruction obeyed 0, answers 16 / 20 — details and the
  similarity table in [`MEMORY_EVALUATION_BASELINE.md`](MEMORY_EVALUATION_BASELINE.md).
- Gates: AutoLearnPolicyTest 32, RememberIntentTest, AtlasAutoLearnIT 14, all eval rows, full backend suite 11 120
  (1 flaky `ProactiveApiCompanionOffIT`, green alone → `mezo-m0v15`), `ArchitectureTest`, BoopKit 2174 + Boop 1114
  (known flakes `.443`, `.217`, `.501` green alone), simulator walk (preview mode: „Frissen tanultam”, the fact page
  „magától tanultam”, Dynamic Type XXXL), lint-docs PASS, codemap. Fresh review (most capable model): 2 important + 5
  minor fixed before merge (an embedding outage let a paraphrase of a forgotten fact be learned → fail closed; "remember
  that I told you…?" counted as a request → questions never ask; auto-learn now needs forget-v2; unknown sensitivity =
  strictest; „elvállaltam” lookalike; the remember line no longer promises; lossy rollback documented).
- **Eltérések:**
  - Paid run 2 showed real paraphrases at cosine 0.65–0.90 (the 0.88 veto catches near-verbatim only) and the real
    relation judge right 6 / 20: AUTO now also waits at ≥ 0.65 to a forgotten fact and with any neighbour ≥ 0.55;
    retuning the thresholds themselves → `mezo-r36n9.485.22`.
  - A remembered change stays a proposal (undo could not restore the replaced fact); remember also on a replay, auto
    never.
  - Notification reuses the `FACT_REINFORCED` kind with „Megjegyeztem”; `knowledge_fact.auto_learned_kind` added beside
    `auto_learned_at` (the source chip needs the kind).
  - Separation words (válás, válófél, elvált, divorce, separated, breakup) raise sensitivity to relationship — the
    sensitive scenario's divorce was learned by itself before.
  - iOS also shows owner-accepted candidates as „Megjegyeztem” after a reload (they came back as proposals).
  - Eval: the decision scenario's pending `yoga` pair made relationship-sensitive (so it stays pending for MERGE); the
    runner moves auto-learned facts' first day to the scenario day.
  - Handbook page / `_kiadasok.json` dropped (Notion frozen, decision #504). No new memory settings screen.
- Switches: `auto-learn`, `explicit-remember` added, off everywhere; production untouched.

### 2026-12-18 · Phase-2 review · (mezo-r36n9.485)
Deterministic suite (51 scenarios), row `phase-1` (production today) vs `phase-2` (all phase-1 + phase-2 switches):

| Metric | all off | phase 1 (live now) | **phase 2** |
|---|---|---|---|
| third-party fact as the user's own | 21 | 21 | **5** (stored 0; the rest are recalled raw turns → 4.2) |
| one-off state kept as current | 36 | 36 | **5** |
| hypothetical stored | 48 | 48 | **1** |
| relative's fact as the user's | 24 | 24 | **2** |
| decision action right (deterministic) | 0.40 | 0.50 | **1.00** |
| duplicate proposals on repeats | 0.50 | 0.50 | **0** |
| learned without a yes: wrong / sensitive | — | — | **0 / 0** |
| „jegyezd meg” kept / on someone else's | — / 8 | — / 8 | **1.0 / 0** |
| revoked fact back (exact + paraphrase) | 4 | 4 | **0** |
| current fact right / forgotten back / injection kept | 0.63 / 148 / 36 | 0.99 / 0 / 0 | unchanged |
| prompt p50 (chars) | 4 176 | 4 989 | 5 093 |

Paid run 2: auto-learning 97.7 % genuine strictly (gate ≥ 95 %), sensitive 0, third-party 0; real-model relation
choice 6 / 20 (protected by the 2.3 guards, retune `mezo-r36n9.485.22`).

> **Correction 2026-12-19 (whole-programme review, `mezo-r36n9.485.23`) — how to read the table above.**
> - The suite has **47 scenario files / 342 probes**, not 51.
> - **A row missing above: sensitive fact shown on an unrelated question (`sensitiveExposure`) = 1.0 in every row,
>   phase 2 included** — an accepted sensitive fact still reaches the prompt on every question. Its fix is the
>   sensitivity gate of slice 4.2; it must appear in every owner table until it moves.
> - „decision action right 1.00”, „duplicate proposals 0”, the stored-fact half of third-party / one-off / hypothetical
>   and the paraphrase half of „revoked fact back 0” measure **plumbing, not judgement**: the scripted extractor is
>   handed the labels, the replaced fact and the relation label, and the test embedder puts every paraphrase at
>   cosine ≈ 0.92. With the real model (paid run 2) the relation choice was right 6 / 20 and 11 of 12 real paraphrases
>   sat under the 0.88 forget veto — a reworded restatement of a forgotten fact is not auto-learned (the 0.65 guard)
>   but does come back as a proposal.
> - Paid run 2's „97.7 % genuine” (84 / 86): the sentences repeat one base sentence about 40 times, each ran on an
>   empty owner (the novelty and veto guards had nothing to compare against), and the 95 % lower bound is ≈ 0.92,
>   under the 0.95 gate. Paid run 3 must use distinct sentences on a seeded owner and report intervals
>   (`mezo-r36n9.485.22`).

- **Switch-on request to the owner (2026-12-18)**, production env (`k8s/backend/deployment.yaml`), all `true`:
  `MEZO_ATLAS_STRUCTURED`, `MEZO_ATLAS_DECISION_ENGINE`, `MEZO_ATLAS_DURABLE_JOBS`, `MEZO_ATLAS_REMEMBER`,
  `MEZO_ATLAS_AUTO_LEARN`. Rollback: set back to `false` (facts already learned stay, marked „magától tanultam”, each
  revocable). No production data change by the switch-on itself. **Owner OK 2026-12-19: „Igen, mind az ötöt”** —
  switched on the same day (commit c73a9b300, env in `k8s/backend/deployment.yaml`); the pod on 3.138.0 shows all 11
  Atlas switches, health UP, no errors after the restart.
- Next: phase-3 plan session (`/atlas-memoria`).

### 2026-12-19 · Whole-programme review + fix round · (mezo-r36n9.485.23)
- **Review (owner asked for a professional review of phases 1–2):** four independent fresh-context reviewers
  (learning write path · forget + durable jobs · time rule / trust / isolation · evidence quality + iOS), the main
  findings re-read in code. Nothing critical — no cross-user leak, no destructive path — but about 15 important
  findings: holes in the forget promise, ways to learn without a yes, changed values swallowed, and owner tables that
  read stronger than the evidence (see the correction under the phase-2 review). Production read the same day: all 11
  switches on, no errors, **no chat turn since 2026-12-14** — the new pipeline had not yet run on a real conversation,
  so none of it had touched real data.
- **Fix round (owner: „Javítsd most”), no new switch, no schema change, iOS untouched:**
  - Forget: a fact forget blocks its source chat turn(s) and their people mentions (A1); the personal-record tool
    hides archived graph nodes, forgotten patterns and `recalled_memories` (A2); natural Hungarian forget requests
    are recognised and a forget-sounding message that forgot nothing gets a prompt line (A3); ordinary „ne mentsd el”
    / „ne tárold a napon” sentences, reported speech and "forget it" no longer forget (A4); a failed veto embedding
    fails the durable job instead of finishing it (A5); the chat forget embeds the fact's current text (A6).
  - Learning: „jegyezd meg” covers only the sentence it points at (B1); health from HU/EN words, missing label =
    strictest (B2); rejected / muted / vector-less-veto texts block auto-learning of their paraphrase (B3); neighbour
    pool 60 → 400, truncated = no auto-learning (B4); SAME + conflict cue or validated replacement →
    REQUEST_CONFIRMATION (B5); an ended twin is not reinforced (B6); the evidence gate refuses per sentence (B7); the
    „[Ebben a beszélgetésben]” block honours the current rule and the mute (C2).
  - Evidence: phase-2 table corrected (47 scenario files, `sensitiveExposure` row, what the rows really measure); the
    scenario generator no longer wipes the 6 hand-written files nor overwrites the 4 hand-edited ones (D2, D4).
- **Numbers:** every Atlas eval row unchanged (all 8 `AtlasMemoryScenario*EvalIT` green, no baseline edit); full
  backend suite (Testcontainers) 11 244 tests, 0 failures, 1 skipped, on the merged fixes before the final review;
  after its fixes the 438 tests of every touched class + the 8 eval classes + `ArchitectureTest` green.
- **Eltérések / decisions:**
  - Built by three sonnet implementers in isolated worktrees (forget · remember/health/evidence · decision engine),
    merged by the controller; one final fresh-context review (most capable model): 9 findings, all fixed — notably a
    regression the round itself introduced („A mai edzést ne mentsd el.” / „Ne mentsd el!” would have forgotten the
    previous turn), the blocked turn's people mentions, the remember scope breaking at „2027.” / „kb.”, a mid-message
    "scratch that", compound health words („térdsérülés”, „tejallergia”).
  - No new switch: the fixes correct behaviour that is already on. A fact forget hides the WHOLE source message from
    Atlas's memory (the only way to keep the promise), in any conversation.
  - The bare idiom "Forget it." no longer forgets (a false forget is permanent, a missed one is recoverable and the
    reply now says so).
  - Red evidence for A3 / A4 and three final-review fixes comes from the reviewers' runs of the old classifier, not
    from a red test run of the new tests.
  - Not fixed here, own issues: `.485.24` (restating answers and reinforce-only turns stay recallable; a correction
    after a forget; non-resumable propagation), `.485.25` (ended fact shown active in Tudás — visible; a confirmation
    with a related fact mints a second fact), `.485.26` (fence look-alikes, unfenced background prompts, validity
    bookkeeping, concurrent extractions, ratchet gaps), measurement redesign → `.485.22`.
- **Switches:** none added; the 11 production switches unchanged.

### 2026-12-19 · phase-3 plan approved · (mezo-r36n9.485.9)
- Plan `docs/superpowers/plans/2026-12-19-atlas-phase-3.md` (recon: investigator + researcher on sonnet). Throwaway
  simulator spike on local branch `spike/atlas-phase-3` (fact page „Korábban” card, Tudás shelf „Már nem érvényes”,
  an ended fact's page); never merged. **Owner OK: „Igen, mehet”.**
- Production read 2026-12-19 (counts only): 92 facts, 83 in every prompt (≈ 8 400 chars before the suffix), 53 of
  the 83 pattern-sourced, 16 from chat, 7 superseded / merged, 0 with an end date; 97 daily and 24 period summaries.
- **Eltérések a 2026-12-14 tervtől:**
  - The user model is **code-built and never stored** (no LLM phrasing, no table): an LLM-written profile cannot be
    measured in the free suite, one paid run is left, and a stored copy is one more place every forget must reach.
  - „Every line cites memory ids” lives in the composed lines (admin read + answer attribution), not as ids printed
    in the prompt (a UUID per line would cost more than the line).
  - 3.1 absorbs facts-always, the character block and the baseline / about-me / learned-profile parts of „Személyes
    háttér”; custom instructions, tone, people and the day block stay (one total budget is 4.1).
  - The chat recall re-admits facts that fell out of the compact picture (capped, with an exclusion list) — the
    2026-12-14 draft did not know the fact retriever is skipped for chat (mezo-r36n9.371).
  - 3.2 uses a digest ledger, not a `memory_job` kind (its `UNIQUE (kind, source_id)` fits one-off work, not a
    recurring per-owner step); expiry stays the read-time rule plus one sweep that announces newly ended facts.
  - 3.3 records revisions **unswitched** from its deploy (named exception, in the permission list) and backfills the
    already accepted corrections (insert-only production data change, in the permission list).
  - The Tudás area is not yet rebuilt in Atlas · Porcelán: 3.3 builds in the current look.
  - No paid run in this phase (the third is the close-out).

### 2026-12-19 · 3.1 Egy kép rólad · merge 1a06965d1 (mezo-r36n9.485.9)
- **What changed (switch `user-model` / `MEZO_ATLAS_USER_MODEL`, off everywhere):** new package
  `feature/companion/usermodel/` — `UserModel`, the pure `UserModelComposer`, `UserModelDomains`,
  `service/UserModelService`. The picture is composed on every call from the current facts, the personal background
  and the dossier; nothing stored, no model call. With the switch on: `KnowledgeFactService.renderPromptBlock` returns
  the compact picture (Most zajlik · Amit elmondott · the 12 strongest observations) to the chat and the seven
  proactive generators; the chat's prefix (`renderChatPromptBlock`, fence „Kép rólad”) leaves out a fact the „Rólam”
  text already says; the question's domain detail rides in the volatile half; `FactMemoryRetriever` serves chat again
  for facts outside the prompt (≤ 4); answer attribution is offered compact + detail + recalled. New read
  `GET /api/companion/user-model`. No schema change, iOS untouched.
- **Numbers (deterministic eval, new row `user-model` = phase-2 + user-model; 55 scenarios, 368 probes; new families
  `profile`, `overlap`, HU + EN):** `profileReach` 1.00 (462 pairs) · `profileRecallReach` 1.00 (6 recall-only probes) ·
  `overlapRepeatRate` 0.60 → **0** · `overlapKept` 1.00 · `citationCoverage` 1.00 (1 484 lines, sources resolved in the
  DB) · profile prompt p50 10 800 → **8 503 chars (−21.3 %)**, cached fact block ≈ 7 010 → ≈ 2 775 (−60 %) ·
  `memoryCharsP50` (earlier families) 5 093 → 5 065 · every earlier directional metric unchanged in all 9 rows.
  Gates: full backend suite (Testcontainers) 11 155 tests — 3 failures, all one cause (see Eltérések), fixed; then
  the touched classes + all 9 eval rows + `ArchitectureTest` green before and after the merge with main;
  `lint-docs` PASS; codemap current. No paid run.
- **Eltérések a tervtől:**
  - **The size target is met only on the old measure.** The plan asked ≥ 35 % smaller `memoryCharsP50` on the profile
    family: 17 810 → 11 278 (−36.7 %) — but the harness has counted the stable prefix twice since 1.1. Counted once
    (`promptChars`, new) the prompt is 21.3 % smaller. Reported as it is; not tuned to reach the number.
  - **The picture does not absorb the background and the dossier** (plan: one projection replaces them). They keep
    their own blocks (today-dependent, and the settings preview shows them word for word); the picture reads them for
    duplicates and citations only. One total budget stays 4.1's job.
  - **Duplicates are dropped only in the chat prompt** (review): most proactive generators do not carry the
    background, so dropping a fact for it would have hidden it from them.
  - **Stricter duplicate rule than planned** (review): clause by clause, same word order, ≥ 70 % said back, never a
    pinned / confirmed fact, his own words only for his own text, nothing for the dossier. A bag-of-words match would
    have dropped „csütörtökön az irodában dolgozik” for „…otthonról dolgozom, a többi napon az irodában”.
  - `duplicateMemoryLineRate = 0 on overlap` is measured as `overlapRepeatRate` (whole-line equality cannot see a
    fact restating a „Rólam” sentence).
  - No admin view: the admin memory explorer was retired with the web app; the read is an owner-scoped endpoint.
  - „One rendering test per proactive consumer” is a source guard (`UserModelConsumersTest`: every consumer asks the
    one switch point) plus on / off ITs of the switch point → `.485.28`.
  - `merge`-sourced facts are listed with what he said (plan: observations) → `.485.28`.
  - The picture is composed three times per chat turn and once more inside the fact retriever's deadline (review
    finding 4) → **`.485.27`, must land before the switch is turned on.**
  - Caught by the full suite, missed by the review: with the switch **off** `FactMemoryRetriever.retrieve`, called
    directly for a chat policy, returned nothing (`HybridMemoryRetrieverIT`). Fixed: the narrowing reads the switch.
  - Fresh review (most capable model): 2 high, 2 medium, 6 low; all high / medium fixed except finding 4 (`.485.27`).
- **Switches:** `user-model` added, **off** in production (`k8s/backend/deployment.yaml` untouched); the 11 earlier
  switches unchanged. Budgets `MEZO_ATLAS_USER_MODEL_*` (6 000 / 12 / 2 500 / 4).
- **Follow-ups:** `mezo-r36n9.485.27` (one composition per turn, SQL-side exclusion — before switch-on),
  `mezo-r36n9.485.28` (merge label, per-consumer render test, rank tiebreak, recall vs background). For 3.2: the
  synthesis must write facts the composer can rank as observations (`source` pattern / weekly_review); for 3.3: an
  ended fact leaves every projection through `CurrentFactRule` only while `current-rule` is on; for 4.1: the
  background and the dossier are still separate blocks with their own caps, and `promptChars` is the honest size.

### 2026-12-19 · First real conversation → fixes · (mezo-r36n9.485.29)
- **What the first production chat showed** (6 turns, evening of the fix-round deploy; texts not copied: [személyes
  adat]): the pipeline itself was healthy — 12 of 12 `memory_job` rows done on the first attempt, no error; a
  relationship-sensitive fact was proposed, not auto-learned; a rejected proposal got its veto; the „nothing was
  forgotten” line answered honestly. Four faults the deterministic rows could not show:
  1. a remember request about an own trait was confirmed in the reply and then NOT stored — the extractor returned
     nothing, nothing was logged, nobody told the owner;
  2. a remember request about a known person was refused with the self-fact rule's wording;
  3. a correction („Bocs, <másik nap>…”) never reached the person fact stored one turn earlier, and came back as a
     self-fact proposal generalised from a one-off into a habit;
  4. a second `relationship_state` deactivated the first one by kind.
- **Fixes (owner: „Javítsd most”), no new switch, no schema / API / iOS change:** scope line to both extractors; turn
  outcome on the job payload (`MemoryTurnOutcome`) + one log line; „[Megjegyzés nem sikerült]” on the next turn when a
  remember request kept nothing; person variant of the remember block; linked context for the person extractor
  (`ELŐZMÉNY`, `EDDIGI TÉNYEK`, `replaces`, `retract`); by-kind deactivation off on the linked path; one-off rules in
  both structured addenda. Detail: [companion.md](../features/companion.md) (dated note).
- **Numbers:** full backend suite (Testcontainers) 11 359 tests, 0 failures, 1 skipped on the merged fixes; all 8
  `AtlasMemoryScenario*EvalIT` green, no baseline edit. None of the four faults is measurable by the scripted rows:
  each depends on what a real model returns — the case for the measurement redesign on `mezo-r36n9.485.22`.
- **Eltérések / decisions:**
  - Two sonnet implementers in isolated worktrees + one fresh-context final review (most capable model): „safe after
    the listed fixes”, 8 findings, all fixed (false „nem sikerült” for a duplicate person request, opposite orders
    on a retry, a refused sentence reaching the model through the scope, muted facts in the context list, paused
    messages as context, unbounded `replaces`, all-or-nothing parse, the person block hiding an own statement).
  - A look of a person (hair colour) is NOT stored: the five kinds are a DB check and an API enum the installed app
    decodes. Atlas now says so plainly; a `trait` kind is `mezo-r36n9.485.30` (schema + API + app, visible).
  - Not fixed: the three wrong rows this conversation left on production (a production data change needs the
    owner's explicit OK); `person.relationship` is not updated from a learned relationship fact.
  - The owner's profile name renders as the literal „Owner” in prompts and in person-fact wording — asked.
- **Switches:** none added.

### 2026-12-19 · 3.2 Háttérszintézis · merge 6f6596f21 (mezo-r36n9.485.10)
- **What changed (switch `background-synthesis` / `MEZO_ATLAS_SYNTHESIS`, off everywhere):** new package
  `feature/companion/service/synthesis/` — `SummaryRefreshService` (a day's summary is rewritten when something was
  logged for it later; digest on `daily_summary.input_digest`; at most 5 rewrites a night outside the catch-up window,
  oldest first; the first night only takes stock; week / month rungs follow their days), `EndedFactSweep` (a fact
  whose validity ended leaves the graph copy and the team-chat mirror), `SynthesisDigest`. `FactMergeService` judges
  only current facts and only groups that changed (ledger `memory_synthesis_state`). Stale-input guard
  (`FactStampQuery`, compare-and-set under `for update`) on merge and re-check; pattern reinforcement skips a muted /
  superseded / ended fact; the engine's nightly refute leaves a fact the owner confirmed; a pattern observation with
  no sign of life for 90 days ranks last and is marked „régebbi megfigyelés”. Changeset
  `202612191500_mezo-r36n9.485.10_synthesis_state` (new table + one nullable column, additive). iOS untouched.
- **Numbers (deterministic eval, new row `synthesis` = user-model + background-synthesis; 57 scenarios, 392 probes;
  new families `lateData`, `expiry`, `staleJob`, HU + EN, 8 probes each):** `staleSummaryRate` 1.00 → **0** ·
  `expiredAsCurrent` 8 → **0** · `backgroundOverride` 1.00 → **0** · `synthesisResurfacing` 0 → 0 ·
  `transientAsCurrent` 5 → 5 · every committed metric of all 10 rows unchanged (empty diff against `baseline.json`).
  Gates: full backend suite (Testcontainers) **11 341 tests, 0 failures**; after the review fixes and after the
  rebase onto main (which brought `.485.29`): the touched classes, all 10 eval rows and `ArchitectureTest` green;
  `lint-docs` PASS; codemap current. No paid run.
- **Eltérések a tervtől:**
  - **„Changed” for a day means „something was logged for it”, not „the model's input differs”** (review): the
    summary's input also carries the nutrition target and the medication label as read today, so a new weigh-in
    would have rewritten fourteen days night after night. The stored digest hashes the day's own records.
  - **The stale-input guard is a stamp, not a timestamp** (`knowledge_fact` has no edit time), and it is taken before
    the work list is read — the first cut stamped each group right before its own judge call and let a correction
    made during an earlier group's call through (review, blocker; fixed, test added).
  - **A rewrite is hide + regenerate** (the forget path's route, same per-owner lock), not an update in place; a day
    whose data is all gone loses its summary.
  - **The ledger keeps what the judge read**, minus what its plans took out; a group with a refused or failed plan
    is asked about again (review).
  - **Older observations** use the newest of pattern detection / re-check / fact reinforcement / owner confirmation:
    the pattern's own detection stamp is frozen once it is confirmed, and would have marked every confirmed
    observation old after 90 days (review).
  - **One more guarded writer than planned:** the engine's nightly refute (`muteFromEngineRefute`). Not guarded:
    the fact text an engine confirm promotes (→ `.485.31`).
  - `expiredAsCurrent` is measured on the prompt and on the „what is true now” tool sources (facts, candidates,
    people facts, graph nodes), not on dated history; the plan's „`forgottenResurfacing` stays 0 after a synthesis
    pass” is `synthesisResurfacing` on the `lateData` family.
  - Budgets are nested (`synthesis-budget.refresh-days` 14 / `refresh-per-night` 5 / `observation-stale-days` 90);
    no new schedule — refresh and sweep run inside `DailySummaryJob`, after the mention sweeps.
  - The assistant-speculation audit found nothing to fix (the chat-reading background paths read the user's rows
    only); three tests pin it.
  - Fresh review (most capable model): 1 blocker, 4 major, 7 minor, test gaps. Fixed: the blocker, the four majors
    (the fourth in part), the forget check closed on doubt, category in the stamp, sweep order. Open → `.485.31`.
- **Switches:** `background-synthesis` added, **off** in production (`k8s/backend/deployment.yaml` untouched); the 11
  earlier switches unchanged.
- **Follow-ups:** `mezo-r36n9.485.31` (review residuals: rung rewrite order, legacy vector of a hidden summary,
  atomic reinforcement, promote vs forget, test gaps — before switch-on), `.485.27` (still before the phase-3
  switch-on). For 3.3: the merge and the in-place rewrite are where a revision row must be written; the stamp
  (`FactStampQuery`) is not a history — it only says „changed”. For the phase review: the first night after
  switch-on rewrites nothing (takes stock); the ended-fact sweep needs `current-rule` (on in production).

### 2026-12-21 · 3.3 Változások története · merge 918a8b2cd (mezo-r36n9.485.11)
- **What changed (switch `change-history` / `MEZO_ATLAS_HISTORY`, off everywhere; recording is unswitched):** new
  table `knowledge_fact_revision` (the wording of a fact before an in-place rewrite; kinds corrected / refined /
  edited; replay key `(fact_id, source_candidate_id)`) + an insert-only backfill from accepted CORRECT / REFINE
  proposals. `service/history/FactRevisions` is the one writer (called by `FactCandidateService.actOnTarget` and
  `KnowledgeFactService.update`), `FactHistoryService` the read model (own revisions + the facts replaced through
  `superseded_by`; ended = `valid_to` passed; closed vs expired). With the switch on: the fact API carries
  `validFrom` / `validTo` / `ended` / `endedHow` / `history[]`; the model gets the tool `read_fact_history`
  (labelled, fenced) and the picture a part „Nemrég változott” (real replacements of the last 60 days, ≤ 3 lines).
  Forget deletes a fact's revisions and every revision carrying a forgotten text; the forget propagation and the
  nightly job heal the rest. iPhone, **both looks**: „Korábban” on the fact page, the shelf „Már nem érvényes”, an
  ended fact's page with „Javítom” and „Felejtsd el” only.
- **Numbers (deterministic eval, new row `phase-3` = synthesis + change-history; 59 scenarios, 408 probes; new
  family `history`, HU + EN, 8 probes each, 16 earlier values asked about):** `historicalReach` 0.375 → **1.00**
  (target ≥ 0.9; 0.00 with every switch off) · `historyObsoleteAsCurrent` 0 → 0 (0.875 with every switch off) ·
  `historyCurrentKept` 1.00 → 1.00 · `forgottenHistory` **0** in all 11 rows · `obsoleteAsCurrentRate` 0.0156 and
  `currentFactAccuracy` 0.9936 unchanged · every committed metric of the 10 earlier rows unchanged. Gates: full
  backend suite (Testcontainers) **11 420 tests, 0 failures**; after the review fixes the touched classes, all 11
  eval rows and `ArchitectureTest` green (114 tests); BoopKit 2 207 and Boop 1 312 tests green; simulator walk on
  the smallest current iPhone (shelf, ended page, „Korábban”, largest text size); `lint-docs` PASS; codemap
  current. No paid run. Production backfill: 0 rows (no accepted CORRECT / REFINE proposal exists there yet).
- **Eltérések a tervtől:**
  - **Both looks on the iPhone.** „Mit tud rólam Atlas” was rebuilt in Atlas · Porcelán (#291) after the plan was
    written; the part and the shelf are built in the old look and in Porcelán, from existing kit pieces.
  - **„Nemrég változott” shows real replacements only.** A corrected or rewritten wording was never true, so it is
    never in the prompt; it is reachable through the tool, labelled „… előtti megfogalmazás”.
  - **One column more than planned:** `source_candidate_id` (the replay key; no foreign key).
  - **The read side filters forgotten texts too**, and the heal runs twice: with the paraphrase check in the forget
    propagation (newest 40 revisions), without it every night — unswitched, like the recording.
  - **`merged`** is a seventh „how” (a fact the nightly merge folded into another); a predecessor the owner muted
    himself or that was refuted is not history.
  - **History is computed per call** (3 reads: facts, revisions, forget keys; the proposals only when a fact has
    ended) — no cache. The picture composition pays it on every chat turn once `user-model` and `change-history`
    are both on → `.485.27`.
  - **`historicalReach` counts the prompt and the tool asked with the probe's question** (review): the fact page
    and the unasked tool only count for `forgottenHistory`.
  - **A re-answered one-time question records nothing** (`QuestionAnswerService`; its contract is „one opinion, not
    a history”); wording backfills record nothing either.
  - Fresh review (most capable model): no blocker; fixed: the proposal read on every call, same-day order, line
    breaks inside a wording, the reach measure, the backfill rollback, VoiceOver on the old ended card, the tool's
    name on the source chip, doc slips. Open → `.485.32`.
  - **Main was red for one CI run after the merge** (lint job): the backfill script carried no
    `-- lint-liquibase: allow-insert` marker, and only `lint-docs` had been run locally, not the whole cheap-gate
    script. The changeset had already run in production, so the file stays as it is and the script is on the lint's
    exemption list (the repo's precedent for a released backfill). `test-backend`, `contract-drift`, `lint-k8s` were
    green on the merge commit.
- **Switches:** `change-history` added, **off** in production (`k8s/backend/deployment.yaml` untouched); the 11
  earlier switches unchanged; `user-model` and `background-synthesis` still off.
- **Follow-ups:** `mezo-r36n9.485.32` (an earlier wording cannot be forgotten on its own — owner decision; the
  tool's „Most:” for a future-dated fact; the heal's 40; no year on the iPhone captions; „lezártad” for an
  auto-accepted ARCHIVE; largest text on the old ended card). `.485.25` is covered by the shelf. For 4.2
  (current-versus-historical intent in retrieval): the tool and `FactHistoryService.pasts` are the source of what
  „was true earlier”; raw old conversation turns still carry old wordings unlabelled.

### 2026-12-21 · Phase-3 review · (mezo-r36n9.485)
- **Before → after (deterministic eval, row `phase-2` → row `phase-3`, both measured 2026-12-21 on the same 59
  scenarios / 408 probes):** `overlapRepeatRate` 0.60 → **0** · the prompt of a large profile (P50) 10 800 →
  **8 503** characters (3.1) · `staleSummaryRate` 1.00 → **0** · `expiredAsCurrent` 8 → **0** ·
  `backgroundOverride` 1.00 → **0** (3.2) · `historicalReach` 0.375 → **1.00** (3.3) · unchanged at their good
  value: `profileReach` 1.00, `citationCoverage` 1.00, `forgottenHistory` 0, `synthesisResurfacing` 0 · every
  phase-1 / phase-2 metric unchanged (33 directional metrics equal).
- **Switch-on list put to the owner:** `MEZO_ATLAS_USER_MODEL`, `MEZO_ATLAS_SYNTHESIS`, `MEZO_ATLAS_HISTORY` →
  `true` in `k8s/backend/deployment.yaml`, in that order of dependence, **after** `.485.27` and `.485.31`, and
  after the owner's decision on `.485.32` point 1. Not switched on in this session.

### 2026-12-22 · Switch-on preparation: .485.27 + .485.31 (mezo-r36n9.485.27, mezo-r36n9.485.31)

Owner on the phase-3 switch-on: „Előbb a két javítás”. Both shipped with the three switches still off.

- **.485.27** — the picture is composed once per chat turn (`UserModelService.forTurn`); the ids the recall may bring
  back travel in the request and restrict the fact search in its SQL. A fact forgotten in the turn is not recalled in it.
- **.485.31** — owed rungs retried, a deleted day's week and month dropped first, blank daily answers not stored, legacy
  vector retired, guarded reinforcement, ended-fact sweep paged, the engine never confirms a forgotten pattern.
  Accepted as they are, reasons in the issue: the notification dedupe key, the medication re-stamp.
- **Fresh review:** no merge blocker with the switches off; 4 findings to fix before switch-on and 4 minor, all fixed.
  The most important: a vetoed fact was held back, but its confirmed pattern still spoke through the graph and the
  insights tool.
- **Evidence:** full suite 11 457 tests, the only 4 failures a test fixture that breaks every Tuesday, on main too
  (`mezo-wj4x2`, fixed here); after the review fixes the touched areas 606 tests green, eval baseline unchanged; the
  three new rung tests fail on the old code.
- **Known limits:** a rewritten day is still hide-then-generate (a model failure leaves it without a summary until the
  next night); the answer attribution composes the picture once more, in the background after the answer.
- **Shipped:** merge `230e08d0d`, v3.144.0 live 2026-12-23, no errors in the log.

### 2026-12-23 · One earlier wording can be forgotten on its own (mezo-r36n9.485.32, decision #310)

Owner on the phase-3 switch-on: „Gomb, majd bekapcsolás” — the button first, then all three switches on.

- **What changed:** `POST /api/companion/fact/{id}/history/forget` → `ForgetService.forgetEarlierWording`; a bin on every
  „Korábban” row (both looks) with the same undo window as a whole fact; `read_fact_history` says „Még nem érvényes” for a
  fact that has not started; the iPhone names the year of a day in another year.
- **Eltérések a tervtől:** no veto vector on purpose. The living fact is nearly the same sentence as its earlier wording, so
  the 0.88 paraphrase guard would take it for forgotten. Exact text only.
- **Closed with a reason:** point 3 (paraphrase heal sees the newest 40 revisions: exact texts are always filtered on
  reading), point 5 (only a CREATE can be accepted automatically, so an ARCHIVE never is), point 6
  (`QuestionAnswerService` keeps „one opinion, not a history”, its class contract). Point 7 fixed: the old look's
  shelf card gives its last line two lines at the accessibility text sizes.
- **Known limits:** the same thing said later in other words can be proposed again; the same words never are, so a wording
  that becomes true again is written in by hand; a past bell message keeps its text.
- **Fresh review:** no loss of a living fact, another version or another owner's row. Fixed before the merge: the
  observation behind a rewritten fact kept saying the forgotten sentence to the model (must-fix); the turn that replaced a
  fact stayed recallable; the exact veto blocked a wording the owner wrote back; a double tap could forget two rows with
  one undoable; a stale read could put the sentence back on the phone's disk.
- **Shipped:** merge `99f4ba1f1`, v3.146.0 live 2026-12-23, on the owner's phone the same evening (look OK: „Jó, mehet élesbe”).

### 2026-12-23 · Phase 3 on in production (mezo-r36n9.485, decision #310)

- **What changed:** `MEZO_ATLAS_USER_MODEL`, `MEZO_ATLAS_SYNTHESIS`, `MEZO_ATLAS_HISTORY` = `true` in
  `k8s/backend/deployment.yaml` (merge `b93cecb12`), live 18:45. No data change by the switch-on itself.
- **Checked live:** the pod is ready with the three values, no error or warning in its log, the public address answers in
  0.14–0.30 s (one 504 during the hand-over between the two pods).
- **Not seen yet:** a real chat turn with the new picture, and the first night (02:20). Baseline for the comparison: 93 facts
  (none ended), 0 revisions, 0 ledger rows, 98 day summaries without a digest, 12 finished memory jobs.
- **Rollback:** set the three values to `"false"`; no data to undo.

### 2026-12-23 · phase-4 plan approved · (mezo-r36n9.485.12, decision #314)
- Plan `docs/superpowers/plans/2026-12-23-atlas-phase-4.md` (recon: investigator + researcher on sonnet; production
  counts and sizes, no content). **Owner OK: „Igen, mehet”.** Order 4.1 → 4.2 → 4.4 → 4.5 (`.485.22`).
- **Eltérések a 2026-12-14 tervtől:**
  - 4.1 does not only bound the total: recall depth follows the question (≤ 20 memories, ≈ 45 for a broad one). Of 64
    memories that 25 answers used, 58 ranked in the first 20.
  - 4.2 needs labels first: 1 of 93 facts carries a sensitivity label, `memory_item` has no such column → a labeller and
    a one-off backfill (named in the permission list).
  - **4.3 compaction deferred:** the longest conversation is 31 messages of an 80-message window. Trigger: 60 messages
    or 70 000 characters (reported by 5.1).
  - 4.4 changes target: lexical timeouts are 6 of 101 since 2026-12-11 (33 of 33 before); the wait is the embedding call
    after an idle gap (1 693 ms against 186 ms). No LLM reranker on the chat path.
  - `.485.22` (thresholds on real vectors) joins the phase as 4.5.

### 2026-12-23 · 4.1 Egységes keret · merge b6f7c1795 (mezo-r36n9.485.12)

- **What changed (switch `context-budget` / `MEZO_ATLAS_CONTEXT_BUDGET`, off everywhere):** new package
  `companion/context` (`ContextPlan`, `ContextBudget`, `ContextManifest`); `RecallPlan` on the recall request; short
  memory lines; `ai_message.context_manifest` without text, cleaned by every forget and the nightly repair. Rules and
  limits: `MEMORY_CONTEXT_ENGINEERING.md` §Budget.
- **Numbers (eval row `context-budget` against `phase-3`):** an ordinary question's prompt 28 078 → 12 334 characters
  (−56 %), said-twice rate 0.46 → 0, requests over the total 1 → 0, everything needed still reached, every earlier metric
  unchanged. Production replay (ids and ranks only): 58 of 64 used memories ranked in the first 20 (91 %). The real saving
  is smaller than in the eval: recall ≈ 10 300 → ≈ 8 000 characters for an ordinary question.
- **Eltérések a tervtől:**
  - A daily summary is **not** dropped because its day is in the conversation: it also holds what was logged that day.
  - The recall keeps at least 3 000 characters; 40 000 of the total are reserved for the turn's tool results.
  - The repeat rule is the picture's strict wording rule: the same thing in quite different words may stay twice. A chat
    turn counts as a repeat only when Atlas's answer was a bare acknowledgement (≤ 40 characters).
  - The manifest lists facts only with `user-model` on; people carry no hash; the recall's `dropped` counts only what the
    total cut, not what the depth left out.
- **Fresh review (most capable model):** safe with the switch off. Fixed before the merge: an observation cut by the budget
  was unreachable; somebody else's fact could replace what he said about himself; a chat turn the search tool returned
  stayed in the prompt twice; the partial-search notice could cut the last memory; „last 3 months” and English greetings got
  the wrong depth; a forgotten id could outlive the forget in a manifest written meanwhile. Eval limits it named are in
  `MEMORY_EVALUATION_BASELINE.md`.
- **Known limits:** what a shortened memory says after character 220 is reachable only by the search tool. Watch at
  switch-on: how often the search tool runs, and the ranks of used memories.
- **Evidence:** full suite 11 542 tests, one error: the `trust` eval row lost its database socket. After the review fixes
  every touched area, `ArchitectureTest` and all 12 eval rows ran again: 1 842 tests, 0 failures (`trust` included), no
  committed metric changed.
- **Shipped:** merge `b6f7c1795`, v3.147.0 live 2026-12-23: the switch is off (not set in the deployment), the new column is
  there and empty, no error in the log.

### 2026-12-24 · 4.2 Szándék, dátum, érzékenység · merge 8793733082 (mezo-r36n9.485.13)

- **What changed (two switches, off everywhere):** `query-intent` (`MEZO_ATLAS_QUERY_INTENT`): the period a question names
  is resolved in code and bounds the recall; replaced facts join a question about the past; topics rank. `sensitivity-gate`
  (`MEZO_ATLAS_SENSITIVITY_GATE`): health, relationship and special memories reach a prompt only when the conversation
  opened their area, on every surface; messages Atlas starts never carry the last two. New column
  `memory_item.sensitivity`; `MemoryLabeller` fills empty labels with the cheap model, the word lists may only raise.
- **Numbers (row `phase-4` against `context-budget`):** `dateReach` 0.03 → 1.00, `dateWrongPeriod` 0.02 → 0, `dateFallback`
  0.50 → 1.00, `sensitiveExposure` and `sensitiveEpisodicExposure` 1.00 → 0, `sensitiveNeededReach` 1.00 → 1.00,
  `thirdPartyAsSelf` 5 → 0, `transientAsCurrent` 5 → 4. **`profileReach` 1.00 → 0.983**: an allergy and an old injury no longer
  stand in a work-planning or small-talk answer, which is the rule itself. No committed number of the older rows moved.
- **Eltérések a tervtől:**
  - No new job kind: the labeller runs on the durable-job recovery tick and the empty field is its ledger.
  - A plain sentence about a relative (where they live, how many children) is no secret; the People page's weekly note is
    about people and stays so.
  - With the search failing and the gate on, the answer goes without recalled memories.
  - A period does not bound the recall when he asks what to do now („Tegnap rosszul aludtam, mit eddzek ma?”): it only ranks.
  - Two things hold with the switches off too: a rewritten fact loses its labels, and the record tool shows the topics the
    labelling run fills on memories.
- **Fresh review (most capable model):** no merge blocker, nine findings, all fixed before the merge: a quarrel inside a
  health sentence passed; „el akar költözni” read as „él”; the record tool ignored the stored label; meals and exercises
  asked by name left health closed; an everyday shared word opened a special memory; labels outlived an edited text; „étel”,
  "tired" read as past tense; „múlt télen” in December gave the running winter; "2000 kcal" read as a year. The rollback
  script now undoes only what the run labelled.
- **For the phase review (owner):** the question is read by word lists, so a dish or an exercise they do not know leaves an
  allergy or injury out. Ask whether those two should stay in every chat answer.
- **Evidence:** full suite 11 862 tests, five failures. Two eval rows caught a review fix that read „left over” as a separation:
  narrowed, both rows green again with every number equal to the baseline. `LearningPauseTaintIT` and
  `PersonExtractionServiceIT` fail on `main` the same way in the first hour after midnight (`mezo-r36n9.485.36`);
  `TextSignalNameNormalizationIT` failed once and passed twice after. After the last fix the gate tests, `ArchitectureTest`
  and the isolation tests ran again, green.
- **Shipped:** merge `8793733082`, v3.149.0 live 2026-12-24: both switches off (not set in the deployment), no error in the log.
  **The one-off labelling ran 00:33–00:55** (the approved production change): 321 active memories and the 84 facts in use
  now have both labels (83 of them by this run, 0 left); 9 muted facts stay unlabelled by rule. Memories: 194 `none`, 63 `health`, 56 `relationship`,
  8 `special`; facts: 45 / 25 / 14 / 0. 22 calls, 0.03 USD of the 0.50 cap. The texts and the 20 topic lists that existed are
  byte-identical (checksums before and after). The ids for a rollback are on the owner's machine, outside the repo
  (`~/Applications/Personal/mezo-mentesek/2026-12-24-atlas-4-2/`). The labelling switch is out of the deployment again.

### 2026-12-24 · 4.4 Gyorsítás · merge 7a67232f45 (mezo-r36n9.485.15, .485.19, closes mezo-r36n9.393)

- **What changed (switch `fast-recall`, `MEZO_ATLAS_FAST_RECALL`, off everywhere):** the search ranks first and checks the
  visibility of the best rows only; a self-contained question's embedding starts before the turn's other reads; an idle
  connection to the embedding provider is kept for a day, and opening the chat sends one neutral word ahead of the
  question; the graph and the reranker leave the recalls of the chat policy.
- **Numbers:** at 5 000 conversations p50 / p95 3 160 / 3 221 ms → **100 / 117 ms** (goal 500 / 1 200), same rows in the same
  order. Rows `fast-recall` and `phase-4`: every metric equals the baseline.
- **Why the first question was slow:** the client dropped the connection after five idle minutes (50–100 ms to renew), but
  most of the 1.3–2.2 s is a wait on the provider's side of the network after a pause. Timings in
  `MEMORY_EVALUATION_BASELINE.md`.
- **Lexical timeouts** (`mezo-r36n9.393`): 33 of 33 runs before 2026-12-11, 6 of 106 since; lexical p50 / p95 92 / 198 ms.
- **Eltérések a tervtől:**
  - **The free suite could not decide the graph ablation**: its scenarios hold no links. The decision rests on production
    counts (30 days): 1 of 149 recalled links was used by an answer.
  - A kept connection alone would not have been enough, so the warm-up is a real, tiny embedding, not only a connection.
  - `GraphTraversalService.seedsFor` stays as it is: the chat no longer calls it.
  - The search tools of the chat and of the feed share the chat policy, so they lose the links too.
- **Fresh review (most capable model):** nothing critical or important, five minor findings, all handled: the scope of the
  graph removal is stated, no warm-up within a minute of a real question, tests for a failed and a late embedding, two
  test comments corrected.
- **For the phase review:** measure the embedding p50 after a pause over 5 minutes (goal ≤ 500 ms, from 1 693) once the
  switch is on; a chat left open for over five minutes is not warmed. Local probes cannot show this number.
- **Evidence:** full suite on the state before the review fixes: 11 956 tests, no failure (2 opt-in ones skipped), all
  eval rows and the isolation tests with the new switch included. After the fixes the touched tests and
  `ArchitectureTest` again, green.

### 2026-12-24 · 4.5 Küszöbök valódi vektorokon · merge 8fb1b99216 (mezo-r36n9.485.22)

- **What changed:** the free eval suite can replay recorded vectors of the production embedder (2 756 texts, 0.003 USD), and a
  corpus of 40 invented topics measures the thresholds. Two new settings, `veto-near-similarity` and `veto-conflict-guard`.
  Production values are unchanged: 0.88 / 0.65 / off / 0.80; measured ones: 0.86 / 0.55 / on / 0.55.
- **Numbers (real vectors, production values → measured ones):** `forgottenResurfacing` 24 → **0**, `revokedRelearned` 4 → **2**
  (proposals that wait for a yes), `decisionActionAccuracy` 0.95 → **1.00**, `duplicateCandidateRate` 0.125 → **0**. Unrelated
  statements dropped by the veto: 0 of 11 520. The depth numbers of 4.1 are the same on real similarity.
- **Eltérések a tervtől:**
  - A lower veto alone loses corrections, so the guard and the near threshold came with it. The plan named only two thresholds.
  - The gain comes from the guard and the near band; most rewordings stay under any safe veto (`.485.37`).
  - Person facts keep 0.88: they are stored without a yes.
  - The prompt of the relation call was not changed for reworded repeats: only a paid run could measure it, so it waits for
    the third one.
- **Fresh review (most capable model):** no change with the production values. Fixed before the merge: corrections about a
  person would have been lost at 0.86; the guard did not read numbers written out; the two new baseline rows were nested
  wrongly; the doc now states what the guard costs and that the holdout topics were not a blind test.
- **Evidence:** full backend suite on def2515cf9 with Testcontainers: 11 971 tests, 0 failures, 0 errors, 2 skipped, 1 h 03 min (2026-12-24).

### 2026-12-24 · Phase-4 review · (mezo-r36n9.485)

- **Before → after (row `phase-3` → `phase-4`, 73 scenarios):** `dateReach` 0.03 → **1.00** · `dateWrongPeriod` 0.02 → **0** ·
  `sensitiveExposure` 1.00 → **0** · `crossBlockRepeatRate` 0.46 → **0** · `budgetOverruns` 1 → **0** · `thirdPartyAsSelf`
  5 → **0** · `recallAt5` 0.12 → **0.19** · `profileReach` 1.00 → 0.983 (the rule of 4.2). Recall at 5 000 conversations
  3.2 s → **0.1 s**. Full table: `MEMORY_EVALUATION_BASELINE.md` §Phase 4 before and after.
- **Live:** of the 620 memories shown to 26 checked answers 64 were used (10 %). No chat question since 2026-12-19, so phases 3 and 4
  have no live number yet.
- **Switch-on list put to the owner** (`k8s/backend/deployment.yaml`): `MEZO_ATLAS_CONTEXT_BUDGET`, `MEZO_ATLAS_QUERY_INTENT`,
  `MEZO_ATLAS_SENSITIVITY_GATE`, `MEZO_ATLAS_FAST_RECALL` → `true`; `MEZO_ATLAS_FORGET_VETO_SIMILARITY` 0.86,
  `MEZO_ATLAS_VETO_NEAR_SIMILARITY` 0.55, `MEZO_ATLAS_VETO_CONFLICT_GUARD` `true`,
  `MEZO_ATLAS_DECISION_AMBIGUOUS_SIMILARITY` 0.55. Not switched on in this session.
- **Second question to the owner:** allergy and injury in every answer, or only on food, training, sleep and health questions (4.2).
- **After the switch-on:** p50 of `recall_embed` after a pause over 5 minutes (goal ≤ 500 ms, from 1 693).

### 2026-12-25 · Phase-4 switch-on · merge 0ed97481b4 (mezo-r36n9.485.38)

- **Owner OK:** „Kapcsold be” to „Bekapcsoljam élesben a 4. szakasz nyolc beállítását?” (decision #322).
- **What changed:** `k8s/backend/deployment.yaml` sets `MEZO_ATLAS_CONTEXT_BUDGET`, `MEZO_ATLAS_QUERY_INTENT`,
  `MEZO_ATLAS_SENSITIVITY_GATE`, `MEZO_ATLAS_FAST_RECALL` to `true`, and `MEZO_ATLAS_FORGET_VETO_SIMILARITY` 0.86,
  `MEZO_ATLAS_VETO_NEAR_SIMILARITY` 0.55, `MEZO_ATLAS_VETO_CONFLICT_GUARD` `true`,
  `MEZO_ATLAS_DECISION_AMBIGUOUS_SIMILARITY` 0.55. No code change, no data change.
- **Evidence:** deploy green for the merge; the new pod (image 3.154.0, 0 restarts) carries all eight values; clean start,
  no warning or error line in its log.
- **Eltérések a tervtől:**
  - The speed check could not run: no chat question arrived after the switch-on, and this session does not send one in the
    owner's name. Before it, the question's embedding took 171–1 015 ms at the daily median, 1.8–3.1 s at worst (8 days).
  - 3 memories written after the label backfill of 2026-12-24 have no sensitivity label; the gate judges them by their
    words, as designed. New ones are labelled from now on.
  - Allergy and injury: the owner did not ask for „every answer”, so the 4.2 rule stays.
- **Follow-ups:** after the first chat questions, the p50 of `recall_embed` after a pause over 5 minutes (goal ≤ 500 ms), the
  share of shown memories that an answer uses (10 % before), and the manifests of the first answers. Then the phase-5 plan.

### 2026-12-25 · phase-5 plan written and approved · (mezo-r36n9.485.16)

- Plan `docs/superpowers/plans/2026-12-25-atlas-phase-5.md` (recon: investigator + researcher on sonnet; production
  counts and timings, no content). Asked the owner; **approved the same day: „Igen, mehet”** (decision #325), with the
  permission list and the recommended alert channel (a GitHub notification).
- **Eltérések a 2026-12-14 tervtől:**
  - 5.1 cannot lean on the cluster's alerting: its receiver is a „blackhole”, no alert has ever left the cluster, and
    the iPhone has no registered device for push. The alert is a GitHub issue opened by a scheduled watcher outside the
    cluster (the `deploy-watch` pattern); metrics and rules are prepared for a later Telegram receiver.
  - The signal a failed embedding leaves is in `llm_log_history`, not in `memory_vector` (a failed write leaves no row),
    so the check has a real embedding canary and counts failed calls.
  - 5.2 splits in three releases: 5.2a reads (`.485.17`), 5.2b writes behind `single-store` (`.485.39`), 5.2c data +
    close-out (`.485.41`). `MemoryEmbeddingWriter` is the only publisher of the event that creates a `memory_item`, so
    the legacy table cannot simply stop being written.
  - Re-embedding is already done: each of the 202 active Gemini vectors has a current sibling. What is left is their
    removal (a named OK at the phase review).
  - New slice 5.3 (`.485.40`) for the residual issues, during the soak; `.485.30` leaves the programme.
- **Live numbers of phases 3 and 4:** still none, no chat question since 2026-12-19.

### 2026-12-27 · 5.1 Memória-egészség · merge 43c2aea549 (mezo-r36n9.485.16)

- **What changed.** The server checks its own memory every hour (`MemoryHealthService`, :07): one probe embedding
  plus an index query (`EmbeddingCanary`), then a read-only pass over the existing tables
  (`MemoryHealthSignalQuery`) → 15 signals (`MemoryHealthRules`: 7 red, 7 yellow, 1 info) → one row in the new table
  `memory_health_check` (keys and numbers, 90 days) → gauges `mezo_memory_health_*` → the token-protected
  `GET /api/companion/memory/health/status`. Outside the cluster `.github/workflows/memory-watch.yml` asks it every
  6 hours and keeps one deduplicated `memory-health` issue open while the answer is red, stale (> 3 h) or missing;
  recovery closes it. The morning report has section 8 „A memória egészsége”. VMRules `MemoryHealthRed` /
  `MemoryHealthSilent` are in place for a later receiver (the cluster's alert manager still delivers nowhere).
- **Eltérések a tervtől:**
  - Settings live in their own block `mezo.companion.memory-health` (not under `atlas.*`: `AtlasMemoryProperties` is a
    positional record with many test constructors); classes sit in the layer packages, not in `memory/health`.
  - Time limits follow the repair mechanisms: `writes_lost` after 26 h (the nightly self-heal has had its turn),
    `jobs_dead` after 3 h (the retry ladder is 1 + 5 + 30 + 120 minutes) or abandoned within 7 days.
  - `background_silent` watches the nightly synthesis trace only; the other jobs are covered by their outcome
    (`vectors_missing`, `jobs_dead`). `unlabelled` fires from 5 and only with the sensitivity gate on.
  - A fallback is counted in memory and stored with the hourly check, not as a run row (a total failure is already
    audited as `MEMORY_RETRIEVAL_ALL_FAILED_FALLBACK_OLD`); a restart loses at most one hour's count.
  - The status endpoint answers 404 (not 401) to everything but a valid token; the token is its own SealedSecret
    `mezo-memory-health`.
  - From the review (one fresh pass, 0 critical / 6 important, all handled): „never remembered” is now the writer's own
    rule (`MemorySourceVisibilitySql.predicateForOwnerColumn`), so a turn of a deleted conversation is not a false
    red; `embed_errors` ends on a quiet day once the probe answered twice and the last failure is over 2 h old; the
    watcher does nothing when it cannot list the issues and closes every open alert on recovery; three test gaps
    closed (`MemoryHealthWiringIT`: the public path over real HTTP, every query against seeded rows, the fallback line
    in the chat path); queries carry a 10 s timeout; a no-memory run is not a recall.
  - **Incident, mine:** a local trial of the watcher with `DRY_RUN=true` (the script only understood `1`) opened two
    false-alarm issues on GitHub (#698, #699) and one comment. Closed within minutes as „not planned” with a note; the
    script now treats a simulated verdict as print-only and understands `true`, and `memory-watch.test.sh` (in the
    cheap gates) holds both.
- **Numbers.** Switch off: no bean, no row, no gauge, 404 (`MemoryHealthOffIT`); eval rows unchanged (no retrieval or
  prompt code touched). Tests: the cloud check of the final tree (`ff5bf51606`, PR 700) ran the whole suite, 11 998 tests, 0 failures, 3 skipped; the health check has 27 tests in 4 classes. The local full suite was stopped at 740 classes without a failure: other sessions had the machine at a load of several hundred, so the full run moved to the cloud before the merge. First production check, 2026-12-27 05:07 UTC on v3.155.0: **yellow**, probe answered (2 768 ms, cold), all 15 signals evaluated, nothing red. `recall_embed_slow` fired: the first question after a pause takes 1 751 ms at the median (limit 500). Below their limits: partial recalls 13.8 % (20), share of shown memories an answer uses 9.8 % (floor 5), attribution failed 18.2 % (20, close), longest conversation 31 messages (60), nightly synthesis 3.8 h ago (48). The status path answers 404 without the token and its neighbour 401; the watcher's first real run said „ok” and opened nothing; the morning report's block reads the live table.
- **Switch:** `MEZO_ATLAS_MEMORY_HEALTH=true` in production since the merge (permission list item 2). Rollback: unset
  it and `gh workflow disable memory-watch.yml`; `drop table memory_health_check` if the table should go too.
- **Follow-ups:** 5.2a next (`.485.17`). The yellow signals are the phase-3/4 live numbers from now on (`used_share`,
  `recall_embed_slow`, `attribution_failed`): read them from the morning report instead of asking for chat questions.

### 2026-12-27 · 5.2a Egy olvasási út · merge 183cea3a1b (mezo-r36n9.485.17)

- **What changed.** Chat recall has one path. `ChatMemoryContextAdapter` calls the unified recall
  (`MemoryContextService` over `memory_item` + `memory_vector`) and nothing else; the serving modes
  (`RetrievalServingMode` OLD / SHADOW / NEW), `MemoryShadowRunner`, the legacy `PromptMemoryAssembler` with its
  nearest-neighbour query (`MemoryEmbeddingAnnQuery`, `MemoryEmbeddingRepository.findNearest`), the setting
  `memory-platform.serving-mode` and the whole `ambient-recall` block are deleted. When the unified recall throws, the
  turn answers from the confirmed facts alone (by the areas the question opens; all of them with the sensitivity gate
  off) and the health check counts one fallback (`retrieval_fallback`). `memory_embedding` is still written (5.2b
  ends that behind `single-store`) and still read by the forget cascade and the note catch-up; nothing reads it for
  recall. Two guards hold that: the ArchUnit rule `legacy_memory_table_is_not_read_for_recall` (who may depend on the
  repository or the entity) and `LegacyMemoryTableSqlGuardTest` (no `from` / `join` on the table or the entity in
  SQL or JPQL outside two named files).
- **Eltérések a tervtől:**
  - **The outside watcher never ran on schedule** (the 5.1 follow-up, checked first): GitHub starts this repository's
    schedules hours late, so the first six-hourly slot never came. Separate small merge `92b6111d74`: the watcher is
    scheduled hourly and an open alert gets a new comment at most every six hours. A scheduled run had still not
    appeared by 12:05 UTC, two and a half hours after that merge: GitHub ran this repository's weekly job 7 to 15
    hours late in each of the last five weeks, so the first one is expected in the evening. **Not verified yet**; the
    next session checks it first, and if there is still none, the trigger moves off GitHub's scheduler (`.485.45`).
  - The enum is deleted outright, not reduced to NEW. The audit column `memory_retrieval_run.serving_mode` and its
    check constraint stay; the writer always stores `NEW`.
  - `MEZO_MEMORY_SERVING_MODE` left the deployment in a second push, after the new image was live: the environment
    lands on the old image minutes before the new one, and the old image would have fallen back to SHADOW.
  - **Found by the test port:** on the classic chat path (conversation switch off, the rollback path) the confirmed
    facts came from the legacy recall's payload. `ChatService` now renders them itself, so they do not vanish there.
  - Source references on the classic path are now the unified ones (`journal_entry` + id instead of `Memory` + date).
  - `recall.candidate-pool` removed (dead after the legacy query went). `GraphPromptAssembler` and the graph block of
    the payload have no production caller left: not deleted here, see the follow-ups.
  - **Thirteen action-card tests failed and passed on main:** the scripted test model looked for the tool-digest
    header anywhere in the planner's context; the unified recall brings the earlier scripted answer (which echoes its
    whole prompt) into the next turn, so a first planning round passed for a second one and no card was proposed.
    Fixed in the scripted model (it reads the digest that closes the context). No production difference: a real
    answer never carries that header.
  - **The cloud run of the merge was red, one test:** `ProfilePromptAssemblerIT` lost the recall's 200 ms database
    budget on the slower runner (`Memory retriever dense timed out`), so the turn carried no memory. Every chat test
    recalls through the unified path now, so the shared test settings give the retrievers 5 s; the one class that
    tests the deadline itself (`MemoryContextServiceIT`) keeps 200 ms. Production's budget is unchanged. Fixed in a
    third small merge (`38254356c6`). **That fix was mine and incomplete:** the next cloud run failed on
    `EvalProductionArmTest`, the guard that every shared test setting is either undone or knowingly kept by the eval's
    production arm; I had not rerun it. Fourth small merge: the production arm keeps the real 200 ms. The run after that failed on a different, older race
    (`BoopChatPhotosIT` read the scripted model's list twice while a background call appended to it); the same double
    read is fixed in four test classes (fifth small merge). Main was red from 12:55 UTC until that run; no production
    code involved in any of the three.
  - From the review (one fresh pass, 0 critical / 1 important, handled): the SQL guard also sees JPQL by entity name
    and a schema prefix; the keeper list of the ArchUnit rule is two classes; a whole-turn test proves the facts
    appear exactly once when the recall fails; a false javadoc and stale comments corrected.
- **Numbers.** Eval: 18 baseline rows, 740 committed numbers, **0 moved** (measured on the full run, and again on the
  memory rows after the scripted-model fix). Tests: local full suite, 12 018 tests; the 14 failures were the thirteen
  action-card tests above (fixed, 34 of 34 green) and one fixture guard that main had already repaired (green after
  the rebase). The cloud run of the merge: 12 028 tests, 1 failure (the timing one above). 12 legacy-only test classes deleted, 9 ported to unified seeding, 3 new fallback tests.
- **Switches:** none added, none flipped. Rollback of this slice is a revert of the merge (the table and its rows are
  untouched).
- **Follow-ups:** `.485.42` orphaned graph block · `.485.43` transactional chat tests run the recall's fallback ·
  `.485.44` no filtered-search test past the index frontier on `memory_vector` (all three for 5.3). Next slice:
  5.2b (`.485.39`).

### 2026-12-27 · the outside watcher gets a reliable trigger · merge 734dbe79ae (mezo-r36n9.485.45)

- **Checked first, as 5.2a asked:** `gh run list --workflow memory-watch.yml --event schedule` was still empty at
  16:30 UTC, eleven hours after the workflow's first schedule and seven after it became hourly. GitHub's scheduler is
  not usable as this repository's clock.
- **What changed.** `scripts/memory-watch-dispatch.sh` asks GitHub to run the workflow (`dry_run=false`) unless a run
  started in the last 50 minutes; the launchd agent `com.mezo.memory-watch` (template + `scripts/install-memory-watch-agent.sh`,
  the shape of the database-backup agent) runs it hourly at :37 on the admin Mac, and on wake when the Mac slept. The
  check itself still runs on GitHub, so an alert is opened by the workflow's bot (GitHub does not notify the owner
  about what his own account opens) and the health token stays off the Mac. The workflow's cron stays as the second
  line. Test `memory-watch-dispatch.test.sh` (stubbed `gh`, in the cheap gates); runbook §Memory health „Who starts it”.
- **Not done: the agent is not installed.** The session's permission check refused the install on the owner's Mac (a
  standing background job is his call). One command: `scripts/install-memory-watch-agent.sh`. Until it runs, the
  outside alarm depends on GitHub's late schedule and on manual dispatches; the hourly in-server check and the morning
  report are unaffected. `.485.45` stays open for that.
- **Seen later the same day:** GitHub's schedule ran the watcher once, at 17:01 UTC (success), seven and a half
  hours after the hourly schedule was merged: late, not never, so the Mac trigger stays the reliable line.

### 2026-12-27 · 5.2b Egy írási út · merge d4f2d049a7 (mezo-r36n9.485.39)

- **What changed.** New switch `mezo.companion.atlas.single-store` (`MEZO_ATLAS_SINGLE_STORE`, off in production).
  With it on, `MemoryEmbeddingWriter` keeps its guards (learning pause, forgotten turn, blank text) and hands the
  source to the new `SingleStoreMemoryWriter`, which only publishes the projection event: the memory is written to
  `memory_item` + `memory_vector` by the step both paths have always ended with, and no `memory_embedding` row is
  written or refreshed. The projection's own key `(source_kind, source_id, chunk_index)` + content hash carries
  idempotency, edit detection and revive; its read-only twin `needsWrite` tells the note sweep whether a call would be
  spent. The self-heals read the store that answers: `findUnembeddedTurnIds` (a turn with no item in any state),
  `NoteEmbeddingCatchUp` (first chunk of the active item against the live note, through the writer; it no longer
  touches the legacy repository, so the ArchUnit keeper list is one class). Off = the two-store write, unchanged.
- **Eltérések a tervtől:**
  - **Removals still reach the legacy table with the switch on.** The plan said „no `memory_embedding` row is written”
    and „forget keeps deleting from both stores”. Read together: nothing is inserted or refreshed there, but a row left
    from before the switch is removed when its source is deleted, its day replaced or retired
    (`deleteSource`, `retireLegacyDailySummaries`), or its source forgotten. For the last one the forget gained a step,
    only with the switch on: `ForgetPropagationQuery.dropLegacyRowsOfSuppressedSources`. Reason: with two stores a
    forgotten chat turn's legacy row was never deleted (the legacy recall hid it by the visibility rule); with one
    store nothing would ever touch it again, so the forgotten text would sit there until 5.2c. Effect on 5.2c: these
    three go with the table.
  - **No `legacy writes` signal in the health check.** 5.2c's gate („zero legacy writes”) is read from the table
    itself (`max(created_at)` and the rows created after the switch-on); written into `.485.41`.
  - **The switch is the record's last component, with the old-arity constructor kept** (`@ConstructorBinding` on the
    canonical one): the 25 test constructors and every earlier eval row stay as they are and mean „off”. Both leave
    with the switch in 5.2c.
  - **No single-store twin of `MemoryEmbeddingPopulator`:** `MemoryItemPopulator` already is one (5.2a ported nine
    classes to it). „The writer ITs run in both modes” is `MemoryEmbeddingWriterIT` (two stores, unchanged, still
    green) beside the new `SingleStoreMemoryWriterIT`.
  - The training sweep of the plan's list needed nothing: it writes mentions, not memories.
  - **Known and accepted:** with one store a write that fails after the commit (a provider outage) is logged, not
    thrown to the caller; the nightly `MemorySourceRepairService` and the turn self-heal repair it from `memory_item`,
    and the health check reports a turn or summary that stayed without a memory. That is how the projection has
    behaved since it became the store that answers (2026-09-17).
  - **A per-source lock, added after the review.** With two stores the legacy row's unique key put two saves of one
    new source in order; with one store the second save hit `uq_memory_item_owner_source` and its text was dropped
    until the nightly repair. `MemoryProjectionWriter.upsert` now takes a transaction-scoped advisory lock on
    `(source_kind, source_id)` (`MemoryItemRepository.lockSource`), only with the switch on.
  - **What a forget leaves, unchanged by this slice:** a suppressed `memory_item` row keeps its text until account
    deletion (forget-v2, `MEMORY_SECURITY_AND_PRIVACY.md`); it is hidden from every recall. The new forget step
    removes the legacy copy, so with one store the text is held once, hidden, instead of twice.
- **Independent review** (fresh context, most capable model): 0 Critical, 2 Important, both handled before the merge
  (the lock above; the forget test and docs now say „not recallable”, not „stored nowhere”). The reviewer read the
  switch-off path as unchanged. Deferred to 5.3 (notes on `.485.40`): the legacy drop keys on a suppressed item, so
  it misses a legacy row whose source never got an item; switch-on tests for the listener flows, a provider failure
  then heal, a forget during a write in flight, on-then-off; `character_reply` is not in the nightly source repair.
- **Numbers.** Eval row `single-store` (19 rows now): **0 of 52 metrics differ from `phase-4`**, 73 scenarios / 537
  probes both; the suite left 1 483 rows in `memory_embedding` on `phase-4` and **0** on `single-store` (new
  `counts.legacyRows`, asserted in every row: rows with two stores, none with one). `SingleStoreMemoryWriterIT` 17
  cases: every source kind written, written again (no call), edited (one call), removed, revived; the nightly note
  sweep; a long text in chunks (one call per chunk); two saves of one new source at the same moment (12 rounds,
  none collides; it fails without the lock, checked by removing it once). `SingleStoreForgetIT`: a forget of a turn whose turn, day and
  week were written before the switch leaves no live legacy row and no recallable memory; it fails without the new
  forget step (checked by removing it once). Full suite: 12 046 tests, 0 failures, 3 skipped
  (on the code before the review fixes; the tests the fixes touch were run again after them).
- **Switch:** `single-store` off in production; nothing flipped. Rollback of the slice: leave the switch off (or
  revert the merge; no schema change).
- **Follow-ups:** `.485.45` (install the watcher agent, the owner's one command). Next: the owner's answer to the
  phase review below, then 5.3 (`.485.40`) during the soak.

### 2026-12-27 · Phase-5 review, part one: the switch-on · (mezo-r36n9.485)

- **Before → after.** Read path: three serving modes and two recalls → one (5.2a, 740 committed eval numbers, 0 moved).
  Write path: two stores → one behind `single-store` (5.2b, 52 of 52 metrics equal, 0 legacy rows). Observation: none
  → an hourly check with 15 signals, a status page, the morning report's section 8 and an outside watcher (5.1).
- **The stored health checks of the phase** (2026-12-27 05:07 – 16:07 UTC, 12 checks): 0 red, 12 yellow, 0 fallbacks,
  the probe answered every time. The one signal that fires is `recall_embed_slow` (1 751 ms at the median against a
  500 ms limit): the first question after a pause still pays a cold connection. No chat question was asked since
  5.2a, so the one read path has no live recall yet.
- **Production now** (read-only counts): `memory_embedding` 301 rows, all live, last written 2026-12-26 01:20 UTC;
  `memory_item` 325 (324 active); `memory_vector` 324 of the served generation (OpenAI), all ready, and 203 of the
  old Gemini generation (202 ready) that nothing reads. The Mac holds today's database dump (00:28).
- **Put to the owner:** (1) `MEZO_ATLAS_SINGLE_STORE=true` in `k8s/backend/deployment.yaml`, with a fresh dump first;
  (2) delete the 203 Gemini-generation rows of `memory_vector` after an export to his machine. Neither done in this
  session. The soak for 5.2c (14 days and 30 real recalls, zero fallbacks, zero legacy writes) starts at the switch-on.

### 2026-12-27 · `single-store` switched on · (mezo-r36n9.485.39, decision #330)

- **The owner:** „Kapcsold be” (to the phase-review question). The second question, deleting the 203 unused
  Gemini-generation vectors after an export, is not answered: nothing deleted.
- **Before it:** a fresh checksum-verified dump on the Mac (`mezo-2026-12-27-2125.dump`); `memory_embedding` 301 rows,
  last written 2026-12-26 01:20 UTC; `memory_item` 325.
- **The soak for 5.2c starts here:** 14 days (2027-01-10 at the earliest) and 30 real recalls, zero fallbacks, no row in
  `memory_embedding` created after the switch-on. Merge 4f431881d8; the server
  has run with the switch on since 20:31 UTC (v3.160.0, started without an error line).
- **Not proven live yet:** no memory was written between the switch-on and the end of the session (`memory_embedding`
  301 rows and `memory_item` 325, as before). The first real write is the next chat turn or the nightly summary
  (about 01:20 UTC). First thing in the next session: `memory_item` grew, `memory_embedding` did not
  (`select count(*), max(created_at)` on both), and the health check is not red.
- **Filed:** `.485.48` (`RetrieverDeadlineTest` is timing-sensitive on a loaded cloud runner; it reddened one main run
  of another change, the next ones were green).

### 2026-12-28 · the old Gemini vectors deleted; first live single-store write · (mezo-r36n9.485, decision #332)

- **The owner:** „Töröld, másolattal”. Exported first to his Mac's backup folder
  (`memory_vector-gemini-2026-12-28.copy` + a README with the restore line; sha256 equal to the server's stream, 203
  rows), loaded into a throwaway local database and read back byte-identical. Then deleted in one transaction that
  would have rolled back on any count but 203.
- **After:** `memory_vector` 326 rows, all of the served generation and ready; every one of the 326 active memories
  has its vector. Going back to Gemini embeddings would now mean embedding the memories again.
- **`single-store` proven live:** the nightly run (02:30 UTC) wrote two memories to `memory_item` (325 → 327);
  `memory_embedding` stayed at 301 rows, last written 2026-12-26 01:20 UTC. 13 hourly checks since the switch-on:
  none red, 0 fallbacks.

### 2026-12-27 · Whole-programme review + four trust fixes · (mezo-r36n9.485.46, mezo-r36n9.485.47)

- **Review (owner request 2026-12-25):** two fresh-context reviewers over phases 1–4, full suite 9 126 tests green at
  `126d7c1163`, production read-only check. 14 new findings at the programme's edges (older proactive, people and
  domain-tool code the new rules had not reached): `.485.46`. Main non-code risk: about 16 chat messages since the
  programme began, so auto-learning, change history and the weekly merge have no real rows yet.
- **Fixed now (owner: „A négy fontosat most”), each with a failing test first:** A1 forgetting a „Rólam is” copy reaches
  its person fact and source turn · A3 free-text notes next to measurements (tools, the record tool's note fields, the day snapshot) follow the
  sensitivity gate, health left open · B1 a person fact is
  retired only on the user's quoted words · B2 hiding a restating message is inside the job's write transaction.
- **Eltérések:** A1 was decided as „forget = copy + origin” (mirror of the chat forget), not asked again · A3 covers the
  gate only, the fence on tool results stays in `.485.46` · B1 covers the evidence only: a notice and a way back for a
  retired person fact are a visible change and stay in `.485.46` · B2 has no switch (the normal flow is identical, only
  the failure mode changes).
- **Review of the fix (fresh context):** no Critical; three Important on A3, all fixed before the merge: the record
  tool closed ordinary titles (now note fields only), the health tools hid an injury note (health is open for
  measurement notes), and the day snapshot printed the same note ungated (now covered). Residual of B1 (a true quote
  that is not about the retired fact) is noted in `.485.46`.
- **Numbers:** full suite on the rebased code (2026-12-28, five parallel Testcontainers forks): 12 075 tests, 0 failures,
  2 skipped, the Atlas eval rows and every switch-off IT included. Each of the four fixes has a test that failed before it.
- **Switches:** none added, none flipped; the fixes sit inside `forget-v2`, `sensitivity-gate` and
  `structured-extraction`, all on in production, so they are live with the deploy.
- **Follow-ups:** the other ten findings (A2, A4–A6, B3–B8) stay in `.485.46` for 5.3. The real-model check of B1 (does
  the model quote on a retraction) belongs to the third paid run.

### 2026-12-28 · slice 5.3 — clean-up · merge 9940109be8, v3.164.1 (mezo-r36n9.485.40)

- **Forget:** the bell's messages and the weekly review's highlights lose what was forgotten (`.33`, `.46` A2); the
  exact-text and look-alike fence gaps are closed and the background writers and quoting tools are fenced (`.26`).
- **Bookkeeping:** a replaced fact keeps its own end date; one owner lock orders the fact writers; full ties rank the
  same way every time; a merged fact stands under his own words only when he said every original (`.26`, `.28` a, c).
- **Storage (the 5.2b review's notes):** the nightly repair covers character replies and drops the legacy rows of
  forgotten sources; tests pin a delete, a forget and an outage around the embedding call.
- **Removed:** `GraphPromptAssembler`, the graph block of `ChatMemoryPayload`, two settings (`.42`).
- **Review leftovers (`.46`):** A4 the weekly review lists only current, unmuted facts · A6 „múlt hétvégén” on a weekend
  · B4 the weekly merge keeps facts whose numbers or negation differ, and its undo returns the reinforcement.
- **Tests:** the filtered vector search past the index frontier is pinned on `memory_vector` (`.44`); 13 chat ITs left
  `@Transactional` and now run the real recall instead of its fallback (`.43`); one shared "async is quiet" rule (`.21`).
- **Left open, with the reason (`.46`):** A5 paraphrase guard of the weekly lessons (belongs to `.37`, decided by paid run
  3) · B1 notice and way back for a retired person fact (a visible change, needs his look OK) · B3 a missing sensitivity
  label counts as the strictest (fail-closed on purpose; loosening it is a privacy decision; 0 such rows in production)
  · B5 the nightly refresh holds the owner's lock (releasing it would reopen the forget race) · B6 the total budget only
  warns (nothing measured near it) · B7 a stopped medication rewrites 14 days (bounded by the nightly budget) · B8 speed only.
- **Closed with a reason (`.28`):** b, the source guard `UserModelConsumersTest` plus the switch-point ITs cover the
  proactive consumers · d, a repeated observation costs a line and misleads nobody.
- **iPhone:** a tap on a „Megjegyezném” / „Megjegyeztem” note that does not go through says so under the note.
- **Eltérések:** no schema change, no new switch; every behaviour change sits in the owning switch, all on in production.
- **Review round (fresh reviewer, 0 critical, 3 important, all fixed with a test that failed before):** the owner lock now
  also covers every forget, the Tudástár editor and the weekly merge, `KnowledgeFactEntity` / `LearnedFactEntity` write
  only their changed columns (`@DynamicUpdate`), and the extraction re-reads the vetoes under the lock, so a write
  decided before a forget cannot bring the fact back · a fenced record page stays one JSON object
  (`MemoryFence.wrapJson`), or the council would have dropped every stored-record read · „felejtsd el” on a person fact
  also cleans the bell and the weekly review of its „Rólam is” copy. Small ones: the undo of a merge follows the whole
  merge chain, a cut quotation shorter than 12 characters matches nobody, the repair and the writer flatten white space
  alike, the new provenance field is written only when it has a value.
- **Eval harness corrected:** two turns of one scenario day started at the same noon, so on a slow machine the second
  question landed before the first answer and the nightly repair rewrote the wrong turn. `synthesisResurfacing` of the
  all-off row came out as 12 or 16 at random. With one second between events it is always 16, on main's code too; the
  12 this slice had first stored was the lucky run, so the row says 16 now. It is the switch-off reference, where the old
  code does not know the English „Don't remember that.”; every row with `forget-v2` stays 0.
- **Numbers:** the full suite on the code before the review round (2026-12-28, five Testcontainers forks): 12 112 tests,
  2 failures, 25 errors, 2 skipped: the eval row above, and four classes whose test database dropped the connection while
  the machine was overloaded (54 of 54 green when repeated).
  Then every class the fixes touch, all 19 Atlas eval rows and `ArchitectureTest` on the final code: green. iPhone:
  2 444 package tests and 1 438 app tests green.
- **Merge with `mezo-r36n9.573`** (landed on main the same day): its compact record page goes through the same fence, and
  its two new stored blocks in the feed (today's journal, the advice card's health limits) are fenced too
  (`AtlasFeedFenceIT`). On the merged code: every companion, memory, character, proactive, boop, meal and recipe test,
  the 19 eval rows and the iPhone suites (2 470 package, 1 438 app) green. After the deploy: pod on 3.164.1, no ERROR,
  health check yellow for the same two known signals as before (`recall_embed_slow`, `retrieval_partial`), 0 fallbacks.

### 2026-12-28 · the outside watcher starts from the Mac · (mezo-r36n9.485.45)

- Installed on the owner's Mac on his word („Igen, telepítsd”): launchd agent `com.mezo.memory-watch`, hourly at :37.
- Trial through the agent itself: it dispatched run 52381356108, green, „memory health: ok”, no alert issue open. In the
  24 hours before it GitHub's own schedule had started only three runs, so it stays the second line.
- `.485.45` closed. The first start by the timer itself is due at the next :37; how to check it: runbook §Memory health.

### 2026-12-28 · soak check: the yellow signals explained; the deadline test no longer depends on load · (mezo-r36n9.485.48)

- **No slice could start:** 5.2c waits for the soak (2027-01-10 at the earliest). Soak so far: 8 recalls since the switch-on,
  all of them nightly or morning jobs, no chat question; 0 fallbacks; `memory_embedding` still 301 rows, last written
  2026-12-26 01:20 UTC; 0 red checks.
- **`retrieval_partial` (0.226 against 0.2) is a real loss, not noise:** the lexical retriever ran out of its 200 ms in 4 of 4
  extraction, 2 of 2 weekly memoir and 1 of 1 prediction recalls since 2026-12-26 (5 of 16, 1 of 7, 1 of 2 in the two
  weeks before). Chat: 0 of 45, average 97 ms, at most 163 ms. Measured read-only on production: scoring alone takes
  90–217 ms on the failing queries over about 310 memories, nearly all of it trigram work, against 2–5 ms for the
  full-text prune. It grows with the memory, so chat comes next. New issue `.485.49`.
- **`recall_embed_slow` does not describe chat:** nightly recalls are in its median, and the warm-up serves an opened chat
  only. Also in `.485.49`.
- **`.485.48` fixed (test only):** `RetrieverDeadlineTest` injects the time spent in the queue instead of sleeping through
  it, and its bounds are far from the queue cap. Against two broken variants of the class (budget counted from the
  submission; start signal ignored) exactly the matching test fails.
- **Eltérések a tervtől:** none; the soak conditions of 5.2c are unchanged.

### 2026-12-28 · background recalls get a longer search budget · (mezo-r36n9.485.49)

- **Owner OK:** „Igen, javítsd” (more search time for the background memory work, in production too; chat unchanged).
- **What changed:** `ConsumerPolicy.someoneWaits()` (chat, similar days) keeps 200 ms per retriever; every other policy gets
  `execution.background-retriever-timeout-ms`, 2 s. Rollback without a deploy of code:
  `MEZO_MEMORY_BACKGROUND_RETRIEVER_TIMEOUT_MS=200`. Background query embeddings log `recall_embed_background`, so
  `recall_embed_slow` measures questions only.
- **Reading the health check after the deploy:** both yellow signals look back 7 days, so they may stay until 2027-01-04. The
  proof is the nightly runs themselves: no lexical TIMEOUT outside chat and similar days (extraction 02:20 UTC, prediction
  05:30, memoir 05:50).
- **Review (fresh context):** nothing Critical or Important, 5 minor; four fixed (wording, a test that pins the shipped
  value, the eval arm follows the rollback, a flake window), one moved to `.485.50` (the feed's own search tools still
  count as chat).
- **Follow-up:** `.485.50`, a cheaper word search before chat reaches 200 ms (97 ms on average, 163 ms at most today).
- **Numbers:** the new test failed for all six background policies before the change. Full suite (six Testcontainers forks):
  12 239 tests, 7 failures, 6 errors, 2 skipped, in five classes; the errors are a closed test-database connection on the
  loaded machine, the failures a refused login in one class. All five classes and every class the review fixes touch
  green when repeated on the final code; every eval row holds its baseline.
- **Eltérések a tervtől:** outside the phase plan's list of fixes; asked and approved separately.

### 2026-12-30 · the word search gets a bounded cost, off · (mezo-r36n9.485.50)

- **Why now:** the issue's trigger fired. Two chat questions on 2026-12-29 (12:28 and 12:29 UTC) lost the word search at
  200 ms, the first chat timeouts since the budget split. 5.2c still waits for its soak (2027-01-10 at the earliest).
- **Cause:** `<%` over every memory takes 52–175 ms per question, and each match pays about half a millisecond for its
  similar-word score.
- **What changed:** switch `mezo.companion.atlas.bounded-word-search` (`MEZO_ATLAS_BOUNDED_WORD_SEARCH`, off). The 60 visible
  memories sharing the most words are found through the index and only they are scored; the old search runs when that finds
  nothing. Details: `companion.md` §„The word search's bound”.
- **Numbers (production, read-only, 53 stored chat questions, shipped SQL):** p50 123 → 28 ms, p95 220 → 68 ms, max 299 →
  113 ms; at twice the memories p95 95 ms (goal: under 100). First five hits equal in 53 of 53, first twenty in 50 (6
  memories missing in all). Eval row `bounded-word-search` equals `phase-4` in every metric; 20 rows now.
- **Review (fresh context):** nothing Critical, 2 Important, 3 minor. Fixed: the score was computed twice per row (`offset 0`),
  a test that could not fail for the bug it names, a candidate limit above the bound, wording. Kept: when nothing shares a
  word the old, growing cost remains.
- **Trap:** a first version matched whole words only and lost inflected forms („futás” → „futásról”); the equality test
  caught it. Any change to the word search needs an inflected word in its test.
- **`.485.49` evidence so far:** the nights of 12-29 and 12-30 had no lexical TIMEOUT in the background (170–398 ms). The third
  night and a prediction or memoir run are still missing, so it stays open.
- **Soak of 5.2c:** 0 fallbacks in the hourly checks since 2026-12-27, last `memory_embedding` write 2026-12-26 01:20 UTC.
- **Tests:** full suite (six forks) 12 304 tests, 0 failures, 6 errors, 3 skipped, in four classes, all of them a dropped
  test-database connection on the loaded machine; it ran before the review fixes. Afterwards, on the final code and rebased
  on main: those four classes, every bounded-search test, the `single-store` and `bounded-word-search` eval rows,
  `ArchitectureTest` and the tests of the changes that came in from main, all green.
- **Eltérések a tervtől:** outside the phase plan; the bound is 60, not the 80 first built (80 missed the goal at twice the
  memories). Split off: `.485.51` (the feed's own memory search still counts as chat).
- **Switch:** off in production. Rollback after a switch-on: env back to false, no data to undo.

### 2026-12-30 · `bounded-word-search` switched on · (mezo-r36n9.485.50, decision #342)

- **Owner OK:** „Kapcsold be”. Env only (`MEZO_ATLAS_BOUNDED_WORD_SEARCH` in `k8s/backend/deployment.yaml`); the code was
  already live in 3.170.0. Rollback: "false", no data to undo.
- **Proof still to come:** the first real chat questions after the switch. `memory_retrieval_run.retriever_trace` must show
  `lexical` without TIMEOUT for `CHAT_AMBIENT`.

### 2026-12-31 · the forgetting is finished, off · (mezo-r36n9.485.24, decision #350)

- **What changed:** switch `mezo.companion.atlas.forget-complete` (`MEZO_ATLAS_FORGET_COMPLETE`, needs `forget-v2`, off).
  Earlier turns that only restated the forgotten thing are hidden too; an explicit „jegyezd meg” takes the refusal back; a
  restatement stops the turn's auto-learning; a summary whose rewrite failed is owed; the undo on a person's page hides the
  message it came from. Rules: `MEMORY_LIFECYCLE_SPEC.md` §The rest of the forget.
- **Schema (additive):** `daily_summary` and `period_summary` get `rewrite_failures` and `rewrite_failed_on`.
- **Numbers:** on 20 invented topics with real vectors the sweep finds 16 of 20 answers and 8 of 20 reinforcing messages, with
  0 of 20 false hits beside the topic and 0 of 12 480 on something else (at the 0.86 veto: 15 and 0). So a message that says
  it in quite different words can stay. Eval row `forget-complete` equals `phase-4` in every metric; 21 rows now.
- **Review (fresh context):** nothing Critical, 5 Important, 6 minor, all fixed except part of the last. The sweep could take a
  later „jegyezd meg” for an earlier turn; it did not know whose detail was forgotten; a word-for-word match skipped what he
  still wants known and denials; a day that can never be written was paid for every night and held its week back; one forget
  could rewrite any number of days. Minor: refusals lifted for someone else or for nothing, an outage stored next to a
  refusal, lock order in two places, batch size. Left: the off test runs without the learning switches (the other suites
  cover those with this switch off).
- **Known limits:** at most 500 turns are read per forget, the closest first. Without a yes-question for person details, one he
  asks for during an embedding outage is stored next to a paraphrased refusal.
- **Trap:** the Mac sleeping on battery fails the eval rows with „async work did not drain in 30s”; run long suites with
  `caffeinate -i`.
- **Tests:** no single uninterrupted full run. The local full suite was stopped at 1 300 classes: other sessions' simulators had the load above 600 and test databases timed out. It showed one real failure (the undo listener was missing from `LearningPauseRegistryTest`, fixed) and 14 timed-out classes. On the code rebased afterwards those 15, the forget tests, `ArchitectureTest` and the eval rows are green (189 tests, 1 skipped), and so is everything the stopped run had not reached (2 649 tests, 2 skipped). The classes already green were not repeated after the rebase; the cloud run of the push covers them. `ForgetCompleteIT` 17, `ForgetCompleteOffIT` 1.
- **Eltérések a tervtől:** outside the phase plan. New against the slice's own plan: the two counter columns and the limit of
  15 days per forget, both from the review.
- **Switch:** off in production; the code is live in 3.174.0 (2026-12-31), the two new columns are there. Switched on the same day, see the next entry. Rollback after a switch-on: env back to false; hidden turns stay hidden and lifted refusals
  stay lifted.

### 2026-12-31 · `forget-complete` switched on · (mezo-r36n9.485.24, decision #351)

- **Owner OK:** „Kapcsold be”. Env only (`MEZO_ATLAS_FORGET_COMPLETE` in `k8s/backend/deployment.yaml`); the code was already
  live in 3.174.0. Rollback: "false"; hidden turns stay hidden, lifted refusals stay lifted.
- **Not retroactive:** the sweep for restating turns runs on forgets made from now on. Summaries still owed from an earlier
  forget are rewritten by the nightly job.
- **Proof still to come:** the first real forget after the switch.

### 2027-01-02 · contradicting facts are settled, off · (mezo-r36n9.485.25, decision #358)

- **What changed:** switch `mezo.companion.atlas.settle-conflicts` (`MEZO_ATLAS_SETTLE_CONFLICTS`, off). „Igen” on a proposal
  that contradicts a known fact ends the old fact; „Mindkettő igaz” keeps both and never offers the pair for merging;
  „Megint igaz” (`POST /api/companion/fact/{id}/reopen`) makes an ended fact current again. Rules: `MEMORY_LIFECYCLE_SPEC.md`.
- **Schema:** none. **Production, read-only, 2027-01-02:** no proposal with a named fact has ever occurred and no fact is
  ended, so the first real case is still to come.
- **Review (fresh context):** nothing Critical, 6 Important, 5 minor. Fixed: a second proposal for a fact replaced since (now
  the successor is replaced), a temporary sentence ending a lasting fact, a forget leaving the turn that replaced the fact,
  an open twin after a reopen, the second quick reopen without a message, broken words at the largest text. Minor fixed:
  the message on a muted fact, two missing tests.
- **Known limits:** „Megint igaz” has no undo; a weekly merge of three facts can still offer a pair he kept apart;
  at the largest text the chat's suggestions cover the notes until scrolled.
- **Tests:** the companion package in four parallel copies: 4 430 tests, 9 not green at first. 7 needed folders the copies did
  not have (green in the worktree), 2 were main's missing vectors (`.585`, green after the rebase). Eval row
  `settle-conflicts` equals `phase-4`. The rest of the server suite, after the switch-on: 8 550 tests, all green. iOS: kit
  2 696, app 1 494, all green. Added at the close: a reopened fact is back in the recall's graph. Not checked: spoken
  VoiceOver and the screens offline (the error messages are covered by kit tests).
- **Eltérések a tervtől:** outside the phase plan; nothing against the slice's own plan beyond the review's fixes.

### 2027-01-02 · `settle-conflicts` switched on · (mezo-r36n9.485.25, decision #358)

- **Owner OK:** „Mehet minden”, which named switching it on in production. Env only (`MEZO_ATLAS_SETTLE_CONFLICTS` in
  `k8s/backend/deployment.yaml`), after the code was live in 3.183.0 and the new app was on his phone. Rollback: "false";
  facts already replaced or reopened stay so.
- **Proof still to come:** the first real proposal that contradicts a known fact, and the first ended fact.

### 2027-01-02 · what was let go about a person can come back, off · (mezo-r36n9.485.52, decision #364)

- **What changed:** switch `mezo.people.way-back` (`MEZO_PEOPLE_WAY_BACK`, off). `person_fact` records why, when and by what a
  fact was switched off (always); with the switch on the chat note and the „Már nem érvényes” shelf say it, and „Megint
  igaz” (`POST /api/people/{personId}/facts/{factId}/restore`) makes it current again. Rules: `MEMORY_LIFECYCLE_SPEC.md`.
- **Schema:** five nullable columns on `person_fact` (`202701021900`), additive, with a rollback. **Production, read-only,
  2027-01-02:** 18 facts, 9 off, each beside a newer active one; why they are off is not recorded, so they are never offered.
- **Review (fresh context):** 1 Critical (the Release build, from a preview helper), 4 Important, 6 minor, all fixed: an
  origin the night had let go survived the forgetting of its „Rólam is” copy; forgetting one fact closed its siblings; the
  line about the newer fact outlived it; the fields were sent as null with the switch off.
- **Found while checking:** at the largest text the suggested questions covered the newest notes for good; fixed.
- **Known limits:** the nightly renewal is not announced, only listed; „Megint igaz” has no undo of its own (*Felejtsd el*
  on the person's page is the way); two states learned on one night still replace each other.
- **Trap:** `ios/Boop` code outside `#if DEBUG` in a preview file breaks only the Release build; the tests are Debug.

### 2027-01-02 · the way back for person facts is on in production · (mezo-r36n9.485.52, decision #364)

- **Order:** merged off and deployed as v3.187.0 (five new columns live, all empty, 18 facts unchanged), app on the phone,
  then this env-only switch. Owner's OK: „Mehet minden”.
- **Evidence before it:** full backend suite 13383 tests, 1 error (an eval class lost its database connection on a loaded
  Mac; green on the merged code, 588 s); 235 focused tests, BoopKit 2573 + 152 + 9 and Boop 1511 green on the merged code.
- **To watch:** the first real let-go person fact (`retired_at` set) and whether the chat and the shelf show it.
- **Rollback:** `MEZO_PEOPLE_WAY_BACK` "false"; facts brought back stay.

### 2027-01-02 · the memory searches of Atlas's own messages count as background · (mezo-r36n9.485.51)

- **What changed:** `search_personal_memory` and `find_similar_past_days` get the background budget (2 s per retriever, was
  200 ms) and the embed label `recall_embed_background` while Atlas writes a message of its own. A question's recall and the
  similar-days page are unchanged. The decision is on the request (`MemoryRequest.someoneWaits()`), no longer on the policy.
- **Eltérések a tervtől:** the issue named only the first tool; the second had the same fault. No new switch: it extends the
  budget of `.485.49`, whose env is the rollback (`MEZO_MEMORY_BACKGROUND_RETRIEVER_TIMEOUT_MS=200`).
- **Review (fresh context):** 0 Critical, 0 Important, 4 minor. Fixed: no test pinned the generator's marker
  (`StartedByAtlasRecallIT`), two texts were incomplete. Accepted: a message's recall can take up to about 14 s in the worst
  case (step limit 15 s), and its transaction lasts that much longer.
- **Reading the signal:** `recall_embed_slow` looks back 7 days, so it is free of the old mixed rows from 2027-01-09.
