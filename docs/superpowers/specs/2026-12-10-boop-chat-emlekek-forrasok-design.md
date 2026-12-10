# Boop chat: real memories reach the answer, and Boop shows what it built on — design

- **Date:** 2026-12-10 · **Issue:** `mezo-r36n9.371` (epic `mezo-r36n9`) · **Branch:** `feat/boop-chat-emlekek`
- **Status:** draft for the owner’s OK (builder check done)

## 1. Intent and why

The owner wants Boop to talk like a person who remembers: on any question, check whether there are related memories —
above all, whether the two of them have already talked about it — and build on that context. He also wants to *see*
what each answer was built on, and judge whether it was relevant. In his words, memories are "a very strong feature".

Production audit (2026-12-10, 6 `CHAT_AMBIENT` runs, Nov–Dec): the chat's memory recall put **101 items in front of
Boop, all confirmed facts, and 0 real memories** (days, journal, past conversations). The causes:

- The facts retriever returns 30 of the 92 facts on any question, because any shared trigram counts as a match. It
  wins the rank-only fusion through its source-reliability boost and fills the 1,200-token budget. Facts are already all
  in the prompt (facts-always), so this recall added nothing.
- The lexical retriever timed out (200 ms) on 6 of 6 runs. Its SQL scores every memory row of the user, because no
  index condition prunes the rows.
- The dense retriever returned 30 memory candidates every time, but none survived. There is no relevance floor for
  `CHAT_AMBIENT`, so when nothing fits, the nearest items fill the space anyway.
- **„Emlékek”** bubble: showed facts. **„Tudom rólad”** bubble: up to 6 facts by text similarity (`RelevantFacts`,
  `MIN_SCORE` 0.08), captioned "this is what I took into account", with nothing checking that claim.

## 2. Goals, non-goals, anti-goals

**Goals**
1. On every Boop chat question, real memories that fit the question reach Boop. Past conversations on the same topic
   come first.
2. A generous, quota-shaped memory budget of about 6,000 tokens, roughly 40–45 memories. The owner decided this
   2026-12-10 ("Bőkezű, ~45 emlék").
3. Only memories that fit get in. If nothing fits, nothing goes in.
4. After each answer, Boop shows what the answer was built on: the memories and facts it relied on ("Erre építettem").
   The memories it received but did not use are shown too ("Ezeket is megkaptam"), so the owner can judge recall
   quality.

**Non-goals**
- Changing the facts-always rule: all confirmed facts stay in every prompt.
- Prompt caching or other cost work on the planner's repeated reads.
- Any other memory consumer: proactive, reflection, weekly memoir, similar days, character.
- A per-item "why I used this" line (possible later).
- The web app, which is retired.

**Anti-goals** (failure even if it technically works)
- The bubbles claim something the answer did not rely on, which is today's problem in a new form.
- The answer streams slower, or citation text leaks into the visible answer.
- Recall pads Boop's context with loosely related text just because the budget has room.

## 3. Constraints

- Cost: one question costs about 25 Ft on average today (15–35 Ft, measured). The memory block is read about 3 times
  per question (planner rounds + answer), at about 2 Ft per 1,000 tokens. The owner accepted about +13 Ft per question
  (net about +10 Ft, after the duplicate facts leave the recall). The per-user AI spend cap stays as it is.
- Privacy: the owner's real data. Nothing from it goes into commits, docs or Notion.
- The shared memory platform (fusion, selector, retrievers) serves about 10 other consumers. Changes are scoped to the
  `CHAT_AMBIENT` policy unless they are pure fixes, such as the lexical query speed.
- The streamed answer cannot be retracted once sent, so the bubbles may not depend on markers inside the answer text.

## 4. Approaches

**How Boop shows what it built on** (owner picked 2026-12-10: „Utólagos ellenőrzés”)

| Approach | Trade-off | Verdict |
|---|---|---|
| A. Boop writes a hidden list of the IDs it used at the end of its answer; the server strips it from the stream | No extra cost, and the bubble is final at once. But generation-time citations miss more (lower coverage, per the research below), and a stripping bug would show the list live | rejected |
| **B. After the answer, a cheap model compares the answer with the numbered items Boop received and returns the ones it relies on** | About 1 Ft per question. The bubble arrives 1–3 s after the answer, like „Szakértők”. Higher coverage, and the stream is untouched | **chosen** |
| C. A and B together | Double the complexity for little gain | rejected |

**How recall fills the budget**

