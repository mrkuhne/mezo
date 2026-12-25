# Atlas memória — Phase 5 „Éles működés” Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, house rule), one slice per fresh
> `/atlas-memoria` session (5.1 is built in the plan session). Slices are planned to task + interface level; each
> session re-verifies the anchors first (skill §2) and adds TDD steps as it goes. Steps use checkbox (`- [ ]`) syntax.

**Goal:** a memory fault is noticed within hours, not weeks, without the owner looking for it; and the memory has one
store and one vector space, so nothing can be read from, written to or forgotten in a second copy.

**Architecture:** an hourly, code-only health check inside the server reads what the tables already record, runs one
real embedding as a canary and stores its verdict (signal keys and numbers, never text). Three readers use that one
verdict: a watcher outside the cluster that raises the alert, the morning report, and the metrics endpoint. The legacy
path leaves in three separate releases: reads, then writes, then the data.

**Tech Stack:** Spring Boot / Java 21, Postgres + pgvector, Liquibase, Micrometer, JUnit + AssertJ + Testcontainers,
GitHub Actions (the watcher), Python (the morning report). iOS untouched, no visible screen change.

**Owner OK 2026-12-25:** „Igen, mehet” (decision #TBD).

**Spec:** this document (phase spec + plan in one, `atlas-memoria` skill §1.3). Inputs: brief
`docs/atlas-memory/inputs/atlas-feladat.md` §12 and §14 phase 5; audit C19, C21; research rows R30, R31;
`MEMORY_IMPLEMENTATION_PROGRESS.md`; production measurements below.

## What production shows (2026-12-25, counts and timings only)

- **Nothing alerts today.** The cluster's alert manager has a „blackhole” receiver: none of its 14 rules has ever
  reached anybody (`docs/infrastructure/runbook.md` §Alerting). The two memory alerts built after the embedding outage
  of 2026-10-21 (three weeks unnoticed, `mezo-lb2yb`) went away with the admin pages on 2026-11-19.
  `MemoryHealthQuery` still exists and has no caller.
- **The iPhone cannot be pushed:** 0 registered devices; remote push waits for the paid Apple membership
  (`mezo-r36n9.19`). The bell in the app has its own closed set of cards.
- **The morning report** already shows memory counts, vector states and a „half-failed search” signal, but it runs on
  the owner's Mac (no report when it sleeps) and nothing in it watches embedding calls, lost writes or the job queue.
- **Retrieval, 30 days:** 218 runs, all `NEW`; partial failures 25 of 29 runs in the week of 11-23, 1 of 20 in the week
  of 12-21. Embedding calls, 14 days: 84 question embeddings and 28 memory embeddings, all successful. Durable jobs:
  16 done, 0 failed, 0 waiting.
- **Used memories:** 27 answers have an attribution, 6 failed, 6 skipped. No chat question since the phase-4
  switch-on, so there is no live number for phases 3 and 4 yet, and „quiet” must not read as „dead”.
- **Longest conversation:** 31 messages, 20 384 characters (compaction trigger: 60 / 70 000).
- **Legacy store:** `memory_embedding` holds 300 rows and is **still written on every path** (last chat turn
  2026-12-25). Its recall is unreachable in production: the serving mode is `NEW`, and with the sensitivity gate on, a
  failed unified recall answers from facts only.
- **Vector space:** `memory_vector` holds 323 current rows (OpenAI) and 202 active Gemini rows. Every Gemini row's
  memory also has a current vector: the old ones are duplicates nothing serves. One active memory has no current
  vector: a suppressed chat turn of 2026-09-19.

## Intent, goals, non-goals

- **Intent:** close the programme with a memory that tells somebody when it breaks and has no second copy to drift.
- **Goals:** (1) a hard fault raises an alert within 6 hours, also when the whole server is down; (2) one daily place
  shows the quality signals; (3) one read path, one write path, one vector generation; (4) forgetting keeps covering
  both stores for as long as the old one exists.
- **Non-goals:** dashboards; percentage or burn-rate alerts (a few questions a day is too little); a model-judged
  quality score on live answers; conversation compaction (4.3 stays deferred, 5.1 reports its trigger); any change to
  what Atlas answers; a visible iOS change.
- **Anti-goals:** an alert that fires because he did not chat; a check that writes into the memory it watches; a
  rollback that brings back something he asked to forget; personal text in a metric, an issue or a workflow log (the
  repository is public).

## Approaches considered (phase level)

| | What it is | Why (not) |
|---|---|---|
| **A — chosen** | Health check in the server + a watcher outside the cluster that opens a GitHub issue + the morning report | Works without anything from the owner, costs nothing, and the watcher survives a dead server. Reuses the `deploy-watch` pattern he already gets notices from |
| B | Wire the cluster's alert manager to Telegram | Good second channel and it would also wake the 14 existing rules, but it needs a bot token from the owner and it dies with the cluster. Prepared here (metrics + rule), switched on whenever he gives the token |
| C | A card in the app's bell | Seen only when he opens the app, and it is a visible iOS change with its own look OK. Not now |
| D | An outside monitoring service | A new account and a new dependency for what a scheduled workflow already does |

For the legacy path: **three releases** (reads → writes → data) against one. One release removes the rollback: after a
table drop nothing can be switched back. Keep-and-filter as the end state is rejected: two generations of vectors
are never comparable, and the filter is one forgotten `WHERE` away from mixing them.

## Prior art (researcher, 2026-12-25 — filtered)

No public account of what the big memory products monitor was found; the signal set below is our own choice.

- **Adopted — artificial requests for low traffic** ([Google SRE workbook](https://sre.google/workbook/alerting-on-slos/)):
  a scheduled probe through the real provider; alert on consecutive failures and on counts and ages, never on rates.
  Probe results stay apart from real traffic, and a green probe does not excuse real failures.
- **Adopted — a watcher outside what it watches** ([Healthchecks.io docs](https://healthchecks.io/docs/monitoring_cron_jobs/)):
  silence is the alarm. Ours is a scheduled workflow instead of a new service.
- **Adopted — cheap rule-based retrieval signals** ([Last9](https://last9.io/blog/rag-pipeline-observability/)):
  timeouts, empty results, per-stage latency, labelled by model version. **Rejected:** live model-judged context
  precision.
- **Adopted — re-embed into one space, gate on the eval set, keep a rollback window**
  ([migration write-up](https://codekrypt.in/blog/embedding-model-migration-reindex-rag)). The re-embedding itself is
  already done here (every Gemini row has a current sibling); what is left is the removal.
- **Adopted — expand and contract** ([Datadog](https://www.datadoghq.com/knowledge-center/manage-schema-changes/)):
  stop reads, stop writes, drop in a later release, after an export and a tested restore. Soak: at least 14 days
  **and** 30 real recalls, because calendar time proves little at this traffic.

## Codebase terrain (investigator, 2026-12-25 — filtered; re-verify anchors per slice)

Java paths under `backend/src/main/java/io/mrkuhne/mezo/feature/companion/`.

- **Metrics:** Actuator + Prometheus on :8081, scraped (`k8s/monitoring/vmservicescrape-backend.yaml`); no memory
  meter. Patterns: `feature/mail/service/MailHealth.java`, `feature/penz/service/PenzProviderHealth.java`; rules in
  `k8s/monitoring/vmrule-mezo.yaml`.
- **Recorded already:** `memory_retrieval_run` (`error_code`, `duration_ms`, `retriever_trace` with per-retriever
  `error`; 30-day retention); `ai_message.recalled_memories` (`attribution` + per-item `used`,
  `service/AnswerAttribution.java`); `ai_message.context_manifest`; `memory_job` (status, attempts; done rows go after
  14 days); `memory_vector` (`status`, `embedding_version`); `llm_log_history` (`embed_memory/document`,
  `companion_recall/recall_embed`, with status); `memory_item.sensitivity` (NULL = unlabelled).
- **Not recorded:** a recall that fell back to facts (`memory/service/ChatMemoryContextAdapter.java` only logs it);
  conversation length; a failed embedding leaves no row at all (the listeners swallow), so vector counts alone would
  miss an outage.
- **Morning report:** `scripts/napi-jelentes/collect.py` (`memory_section`, `retrieval_section`, `jobs_section`),
  `render.py` (`signals`, `sec_memory`); runs from `origin/main`, so a merge is live the next morning.
- **Watcher pattern:** `.github/workflows/deploy-watch.yml` + `.github/scripts/deploy-alert.sh` (one deduplicated
  issue, closed on recovery, dry-run input).
- **Legacy writer:** `embedding/MemoryEmbeddingWriter.java` is the only writer of `memory_embedding` **and** the only
  publisher of `MemoryProjectionEvent`, which creates the `memory_item`. Idempotency, edit detection, revive and
  delete all key on the legacy row (also `embedding/NoteEmbeddingCatchUp.java`). Callers: the turn, journal,
  gratitude, decision and reflection listeners, `DailySummaryJob`, `ConsolidationJob`, `ForgetPropagationListener`,
  `synthesis/SummaryRefreshService`, `feature/character/service/CharacterReplyWorker`.
- **Legacy readers:** `service/PromptMemoryAssembler` through `repository/MemoryEmbeddingAnnQuery`, reached only from
  `ChatMemoryContextAdapter.legacy()`; `repository/ForgetPropagationQuery` hard-deletes legacy rows of deleted period
  summaries; `MemoryEmbeddingRepository.toVectorLiteral` is a static helper two other classes use.
- **Serving mode:** `memory/dto/RetrievalServingMode` OLD / SHADOW / NEW, branches in `ChatMemoryContextAdapter` and
  `MemoryShadowRunner`. **The test default is OLD** (`backend/src/test/resources/application.properties`), about 13
  IT classes pin or assume it, and 98 test files reach the legacy table through `MemoryEmbeddingPopulator`.
- **Generations:** `memory_vector.embedding_version`, filtered in the dense, neighbour, vector-point and source-repair
  queries; `MemoryReembeddingJob` fills what is missing for the configured version (hourly in production).
- **Traps:** a new `@Scheduled` job must be classified in `LearningPauseRegistryTest.REGISTRY` (`neutral()`); no raw
  `RuntimeException` outside techcore; the repository is public, so the watcher prints codes only.

## Slice 5.1 — Megfigyelés (`mezo-r36n9.485.16`)

Switch `mezo.companion.atlas.memory-health` (`MEZO_ATLAS_MEMORY_HEALTH`), default off. **It goes on in production in
this slice** (permission list item 2): it only watches.

### Design

New package `companion/memory/health`.

- `MemoryHealthService.check()` builds a `MemoryHealthReport` (time, status GREEN / YELLOW / RED, one entry per signal:
  key, level, value, limit) and stores it in the new table `memory_health_check` (`checked_at`, `status`, `signals`
  jsonb, `canary_ms`). Keys and numbers only. Rows older than 90 days go with the existing retention job.
- `EmbeddingCanary`: embeds one fixed neutral sentence through the production embedder (logged as
  `memory_health/canary_embed`), asserts the dimension and the configured version, then runs one nearest-neighbour
  query on `memory_vector` to prove the index path answers. It writes no memory, no vector and no retrieval run.
- `MemoryHealthJob`: `@Scheduled`, hourly, `neutral()` in the learning-pause registry, one check at a time.
- Micrometer gauges `mezo_memory_health_status`, `mezo_memory_health_signal{signal}` and the time of the last check;
  two rules in `vmrule-mezo.yaml` (`MemoryHealthRed`, `MemoryHealthSilent`). They deliver once a receiver exists.
- A recall that falls back to facts is recorded as a retrieval run with `error_code = MEMORY_RETRIEVAL_FALLBACK`.
- `GET /api/companion/memory/health/status` for the watcher: a constant-time check of the header token against
  `MEZO_MEMORY_HEALTH_TOKEN`; answers status, check time and signal keys; 404 with the switch off or no token set.
- `.github/workflows/memory-watch.yml` (every 6 hours + manual with `dry_run` and `simulate`) and
  `.github/scripts/memory-watch.sh`: unreachable, not 200, a check older than 3 hours or RED opens one deduplicated
  `memory-health` issue naming the signal keys; GREEN closes it with a comment.
- Morning report: a „Memória egészsége” block and its red / yellow signals read the stored checks of the last day; the
  existing memory blocks stay.

**Signals** (first limits; reviewed after two weeks of stored checks):

| Key | Level | Fires when |
|---|---|---|
| `embed_canary` | red | the canary failed in two checks in a row |
| `embed_errors` | red | 3 or more failed embedding calls in 24 hours and no success after the last failure |
| `vectors_missing` | red | an active, not suppressed memory older than 2 hours has no ready vector of the configured version |
| `writes_lost` | red | a chat turn or a daily summary older than 2 hours has no memory row where the rules expect one |
| `jobs_dead` | red | a durable job is failed or abandoned, or waits for more than 2 hours |
| `background_silent` | red | a nightly memory job left no trace within twice its interval |
| `generation_mismatch` | red | the configured embedding version is not the one the thresholds were measured on |
| `retrieval_partial` | yellow | over 20 % of at least 10 recalls in 7 days lost a retriever |
| `retrieval_fallback` | yellow | any recall in 7 days fell back to facts |
| `recall_embed_slow` | yellow | the p50 of the question embedding after a pause over 5 minutes is above 500 ms (7 days, at least 5 samples) |
| `used_share` | yellow | under 5 % of the memories shown to at least 10 attributed answers were used (30 days); the value is always reported |
| `attribution_failed` | yellow | over 20 % of the attributions of 30 days failed |
| `unlabelled` | yellow | a memory older than 2 hours has no sensitivity label |
| `long_conversation` | yellow | a conversation reached 60 messages or 70 000 characters (the trigger of 4.3) |
| `quiet` | info | days since the last chat question; never an alert |

### Kész, ha… (5.1)

- [ ] Switch off: no check runs, no row, no metric, the status endpoint answers 404; all eval rows equal the baseline.
- [ ] Each signal has a test that makes it fire and one that keeps it silent; `quiet` never raises the status.
- [ ] Fault injection: a failing embedder gives RED after the second check and GREEN after it recovers; the canary
      leaves `memory_item`, `memory_vector` and `memory_retrieval_run` untouched (counts before and after).
- [ ] A stored check, a metric label, the endpoint body and the issue text carry no memory text (test over a seeded
      memory with a marker string).
- [ ] The endpoint rejects a missing or wrong token and never throws on a failing check.
- [ ] The watcher script: dry runs for `green`, `red`, `stale` and `unreachable` print the right action; the real run
      after the deploy is green.
- [ ] Morning report: `test_report.py` covers the new block and signals; `check_privacy.py` passes; a local run of the
      report shows the block.
- [ ] Gates: focused ITs + `ArchitectureTest` + `LearningPauseRegistryTest` with Testcontainers; the full suite
      (a new job, a new endpoint, a change in the chat recall adapter); `bash .github/scripts/cheap-gates.sh`;
      `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] Docs: `docs/features/companion.md` (health check), `docs/infrastructure/runbook.md` (what each signal means and
      what to do), `MEMORY_MIGRATION_AND_ROLLOUT.md` (switch, table, token), `MEMORY_EVALUATION_BASELINE.md` (the live
      numbers of phases 3 and 4 if a question arrived), roadmap, progress log.
- [ ] Fresh review on the most capable model, findings handled.
- [ ] Shipped: merged, `deploy` green, the pod carries the switch and the token, the first production check row is
      there with every signal evaluated, the watcher's first scheduled run is green, and a simulated red dry run
      shows the issue it would open.

### Tasks (5.1)

- [ ] Re-verify anchors; `bd memories` for `memory`, `deploy`, `liquibase`.
- [ ] Liquibase: `memory_health_check` (additive). Properties: switch, cron, token, limits.
- [ ] Signals query (extend or replace the unused `MemoryHealthQuery`), TDD per signal.
- [ ] `EmbeddingCanary`, `MemoryHealthService`, `MemoryHealthJob`, registry entry, retention.
- [ ] Fallback recorded as a run; gauges; the two rules.
- [ ] Status endpoint + token; sealed secret and the repository secret (permission list item 4).
- [ ] Watcher workflow + script with dry runs.
- [ ] Morning report block + tests.
- [ ] Docs, gates, review, merge, deploy, switch on, live evidence, tracker and log.

## Slice 5.2a — Egy olvasási út (`mezo-r36n9.485.17`)

No switch: production already behaves this way (mode `NEW`, gate on), so this release removes code that cannot run
there. Rollback is a revert.

- Remove `RetrievalServingMode` OLD and SHADOW, `MemoryShadowRunner`, the legacy recall in `PromptMemoryAssembler` and
  `MemoryEmbeddingAnnQuery`. A failed unified recall answers from the facts the question's areas allow, with or
  without the gate, and is recorded (5.1's `retrieval_fallback`).
- Move `toVectorLiteral` out of the legacy repository. `MEZO_MEMORY_SERVING_MODE` leaves the deployment.
- Tests: the default becomes the unified path; the about 13 classes that pin OLD move or go (`ChatMemoryShadowRolloutIT`,
  `PromptMemoryAssembler*IT`, `MemoryEmbeddingAnnQueryIT`, `AmbientRecall*IT`).

**Kész, ha… (5.2a):** every eval row equals its baseline (no committed number moves); no production class reads
`memory_embedding` for recall (`grep` evidence + an ArchUnit rule); a failing unified recall gives a facts-only prompt
and one fallback run (test); full suite green; docs (`companion.md`, `MEMORY_DATA_MODEL.md`,
`MEMORY_MIGRATION_AND_ROLLOUT.md`); fresh review; shipped and the health check green after the deploy.

## Slice 5.2b — Egy írási út (`mezo-r36n9.485.39`, new)

Switch `mezo.companion.atlas.single-store` (`MEZO_ATLAS_SINGLE_STORE`), off in production.

- With the switch on, a source is written straight to `memory_item` + `memory_vector`: idempotency, edit detection,
  revive, suppress and delete key on `(source_kind, source_id, chunk_index)` and the content hash. No
  `memory_embedding` row is written. With the switch off the writer is byte-identical to today.
- `NoteEmbeddingCatchUp` and the training sweep find what is missing in `memory_item`.
- Forget keeps deleting from **both** stores while the table exists (a rollback must not bring anything back).
- Tests: `MemoryEmbeddingPopulator` gets a single-store twin; the writer ITs run in both modes.

**Kész, ha… (5.2b):** a new eval row `single-store` (`phase-4` + the switch) equals `phase-4` on every metric; with
the switch on, each source kind (chat turn, journal, gratitude, check-in note, reflection, daily / weekly / monthly
summary, character reply, activity note) is written, edited, deleted and forgotten with no `memory_embedding` row and
one embedding call; with the switch off, the rows written are identical to `main`; a forget with the switch on leaves
nothing in either store; full suite green; docs; fresh review; shipped dark.

**Phase review (end of 5.2b's session):** before / after table; the stored health checks of the phase; then the
switch-on list put to the owner: `MEZO_ATLAS_SINGLE_STORE=true`, and the removal of the 202 duplicate Gemini vectors
after an export to his machine.

## Slice 5.3 — Rendrakás (`mezo-r36n9.485.40`, new)

One session during the soak. Fix: `.485.33` (a forgotten fact's text stays in an old bell message),
`.485.36` and `.485.21` (tests that fail around midnight or on one idle sample), `.485.26` and `.485.28` (minor
hardening from the reviews). `.485.25` closes when the owner has seen the „Már nem érvényes” shelf. `.485.24` and
`.485.37` are measured by the third paid run and decided at the close-out. `.485.30` (a „trait” kind for person
facts) is a feature of its own: it moves from this programme to the Atlas epic.

**Kész, ha… (5.3):** each fixed issue has a failing test first and is closed with its evidence; no eval number worse;
full suite green, also started inside the first hour after midnight for `.485.36`.

## Slice 5.2c + close-out — Egy tár, lezárás (`mezo-r36n9.485.41`, new)

Not before **14 days and 30 real recalls** after the `single-store` switch-on, with zero fallbacks and zero legacy
writes in the stored checks.

- The owner's named OK, asked then with fresh counts: drop the table `memory_embedding` (export + a restore tried on a
  scratch database first), through Liquibase.
- Remove the legacy entity, repository, populator, the both-stores forget branch and the `single-store` switch.
- The third paid run (≤ 3 USD), the re-score of C01–C23 with evidence, the ten programme documents finished, the
  final report, `mezo-r36n9.485` closed (skill §7).

**Kész, ha…:** no reference to `memory_embedding` outside Liquibase history; `memory_vector` holds one generation;
every eval row equals its baseline; the restore of the export was shown to work before the drop; health check green
for a week after; the close-out report delivered.

## Order and size

5.1 (this session) → 5.2a → 5.2b + phase review → 5.3 (during the soak) → 5.2c + close-out. Five more sessions.
4.3 compaction stays deferred; 5.1 raises `long_conversation` when its trigger arrives.

## Amire most adsz engedélyt (5. szakasz)

1. **Beolvasztás a fő ágba és élesítés** minden szelet után, kérdés nélkül.
2. **A memória-figyelő bekapcsolása élesben, rögtön az első szelet végén.** Ez csak figyel: Atlas válaszain semmit
   nem változtat, a memóriába nem ír.
3. **Adatbázis-bővítés (additív):** egy új tábla a figyelő óránkénti eredményeinek (jelzések és számok, szöveg nélkül,
   90 napig). Visszaállítás: a tábla eldobása.
4. **Egy új belső jelszó** a figyelő állapotlapjához: a szerveren titkosítva, a GitHubon titokként tárolva. Rajta csak
   annyi olvasható, hogy rendben van-e a memória.
5. **Riasztás GitHub-értesítésként,** ugyanúgy, ahogy a meghiúsult telepítésről most is kapsz: hat óránként egy külső
   ellenőrzés fut, baj esetén egy bejegyzést nyit, és lezárja, amikor helyreállt. A tárhely nyilvános, ezért a
   bejegyzésben csak a jelzés neve áll, személyes adat soha.
6. **A reggeli jelentés bővítése** egy „Memória egészsége” résszel.
7. **A régi keresési út kódjának eltávolítása** (5.2a): élesben már most sem fut, ezért nincs mit kapcsolni rajta.
8. **Pénz:** a próbahívás havonta 1 cent alatt marad. A harmadik, utolsó fizetős mérés a program lezárásakor jön,
   legfeljebb 3 dollár (ezt 2026-12-14-én már eldöntötted).
9. **A maradék apróságok sorsa** az 5.3 szerint: öt kisebb hibát javítok, kettőt a záró mérés dönt el, egy új
   funkcióötlet kikerül a programból a rendes Atlas-teendők közé.
10. **Nem kérek most:** az új írási út éles bekapcsolását, a 202 fölösleges régi vektor törlését és a régi tábla
    eldobását. Ezeket a maguk idejében kérem, friss számokkal és mentéssel.
