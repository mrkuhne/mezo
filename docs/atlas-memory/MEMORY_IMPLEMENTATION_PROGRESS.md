# Atlas memória — implementation progress (live log)

> Read first in every `/atlas-memoria` session; append at the end of every session (skill §5).
> Format per entry: date · slice · merge sha · what changed · **Eltérések a tervtől** · numbers vs baseline ·
> switches (prod state) · follow-ups (bd ids).

## Now

| | |
|---|---|
| Current phase | **1 — Megbízható alap** (plan **approved** 2026-12-14) |
| Next slice | **1.2 Időbeli érvényesség** (`mezo-r36n9.485.2`) — new session, `/atlas-memoria`. 1.1 done 2026-12-14. |
| Phase plan | [`2026-12-14-atlas-phase-1.md`](../superpowers/plans/2026-12-14-atlas-phase-1.md) |
| Waits on the owner | nothing until the phase-1 review (switch-on request) |
| Switches in production | 6 Atlas switches exist (`mezo.companion.atlas.*`), all **off** |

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