| Approach | Trade-off | Verdict |
|---|---|---|
| Raise the budget only | Facts would still crowd memories out, and with no floor more noise gets in | rejected |
| A global fusion change (weights / reliability) | Changes every other consumer's results | rejected |
| **A policy-scoped change: no facts retriever in `CHAT_AMBIENT`, an absolute relevance floor, per-kind quotas with spill-over, a bigger budget, plus the lexical speed fix** | The most knobs, but each is small and contained | **chosen** |

## 5. The design

### 5.1 Recall for a Boop chat question (`CHAT_AMBIENT`)

1. **Facts leave the memory recall.** The facts retriever does not apply to `CHAT_AMBIENT`, via
   `MemoryRetriever.appliesTo`, so the trace records it as skipped rather than failed. Facts still reach Boop whole,
   through facts-always.
2. **Lexical search works again.**
   - The query gets an index-prunable condition (`search_vector @@ tsquery OR search_text % :query`), so the GIN
     indexes cut the candidate rows before scoring.
   - It searches the user's own words (`rawQuery`) when the rewritten query is much longer.
   - Done when production `retriever_trace` shows lexical under the 200 ms deadline on real questions. `EXPLAIN ANALYZE`
     on production before and after is read-only and allowed.
   - The global timeout stays 200 ms.
3. **An absolute relevance floor** on the dense retriever's raw cosine, for `CHAT_AMBIENT`. It mirrors the existing
   `SIMILAR_DAYS` floor in `MemoryContextService.aboveRelevanceFloor`.
   - The value is set from a measurement on the owner's real questions and memories (read-only). The legacy ambient
     floors (0.55–0.60) are the starting point.
   - Lexical hits keep their own floor (`score > 0`, applied to an index-matched set).
   - A memory that only lexical found is allowed. A memory below the dense floor and not found by lexical is dropped.
4. **Per-kind quotas with spill-over**, applied to the `CHAT_AMBIENT` budget of 6,000 tokens:

   | Group | Kinds | Share |
   |---|---|---|
   | Past conversations | `chat_turn` | 40% (at most 3 items from one conversation; today 2) |
   | Days | `daily_summary` | 25% |
   | Own writing | `journal_entry`, `gratitude`, `reflection`, `checkin_note`, `activity_note`, `character_reply` | 20% |
   | Periods | `weekly_summary`, `monthly_summary` | 15% |

   - A group that has fewer fitting items than its share gives the rest to the others, strongest items first.
   - Unknown future kinds fall into "Own writing".
   - The current conversation stays excluded, because its history already travels as real messages.
5. **Order:** the strongest items go first in the block, by fused score.
6. **Budget:** `chat-max-tokens` goes from 1,200 to 6,000, and its `@Max` goes from 6,000 to 8,000 for headroom. The
   per-item cap (600 chars) stays.

### 5.2 Every item Boop receives gets a short handle

- The memory block and the facts-always block number their lines per question: memories `e1…eN`, facts `t1…tN`.
- The server keeps the turn's map from handle to item: the memory's retrieval result or memory item, and the fact ID.
- Boop's prompt does not change otherwise. The handles are only for the attribution step, and Boop is not asked to
  cite.

### 5.3 Attribution after the answer („Erre építettem”)

- Built as a sibling of `CouncilAttribution`, with the same lifecycle:
  - After commit, on its own small pool, inside a time box.
  - Skipped in FAST mode or for a blank answer.
  - It uses the cheap model under the per-user cost context.
  - A failure is silent: the bubbles then show what was offered, labelled as "megkapta", never "erre épített".
- **Input:** the question, the stored answer, and the numbered items Boop received.
  - The memories: about 40–45.
  - All facts: 92 today, about 3,000 tokens.
- **Output:** the handles the answer relies on.
  - Parsed strictly: only handles from the offered set count, duplicates are dropped.
  - Capped at about 12 memories and 12 facts.
- **Stored on the answer row** (`ai_message.recalled_memories`):
  - Offered memory items get a `used` flag (true / false). It is absent until the attribution arrives.
  - The used facts are written as `knowledge_fact` items with their IDs, replacing today's `RelevantFacts` output.
  - The write is narrow, `REQUIRES_NEW`, the same pattern as `FollowUpStore.storeCouncil`.
- **`RelevantFacts` is removed.** The "used in chat" signal of the knowledge portrait (`FactUsagePlaces`, place "chat")
  comes from the attributed facts instead of the facts retriever's selection.

### 5.4 Contract and app

- `RecalledMemory` gets an optional `used` boolean (additive, contract-first, `api/feature/companion/companion.yml`).
  The fact items carry their ID, as they already do via `refId`.
