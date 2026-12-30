---
name: atlas-memoria
description: Session driver for the Atlas memória programme (bd mezo-r36n9.485, 2026-12-14) — turning Boop's memory into a trustworthy, time-aware, continuously evolving model of the user (eval baseline, temporal facts, forget end-to-end, trust fencing, structured extraction + decision engine, risk-based auto-learning, one user model, background synthesis, unified context budget, intent/time-aware retrieval, compaction, observability). 5 phases, 17 slices, ONE slice per fresh session; the session picks the next slice itself, one owner plan-OK per phase, and at the end updates the bd issues and the progress log with every deviation from the plan. Use when the user invokes /atlas-memoria or asks to continue the Atlas memória / memory intelligence / ATLAS work.
---

# Atlas memória — session driver

**The owner opens a fresh session, types `/atlas-memoria`, and this skill does the rest:** finds the next slice,
builds it to the end, and leaves the tracker and the progress log true for the next session. He decides once per
phase (the phase plan). Everything here was set by him on 2026-12-14; do not re-litigate it.

## Owner decisions (2026-12-14): do not re-litigate

| Decision | Source |
|---|---|
| Built **here, by Claude sessions** — one builder. Codex and the unused `mezo-zj22n` / `feat/atlas-memory` are out. | `d-2026-12-14-memoria-itt-epul` |
| **Auto-learning allowed** for explicit, non-sensitive, confident facts, **if he sees them and can revoke them**. Health, relationship and uncertain facts still wait in the Tudás inbox. | `d-2026-12-14-automatikus-tanulas` |
| **No project memory** (no separate spaces). Instead: a sensitivity gate (sensitive topics surface only when the question is about them, slice 4.2) and a topic tag on every memory (slice 2.1). Goal-bound memories are deferred until he asks. | `d-2026-12-14-nincs-projekt-memoria` |
| **One fresh session per slice**, driven by this skill; bd + the progress log carry the state between sessions. This is the owner's explicit exception to munkamenet rule 1 for this programme: a slice is "one piece of work". Within a slice the munkamenet rules apply in full (compact in place, never hand off for length). | owner, 2026-12-14 |
| **One plan OK per phase**, not per slice. Later phases are planned from what earlier ones taught, not from the 2026-12-14 draft. | owner, 2026-12-14 |
| **Ship dark, switch on with OK.** Every behaviour change merges to main behind a switch that is off in production. Turning it on in production, and every production data change, needs his named OK (usually at the phase review). | brief §16 + CLAUDE.md |
| **Paid (real-model) eval: three runs in the whole programme** — 1.1 baseline, end of phase 2 (before auto-learning goes live), close-out; narrowed set, ≤ 3 USD hard cap per run. Everything else uses the free deterministic suite. | `d-2026-12-14-fizetos-meres-3x` |
| Targets are honest: capability average ≈ 3.9 (not 4–5); "ChatGPT level" is never claimed without comparative evidence. | report §6 |

## Canon (read narrowly, in this order)

1. **`docs/atlas-memory/MEMORY_IMPLEMENTATION_PROGRESS.md`** — the live log: what each slice did, every deviation
   from the plan, measured numbers vs the baseline, open follow-ups. **Always first.**
2. `bd show mezo-r36n9.485` and the slice issue (`bd show <id>` — description, acceptance, comments, ÁLLAPOT notes).
3. The current phase plan in `docs/superpowers/plans/` (named in the progress log) — the approved *Kész, ha…* lists.
4. `docs/atlas-memory/README.md` — map of the programme docs and which slice writes which.
5. Inputs, only the part the slice needs (`grep`/`sed -n`, never whole):
   - `docs/atlas-memory/inputs/atlas-feladat.md` — the owner's master brief (§ per topic: §7 temporal, §6 write,
     §8 background, §9 retrieval, §10 context, §11 privacy, §13 eval).
   - `docs/atlas-memory/inputs/deep-research-report.md` — guidance, never a spec; adapt, don't copy schemas/prompts.
   - `docs/atlas-memory/inputs/ellenorzes-2026-12-14/recon-*.md` — code-verified terrain from 2026-12-14
     (A chat+prompts, B write pipeline, C retrieval, D data model + prod counts, E lifecycle + privacy, F user model,
     iOS UX, tests). **Re-verify anchors against current code**; they age.
   - `docs/memory-audit/` — the 2026-12-14 audit (C01–C23 scores, F01–F19 findings, S01–S12 scenarios). Use its ids.
   - `docs/superpowers/research/atlas-memoria/fejlesztesi-jelentes.html` — the owner-facing report (targets per slice).
