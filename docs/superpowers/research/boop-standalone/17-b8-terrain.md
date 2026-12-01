# 17 — B8 codebase terrain (2026-12-01, code at `ff2f5f31e`, `mezo-r36n9.18`)

Replaces reports 06–08 where they differ. Investigator agent report. **[V]** = also checked in the main session;
everything else is the agent's reading. `CP` = `backend/src/main/java/io/mrkuhne/mezo/feature/companion`.

**Chat context**
- [V] Default path is conversation-first (`ChatService.routeAndAssemble` → `conversationContext`). `conversation_plan`
  calls are in the production log for the last 14 days. It pushes: date / anchored day, the Boop day block, personal
  context, confirmed facts, people recalled by name, and the conversation-memory and forget blocks.
- [V] That path returns `ChatMemoryPayload.empty()`, so no memory search runs by itself.
- [V] `BoopDayContext` covers calendar times without titles, meals, HRV and steps. A grep of that file for season and
  capacity found nothing; other classes it calls were not read.
- Season and capacity are read through the `get_season` / `get_capacity` tools; `companion.md:24` ("in both variants")
  does not match this path. Their lines, `[Karakter]` and reflections are in `ContextSnapshotAssembler` and the old
  `turnContext`. No money or mail chat tool was found (searched `CP/tools/*.java`, `CP/service/*Context*.java`).
- The server has `POST …/message/stream`. A grep of `ios` found no streaming client; the app uses the sync call.

**Memory**
- Embedded kinds: `CP/entity/MemoryEmbeddingEntity.java:44-58` (chat turns, summaries, journal, decision, gratitude,
  reflection, character reply, activity and check-in notes). `DailySummaryService` has no wearable, capacity, money or
  mail input.
- New source: a `NarrativeNoteSource` adapter (day-scoped, nightly sweep, like check-in notes), or a
  `MemoryEmbeddingWriter` method plus listener. Budgets: `application.yml:1120-1175`.
- [V] Live: serving mode `NEW`, OpenAI embeddings, hourly re-embedding on. 444 `ready` vectors on 2026-11-26.

**Learning:** the server has fact, candidate, forget, mute, pattern and evidence endpoints (`companion.yml`). Of these,
the iOS generator filter includes only `decidePattern`; a `RawJSONClient` client is the other route. The pause switch
is not on main; unfinished work is in `origin/feat/emlekezet-learning-pause` and `-pause-b1` (`mezo-rrjxe`).

**Patterns:** `MetricKey` has no wearable or capacity metrics and little per-meal data. Three separate sets of results:
companion `pattern` / `effect_link`, `capacity_pattern` (B7), `season_experiment` (B6). That they would collide in one
Minták view is inference.
- iOS shows up to three pending companion patterns in `ObservationStack`. [V] The Energia area (`Hue.pulzus`,
  `AreaRoom.swift:32`) has a **Minták** tab (menu text "Amit a számaidban látok"); its content was not checked.
  The other "Minták" hit is a comment saying the Napló placeholder is gone.
- The day list is the Nap room's Napok tab (#134–#135), so "Napló · Minták" in the B8 text needs a new place.

**Monitoring:** wall sources: etel, edzes, brief, evad, sport, level, kapacitas (not penz). Each builder writes `why`
itself. Only `.expires` can notify, as local notifications. Device registration exists, but no APNs sender was found.
`feed-job`, `team-chat`, `team-edition` and the advice card are off in `application.yml`; live switches were not all
read. `feed-job` being off does not settle where the 14 `proactive_feed` calls (7 days to 2026-11-26) came from.

**Konzílium:** no `/api/character` call in `ios/`. Server readers: the old chat context, the `character` tool scope,
weekly review / memoir / prediction generators, `TeamChatInterventionKeySource`.

**Rules:** companion must not import `feature.boop` (consumer-owned ports); contract first; regenerate CODEMAP.