- **iOS:**
  - Facts become identified items, not plain strings.
  - The „Emlékek” sheet shows two parts: **„Erre építettem”** (used memories) and, collapsed, **„Ezeket is megkaptam”**
    (offered, not used).
  - The „Tudom rólad” sheet shows the used facts only. Unused facts are not listed, because all of them are always
    given.
  - „Nem ide illik” stays on every memory that has run/result IDs.
  - The bubble counts show used items.
- **Before the attribution arrives** (1–3 s): the memory/fact bubbles appear with the existing after-answer poll, the
  same as „Szakértők”, not with a placeholder. Nothing appears until then.
- If the attribution failed or timed out: one „Emlékek” bubble with the offered memories under „Ezeket is megkaptam”,
  and no „Erre építettem” part.
- **Old answers** (before this change, no `used` flags) render as today.
- Captions:
  - „Erre építettem” subtitle: „Ezekre az emlékekre építettem a választ.”
  - „Tudom rólad” subtitle: „Ezeket vettem figyelembe a válasznál.”

## 6. Done when (Kész, ha…)

- Production audit after deploy, on at least 3 real questions:
  - selected items in `CHAT_AMBIENT` runs include `memory_item` kinds;
  - no `knowledge_fact` comes from the facts retriever;
  - lexical is not `TIMEOUT`;
  - the block stays within 6,000 tokens.
- An eval IT (deterministic fixtures) proves:
  - the floor drops unrelated memories, and nothing is selected when nothing fits;
  - the quotas and spill-over work;
  - past conversations come first for a topic already discussed.
- Attribution IT:
  - offered set → handles parsed and validated;
  - `used` flags stored;
  - unknown handles dropped;
  - a failure leaves the row as offered-only.
- iOS:
  - both sheets render used, offered, old-answer and failed-attribution states;
  - VoiceOver labels; Dynamic Type at the largest size; reduced motion; smallest iPhone width;
  - no emoji, no "Mezo".
- Cost check: the average production cost per question is within about +13 Ft of the 25 Ft baseline, over the first
  real questions (`llm_log_history`).
- Gates: backend focused ITs + `ArchitectureTest` (Testcontainers); `xcodebuild test` for BoopKit and Boop;
  `gen-codemap`; `lint-docs`.
- Docs: `docs/features/companion.md`, `docs/features/boop-ios.md`, handbook pages (`10-ai/emlekezet.md`,
  `09-boop/boop-ful-beszelgetes.md`), a `_jegyek.json` row, a `_kiadasok.json` row, a Notion sync at the end.
- Shipped: merged to main, deploy green with the version live, the app installed on the phone and walked through with
  a real question.

## 7. Prior art

Source: a recon sweep of search snippets. Pages were not opened in full.