6. `docs/features/companion.md`, `docs/features/admin-memory-explorer.md`, `docs/features/boop-ios.md` — parity.
7. `bd memories <keyword>` for the 1–3 areas the slice touches (e.g. `memory`, `liquibase`, `ios`, `deploy`).

## The slices

| Phase | Slice | bd | Draft scope (the phase plan refines it) |
|---|---|---|---|
| 1 Megbízható alap | 1.1 Mérési alap | `.485.1` | longitudinal HU/EN eval set + metrics, baseline of today's system |
| | 1.2 Idő és ellentmondás | `.485.2` | wire valid_from/valid_to/superseded; one "current" rule for every consumer |
| | 1.3 Felejtés végig | `.485.3` | forget into summaries/profile/graph/embeddings, no relearn; iOS F04/F05; quoted + English forget |
| | 1.4 Bizalom és biztonság | `.485.4` | memory fenced as data; assistant text never evidence; tool visibility parity; isolation + injection suites |
| 2 Intelligens tanulás | 2.1 Strukturált kinyerés | `.485.5` | schema'd extraction incl. explicit/inferred, temporal, sensitivity, topic tag |
| | 2.2 Döntésmotor | `.485.6` | CREATE/UPDATE/MERGE/SUPERSEDE/ARCHIVE/IGNORE/REQUEST_CONFIRMATION; code decides |
| | 2.3 Auto-tanulás + „Jegyezd meg!” | `.485.7` | risk-based auto-persist, visible + revocable (iOS chip/undo); explicit remember |
| | 2.4 Megbízható háttér | `.485.8` | durable post-commit processing (outbox), idempotent, retries |
| 3 Élő felhasználómodell | 3.1 Egy kép rólad | `.485.9` | one derived, rebuildable user model; replaces the facts-always dump |
| | 3.2 Háttérszintézis | `.485.10` | change-driven consolidation; expire temporary state; refresh summaries |
| | 3.3 Változások története | `.485.11` | "earlier X, now Y" for the model and on iOS |
| 4 Kontextus-intelligencia | 4.1 Egységes keret | `.485.12` | one total context budget, dedupe across all personal blocks |
| | 4.2 Szándék és dátum | `.485.13` | HU/EN relative dates, current vs historical intent, sensitivity gate, topic boost |
| | 4.3 Tömörítés | `.485.14` | compaction beyond the 80-message window |
| | 4.4 Gyorsítás + reranker | `.485.15` | lexical timeout fix, adaptive depth, reranker only if eval proves gain |
| 5 Éles működés | 5.1 Megfigyelés | `.485.16` | hourly memory health check, status endpoint, outside watcher (done 2026-12-27) |
| | 5.2a Egy olvasási út | `.485.17` | remove OLD/SHADOW serving and the legacy recall, no switch (done 2026-12-27) |
| | 5.2b Egy írási út | `.485.39` | writes behind `single-store` (merged and switched on 2026-12-27, decision #330; the soak for 5.2c runs from there) |
| | 5.3 Rendrakás | `.485.40` | residual fixes during the soak |
| | 5.2c + zárás | `.485.41` | drop `memory_embedding` after the soak, paid run 3, final report |

The bd issues are chained in this order (`bd dep`). The **authority is bd, not this table**: slices may be split,
merged, reordered or dropped by a phase plan; the progress log says why.

## Procedure — one session, one slice

### 0. Orient (5 minutes, no questions)
1. `gh run list --branch main --limit 3` — **a red main outranks everything**: fix it first (munkamenet).
2. Read the progress log's top block and `bd list --parent mezo-r36n9.485 --status=in_progress`.
   - An `in_progress` slice with an ÁLLAPOT note → **continue that one** (a previous session stopped mid-way). Check its
     branch (`git branch -r | grep atlas`), read the last ÁLLAPOT, go on.
   - Otherwise take `bd ready` filtered to the programme: the lowest open slice whose blockers are closed, unless the
     owner named one in his message.
   - All 17 closed or dropped → write the programme close-out (step 7) and stop.
3. Is it the **first slice of a phase** and the progress log shows no approved plan for that phase? → step 1 (phase
   plan). Otherwise → step 2 (build).
4. `bd update <id> --claim`; `bd label remove <id> allapot:tervezes; bd label add <id> allapot:epul`.
   Work in this session's worktree on `feat/atlas-<slice-code>` (e.g. `feat/atlas-1-2`) cut from `origin/main`.
   Never `cd` into the primary checkout.

### 1. Phase plan (first slice of a phase only) — the owner's one OK per phase
1. Read everything the previous phase left: its progress-log entries, deviations, measured numbers, open follow-ups.
2. `superpowers:brainstorming` with `brainstorm-recon` (investigator + researcher on `model: "sonnet"`, background).
   Recon prompts carry the phase scope, the relevant brief sections and the verification notes, and ask what changed
   in the code since 2026-12-14.
3. Write **one** spec+plan for the whole phase in `docs/superpowers/plans/YYYY-MM-DD-atlas-phase-N.md`
   (`superpowers:writing-plans`): per slice the steps, the *Kész, ha…* list (evidence-checkable, includes the eval
   numbers it must reach vs the baseline), the switches it adds, docs it updates. Plus one section
   **„Amire most adsz engedélyt”**: merges to main (always), deploys of dark code, each exact production data change
   with its rollback, enabling switches in production (normally at the phase review, not mid-phase), money for real-
   model eval runs, any iOS spike/screen. Visible iOS change → a simulator spike first (Boop canon), in the same OK.
4. Phase 1's plan session also writes `MEMORY_RESEARCH_SYNTHESIS.md`, `MEMORY_TARGET_ARCHITECTURE.md` and
   `MEMORY_IMPLEMENTATION_ROADMAP.md` (brief §4–5, §14) in `docs/atlas-memory/` — research-to-code matrix by C/F/S
   ids, dependency graph, the slice backlog. Later phase plans update the roadmap.
5. Ask the owner **in Hungarian business language** (CLAUDE.md §Communication): what he will feel after the phase,
   what it costs, the permission list, your recommendation. One message, one OK.
6. On OK: record it (`bd comments add mezo-r36n9.485 "FÁZIS N TERV OK: <his words>"`, progress log, `14-decisions.md`
   only if he decided something new), copy each slice's *Kész, ha…* into its issue (`bd update <id> --acceptance`),
   then **build the first slice in this same session** without asking again.

### 2. Build (one slice, to the end, no questions — munkamenet §After the plan OK)
- Re-verify the slice's anchors in the code (the recon notes age). `bd memories` for the area.
- TDD for logic (`superpowers:test-driven-development`). House patterns: code decides status, never the LLM;
  optional collaborators via `ObjectProvider`, fail-open; after-commit listeners swallow-and-log (until 2.4 replaces
  them); **every new behaviour behind a switch, off in production** (`application.yml` default + `k8s` env untouched
  unless the plan says so). Liquibase for schema, additive and backward compatible; never hand-edit prod.
- Eval: run the 1.1 suite (deterministic always; the real-model run when the plan says so) before and after;
  record both numbers. A slice that makes a baseline metric worse is not done.
- Memory text that reaches the model is **data, not instructions** (from 1.4 on: through the fence).
- Privacy: tests and docs use invented examples; never copy production rows; no health values anywhere.

### 3. Gates (CLAUDE.md *Kész, ha…*)
- Backend: focused ITs for what changed + `ArchitectureTest`, with `-Dmezo.test.use-testcontainers=true`; the full
  suite when the slice touches the chat turn, migrations or shared memory services. Pipe output through `tail`/`grep`.
- iOS touched: `xcodebuild test` for BoopKit and Boop (`ios/README.md`); simulator walk of the touched screen.
- `node scripts/gen-codemap.mjs` (after every merge too); `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- One fresh-context review on the most capable model for non-trivial slices (final, not per task).

### 4. Merge + deploy (AGENTS.md §Git Workflow, "no-wait, net stays")
`git pull --rebase origin main` → `git checkout --detach origin/main && git merge --no-ff feat/atlas-<code>` →
regenerate codemap → `git push origin HEAD:main` → delete the branch. Subject carries the id:
`feat(memory): <what> (mezo-r36n9.485.N)`. Dark code deploys with the normal pipeline; check `deploy` is green and
the pod runs the release. Production data changes and switch flips only as the approved plan names them.

### 5. Update the tracker and the progress log — **every session, also when stopping mid-slice**
This is how the next session and the owner follow the programme. Never skip it.
1. **Progress log** (`docs/atlas-memory/MEMORY_IMPLEMENTATION_PROGRESS.md`): append the slice entry in its format —
   date, slice, merge sha, what changed (2–4 lines), **Eltérések a tervtől** (each deviation: what, why, effect on
   later slices), measured numbers vs baseline, switches added and their production state, follow-ups (with bd ids).
   Update the top block (current phase, next slice, phase-plan link, what waits on the owner).
2. **The slice issue:** `bd update <id> --notes "Eltérések: …"` (same deviations, short), then `bd close <id>
   --reason "<result + sha>"`; state label `allapot:elesitesre-var` if it waits for a switch flip, else
   `allapot:lezarva`. Stopping mid-slice instead: commit + push the branch, `bd comments add <id> "ÁLLAPOT: ≤10 lines
   (branch, last commit, done, exact next step, traps)"`, leave it `in_progress`.
3. **Ripple:** if a deviation changes a later slice, update that issue's description now (`bd update <later> --description`
   or a comment) and say so in the log. New work found → a new child issue under `mezo-r36n9.485`; something
   dropped → `bd close --reason "dropped: …"` + log line.
4. **Docs the slice owns** (README §Doc map): update them in the same merge. Product-visible change → `docs/features/boop-ios.md` and the
   roadmap milestone (no Notion: frozen 2026-12-18).
5. Session close per CLAUDE.md: `node scripts/check-beads-backup.mjs --fix` + commit, `bd dolt push`, `git push`,
   `git status` clean.

### 6. Report to the owner (Hungarian, business language)
What he can now notice (or "nothing visible yet, it is switched off — here is what the measurement shows"), the
numbers vs baseline, the deviations in one line each, what the next session will do, and what waits on him. End with
the munkamenet záró blokk; **Hol folytasd** = "új munkamenet, `/atlas-memoria`". `PushNotification` if available.
**Last slice of a phase:** a phase review instead — before/after eval table, what to switch on in production (ask
for that OK with the exact list), and the next phase plan comes in the next session.

### 7. Programme close-out (all slices done)
Re-score C01–C23 against the baseline with evidence, finish the 10 ATLAS docs, close `mezo-r36n9.485`, final report.

## Traps (paid for already)

- **Prod differs from the code defaults:** OpenAI chat + `text-embedding-3-small` 768 dims (code defaults Gemini).
  Check `k8s/backend/deployment.yaml` before reasoning about "what prod does". There is one recall since 5.2a: no
  serving mode to check any more.