- **Context rot** (Chroma, 2025, https://research.trychroma.com/context-rot): a focused context beats a large dump.
  Similar-but-irrelevant items act as distractors. **Adopted:** an absolute floor plus an elastic cap of a few thousand
  tokens, strongest items first. **Rejected:** filling the large window just because it has room.
- **Mem0** (arXiv 2504.19413): keep the facts store and episodic memory apart, and retrieve a few per query.
  **Adopted:** facts out of the episodic recall, plus quotas per source type.
- **ChatGPT memory** (https://help.openai.com/en/articles/8590148-memory-faq): an always-on core of saved memories,
  plus history retrieved per query, with "sources" that explain use. **Adopted:** the facts-always core plus per-query
  memories, shown as sources.
- **Citation reliability** (arXiv 2509.21557, 2412.18004): post-hoc attribution gets higher coverage than
  generation-time citation at competitive correctness. A citation means "supported", not proof of causal use.
  **Adopted:** post-hoc attribution, short per-turn handles instead of UUIDs, strict validation against the offered set.
- **Sources-used UX** (third-party teardowns of ChatGPT and Perplexity, https://aiuxplayground.com/guides/how-to-design-ai-citations):
  a compact count row plus a full sheet. **Adopted:** the existing pill row and sheet, now split into used and offered.

## 8. Codebase terrain

From the investigator report, filtered:

- **Recall path:**
  - `ChatService.routeAndAssemble` (one place for the sync and stream paths) → `ChatMemoryContextAdapter`
    (NEW mode in production) → `MemoryContextService.execute`.
  - Its steps: retrievers, `aboveRelevanceFloor`, `MemoryCandidateFusion` (rank-only RRF, reliability boost
    `knowledge_fact` 1.0 vs `chat_turn` 0.5), `MemoryContextSelector` (greedy, chars/3, Jaccard dedupe, 2 per chat
    source, no per-kind quota), then `MemoryContextRenderer` (lines carry `source`/`id`/`memory_item`).
- **Per-policy knobs** live in `MemoryPlatformProperties.limitsFor` → `PolicyLimits`. A new knob (floor, quotas,
  excluded retrievers) goes into the record and every call site, and `MemoryPlatformPropertiesIT` follows.
- **Retriever skipping** goes through `MemoryRetriever.appliesTo`, never an empty list, so the success ratio stays
  honest.
- **Lexical SQL** (`LexicalMemoryQuery`) runs on `denseQuery` with no `@@`/`%` index condition, plus about 10
  correlated visibility subqueries per row. This is the likely timeout cause; verify with `EXPLAIN ANALYZE`.
- **Facts-always:** `KnowledgeFactService.renderPromptBlock` has no IDs in its lines today.
- **Attribution template:** `CouncilAttribution` + `FollowUpStore.storeCouncil` (afterCommit, 2-thread pool, 15 s time
  box, numbered list parse, narrow `updateRecalledMemories`), and `CouncilAttributionTest`/`IT`.
- **Contract:** `MessageResponse.recalled` → `RecalledMemory` (free-string `kind`).
- **iOS:**
  - `ChatModels.swift` maps `knowledge_fact` to plain strings, `council_claim` to council lines, and the rest to
    `ChatMemory` (`canHide` needs run/result IDs).
  - Views: `ChatAnswerView`, `ChatDetailSheet`.
- **Traps:**
  - ArchUnit subpackages and CODEMAP regeneration (also after the final merge).
  - Memory ITs need Testcontainers.
  - `MemoryCandidateFusionTest` pins the boost math (do not touch the global fusion).
  - `stickyItems` keeps `knowledge_fact` across a tool recall.
  - `FakeCompanionLlm` needs a branch for the new attribution prompt.
  - The admin memory explorer shows the trace shape (skipped / floor entries).

## 9. Left to the builder

- The exact floor value, from the measurement in §5.1/3.
- How the quota is computed inside the selector: a policy-scoped selection pass, keeping the shared greedy selector
  intact for other policies.
- The attribution prompt wording and its caps.
- The lexical query details, as long as the result set does not grow.

### Settled after the builder check (session's calls)

1. **Offered set = everything Boop saw this question.**
   - Memories from the initial `CHAT_AMBIENT` block plus any memories a mid-turn recall tool returned, all already
     merged into `recalled_memories` by `completeTurn`.
   - The handle map is built from that final merged set when the attribution runs, not only from the first block.
   - Tool-recalled items keep their own retrieval policy; they are not re-filtered.
2. **Failed, timed-out or skipped attribution:**
   - The „Tudom rólad” bubble is hidden, because no honest "offered" fallback exists for facts.
   - The „Emlékek” bubble shows the offered memories under „Ezeket is megkaptam” only.
3. **An explicit status, not a guess.** The message gets an `attribution` field: `pending` | `done` | `failed` |
   `skipped`.
   - `pending` is set at answer time when attribution is scheduled.
   - FAST mode, a blank answer, or an old answer reads as absent or `skipped`.
   - The app keeps polling while `pending`, as it does for follow-ups. A server watchdog turns a stuck `pending` into
     `failed` after the time box.
4. **Cost of attribution:** the cheap model (`gpt-5.6-luna`, $0.20 per million input tokens). About 9,000 input tokens
   is about $0.002, or about 0.7 Ft.
   - Facts go in whole while there are 200 or fewer. Above that, only the 200 strongest (the facts-always order) are
     offered for attribution.
5. **Write order on `ai_message.recalled_memories`:**
   - At answer time: the offered memories, people and council as today, with no `knowledge_fact` items, since
     `RelevantFacts` is gone.
   - The attribution adds the used `knowledge_fact` items and sets the `used` flags in one narrow `REQUIRES_NEW` update
     that touches only those keys. The council and follow-up writers already do narrow updates on the same row; the
     plan checks they never overwrite each other.
6. **"Past conversations first"** means the largest quota (40%) plus fused-score order inside and across groups. It is
   not a hard sort ahead of everything else.
   - The eval asserts that for a topic already discussed, the matching past-conversation turns are selected and appear
     in the block.

## 10. Owner gates

- The visible change is small and reuses the existing sheet and pill components, adding a second, collapsed section.
  **The session's call:** no separate simulator spike. Simulator screenshots of both sheets come with the final report.
  This is listed for the owner's OK with the plan.