- **Mixed embedding generations** in `memory_vector` (gemini + openai rows). Never compare across generations; the
  legacy fallback path is where that leaks.
- Temporal columns already exist but are never written — 1.2 is mostly wiring, not new schema.
- Liquibase: a bare jsonb `?` is a JDBC placeholder — use `jsonb_exists()` (memory).
- Focused ITs miss ArchUnit and the codemap; merges silently drop CODEMAP entries — regenerate after every merge.
- Backend full suite only with Testcontainers; background Bash timeouts don't kill a run — never start a second
  suite in the same tree.
- Time-relative fixtures break after midnight — anchor to the queried day (matters for every temporal test).
- `@Transactional` turn + optional pgvector read → use a savepoint (bd memory
  `optional-db-reads-inside-a-turn-tx-use-jdbc-savepoint`).
- The primary checkout sits on `feat/atlas-memory` (unused, another tool's): never work there, never delete it.
- Embedding outage 2026-10-21 went unnoticed ~3 weeks (mezo-lb2yb) — check the embedding pipeline is alive before
  trusting any retrieval measurement.
- `uq_period_summary` is a FULL unique constraint (not partial like `daily_summary`): a soft-deleted week/month row
  blocks its regeneration — hard-delete it (and its legacy `memory_embedding`) right before rewriting (1.3).
- A chat turn's `memory_item` is written by an async after-commit hop (`MemoryProjectionListener`); a sweep right
  after a forget can run before it lands — the writer itself must refuse a hidden source (1.3, forget-v2).
- A bulk JDBC `UPDATE … is_deleted` on a JPA-managed row can be undone by a later Hibernate flush — soft-delete
  through the entity when the same transaction holds it.
- Every new `@Scheduled` job or event listener must be classified in `LearningPauseRegistryTest.REGISTRY` (LEARNS needs a
  gate test) — only the full suite catches it (2.4).
- No raw `IllegalStateException` / `RuntimeException` outside techcore (`ArchitectureTest`): throw
  `SystemRuntimeErrorException(SystemMessage.error("KEY"))` with the key in both `messages_*.properties` (2.4).
- A recovery that re-embeds "vetoes without a vector" must not touch inbox rejections: they have no vector on purpose
  (a vector makes a paraphrase hide the user's message) — carry the forget's own veto ids (2.4 review).
- A switch that re-admits a retriever must be read inside `retrieve` too, not only in `appliesTo`: tests (and any
  direct caller) call `retrieve` without it, and "off = byte-identical" then breaks only in the full suite (3.1).
- The eval's `memoryChars*` count the stable prefix twice (system prompt + `stableContext`); use `promptChars*` for a
  real prompt size and never promise a percentage on the old measure (3.1).
- A duplicate rule that drops a line from the prompt needs clause + word-order checks: sharing every word is not
  saying the same thing (3.1 review).
- A test hook that edits a fact from inside a service's `REQUIRES_NEW` transaction joins that transaction: a JDBC
  read in the same call does not see the unflushed change. Simulate "the owner acted meanwhile" on another thread (3.2).
- The eval's generic tool surface also returns dated history (old turns, summaries); measure "told as current" on the
  prompt + `factToolKeys`, and remember that a scenario's `forbidden` key means "forgotten" only in forget families (3.2).
- `knowledge_fact` has no edit timestamp: "did the owner change it meanwhile" is a compare-and-set stamp
  (`FactStampQuery`), never a clock comparison (3.2).
- The eval rows without `forget-v2` carry 8 known `runnerErrors` (info); that is the baseline, not a new failure.
- A new eval row needs its `baseline.json` row before the first run (copy the row it extends); the run writes
  `target/atlas-eval/<row>/report.json` first, so the new metrics are read from there and added to **every** row (3.3).
- An eval "reach" metric must read only what the model would get (the prompt, the tool asked with the question) — a
  second unasked tool call or the owner's API in the same set makes the metric unable to fail (3.3 review).
- `AtlasMemoryProperties` is positional: a new field breaks every `new AtlasMemoryProperties(...)`, five of them
  written fully qualified over several lines — grep for `AtlasMemoryProperties(` across `src/test`, not for the import (3.3).
- `xcodebuild -destination 'name=iPhone 17 Pro Max'` fails when that device is not on the newest runtime; pass `id=<udid>` (3.3).
- Run `bash .github/scripts/cheap-gates.sh` before the merge: `lint-docs` alone is not the lint job. A backfill
  script needs `-- lint-liquibase: allow-insert` **when it is written** — once it has run in production the file
  cannot change (checksum), only the exemption list in `scripts/lint-liquibase.mjs` can (3.3: main was red for it).
- A new or changed scenario text has no recorded vector: rows `real-vectors*` fail and name it. Record again
  (`AtlasVectorRecorderIT`, paid, under a cent) and never add a fallback (4.5).
- `report.json`'s `baselineShape` already carries the row name: copy its inner object into `baseline.json`. A nested row
  breaks the parse of the whole file, so every eval row fails (4.5).
- `FactNeighbourLookup.conflictCue` is live in the decision engine: a wider cue changes production without a switch.
  `saidDiffers` is the guard's own (4.5).
- `PersonFactExtractionService` stores without a yes: a „near, ask him” outcome does not exist there (4.5).
- **Start of every phase-5 session:** the newest rows of `memory_health_check` and the open `memory-health` issues
  (runbook „Memory health”). A red one outranks the slice.
- JSON is Jackson 3 (`tools.jackson.*`); `com.fasterxml.jackson.databind.ObjectMapper` is not a bean and kills every
  IT context (5.1).
- A table without `created_by` is not emptied by the user delete: add it to the `TRUNCATE` list in `ResetDatabase` (5.1).
- A new test file makes `docs/CODEMAP.md` stale too: regenerate before every push (5.1).
- When other sessions overload the machine the full suite never ends locally: open a PR, let `ci` run the whole suite
  in the cloud, then merge locally as usual (5.1: 11 998 tests in about 40 minutes).
- A script that can post to GitHub is tried with a stubbed `gh` on `PATH`, never against the real repository: a local
  trial with the wrong dry-run value opened two false-alarm issues (5.1).
- An env entry that the OLD image still needs is removed in a second push, after the new image is live: the env of a
  push lands minutes before its image, and the old image falls back to its code default in between (5.2a).
- GitHub starts this repository's scheduled workflows hours late, sometimes never: a watcher needs many slots (hourly)
  and its own throttle, and "the schedule ran" is checked with `gh run list --event schedule` (5.2a).
- A new line in the shared test settings (`src/test/resources/application.properties`) needs its entry in
  `EvalProductionArm` (undone or knowingly kept): rerun `EvalProductionArmTest`, plus every `*GuardTest` and
  `*PropertiesIT`, before pushing any test-settings change (5.2a: main was red for it).
- A test that asserts WHAT is recalled must not run under production's 200 ms retriever budget: a slow runner times
  the dense retriever out and the turn carries no memory. The shared test settings give 5 s; only a deadline test
  sets 200 (5.2a).
- A positional settings record that loses a component breaks every test constructor by one `null`: count the
  arguments (`CompanionProperties`, `MemoryPlatformProperties`) (5.2a).
- The eval's baseline check is a ratchet (no metric worse), not equality. „Row X equals row Y” is proven by comparing
  `target/atlas-eval/<row>/report.json` → `baselineShape` with row Y of `baseline.json`, key by key (5.2b).
- A new Atlas switch goes LAST in `AtlasMemoryProperties`, with the old-arity constructor kept beside the canonical one
  (`@ConstructorBinding`): the 25 test constructors stay as they are and mean „off” (5.2b; both go in 5.2c).
- With `single-store` on the after-commit projection is the only write: a `@Transactional` test stores nothing, and a
  source deleted before its first write has no owner to suppress (the listener's re-check and the nightly orphan sweep
  cover it) (5.2b).
- GitHub's scheduler is not a clock for this repository: the outside memory watcher is started hourly by the launchd
  agent `com.mezo.memory-watch` on the admin Mac (`scripts/install-memory-watch-agent.sh`); check
  `gh run list --workflow memory-watch.yml --limit 3` for a run in the last two hours (`.485.45`).
- A change to the word search needs an inflected word in its test („futás” → „futásról”), and its production timing must
  run the shipped SQL with the visibility check, `offset 0` fences included: a simplified copy measured half (`.485.50`).
- Add new traps here (short, one line each) when a slice pays for one.
