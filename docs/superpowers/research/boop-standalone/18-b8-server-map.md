# 18 — B8 server map: what exists, what the app shows (2026-12-09, `mezo-r36n9.18`)

Owner ask 2026-12-09: bring back the web app's AI experience (chat with tool calls and full context, layered memory,
memory building, patterns, end-of-day text, knowledge graph, visible "what it worked from"). Two investigator reports
(server; iOS + retired web at `a88c6327a^`), spot-checked in the main session **[V]**, plus read-only production
counts (dates and counts only). `CP` = `backend/src/main/java/io/mrkuhne/mezo/feature/companion`,
`API` = `api/feature/companion/companion.yml`. Extends report 17.

## Server

| Capability | State | Anchors |
|---|---|---|
| Chat sync + SSE stream (`delta`, `tool`, `phase`, `done`, `error`), thread list / rename / delete, history | built, on | `API:147-310, 974-1010`; `CP/service/ChatStreamService` |
| Persona | Boop only by swapping one identity line **[V]** (`ChatService.java:191-192`); memoir prompt still says "mezo" (`proactive/service/MemoirGenerator.java:78`) | |
| Tools | 27 read-only tools (training, food, sleep/check-in, weight, medication, goals, season, capacity, wearable, calendar, patterns, memory search, similar days, compare periods, personal context, generic record reads). **No money or mail tool.** | `CP/tools/CompanionToolRegistry.java` |
| What was fetched, in the answer | `MessageResponse.tools[]` (name+args, `why`, `outcome`, `failed`), `refs[]`, `recalled[]`, `degraded`, `turnUserMessageId` **[V]** (`API:1329-1356`); persisted on `ai_message` (jsonb), so history has it; `outcome` scrubbed after 90 days | `CP/entity/AiMessageEntity.java:55-83` |
| Confirmed facts | all enabled facts in every turn (cap 200); candidates from a post-turn extractor (accept / reject / refine / snooze) | `KnowledgeFactService.renderPromptBlock`; `API:558-600` |
| People memory | by-name recall in the prompt; `/api/people/*` | `ChatService.recallPeople` |
| Turn memory (learned / proposed / forgotten this turn) | `GET …/turn-memory`; forget by asking in chat | `API:307, 394` |
| Vector recall | embedding on, serving mode NEW in prod **[V env]**; **ambient recall does not run on the live path** — `ChatMemoryPayload.empty()` **[V]** (`ChatService.java:541`), recall only when the model calls `search_personal_memory`; so `recalled[]` is empty today | |
| Learning pause | not on main; `origin/feat/emlekezet-learning-pause`, `-pause-b1` (`mezo-rrjxe`) | |
| Summary ladder | `daily_summary` 02:20, weekly / monthly `period_summary`, consolidation | `CP/service/DailySummaryService` |
| Day evaluation (score + cached prose) | `GET /api/me/day/{date}/evaluation`, `day_review` | `CP/service/DayReviewService.java:42-71` |
| Patterns | statistical 02:40 + LLM hypotheses / reflection 03:40; `pattern`, `pattern_event`, `effect_link`; list / decision / monitor / pair / observation / reply endpoints; confirmed pattern → fact. `MetricKey` lacks wearable and capacity. `capacity_pattern`, `season_experiment` are separate sets | `API:618-940` |
| Knowledge graph | `knowledge_node/edge`, promotion listener + maintenance job, `/api/companion/graph/*`; **not injected in the live chat**, only through the memory-search tool | `ChatService.java:552` |
| Character / konzílium | jobs on (council, conference, observation, maturity, monthly); 23 operations; into chat only via `get_personal_context(scope=character)` | `api/feature/character/character.yml` |
| Weekly review, memoir, prediction | on | `api/feature/proactive/proactive.yml` |
| Off | `feed-job`, experiments, challenges, weekly suggestion, team chat / edition (repo defaults) | |
| Journal AI reflection | missing (journal only feeds embeddings and text signals) | |
| Transparency | `/memory/overview`, `/memory/summary`, `/memory/similar-days`, `/fact/{id}/evidence`, retrieval feedback, effects mute | `API:1077-1185` |

Live context per turn (`ChatService.conversationContext`): date / anchored day · Boop day block · personal context
(profile, about-me, custom instructions, learned style) · all confirmed facts · people by name · this-conversation and
forgotten blocks. Through tools only: season, capacity, character, patterns, graph, vector memories.

## Production (2026-12-09, counts and dates only)

Rows in the last 7 days: `daily_summary` 6, `day_review` 5, `memory_item` 9, `memory_retrieval_run` 37, `pattern` 3,
`pattern_event` 230, `character_observation` 51, `character_conference` 11, `capacity_pattern` 7, `learned_fact` 1,
weekly review / memoir / period summary 1 each. Stale: `knowledge_node` last 2026-11-20, `knowledge_edge` and
`knowledge_fact` 2026-11-12, `person` 2026-10-01, `effect_link` 2026-10-12, `message_feedback` 2026-10-06.
Chat: 146 messages total, by month 08: 29 · 09: 97 · 10: 6 · 11: 12 · 12: 2; stream last used 2026-11-12.
Of 72 assistant messages, 34 carry tools, 32 recalled memories, 43 refs. `character/skeptic` LLM calls: 21 of 31
not OK in 7 days (worth a look). Env: provider openai, memory serving NEW.

## iPhone app today

Generator filter (`ios/BoopKit/Sources/BoopAPI/openapi-generator-config.yaml`) has `listConversations`,
`createConversation`, `listMessages`, `sendMessage`, `getDayContext`, `decidePattern`, brief and day-close operations;
not `streamMessage`, `getTurnMemory`, facts, patterns list, memory overview, `getDayEvaluation`, graph, people **[V]**.
Chat (`ios/Boop/BoopChat/BoopTabView.swift`, `BoopCore/Ritmus/ChatStore.swift`): sync through the outbox, one
conversation per day, no thread list; `ChatReply` keeps only `conversationId` + `content`
(`RitmusPayloads.swift:174`), so tools / refs / recalled / degraded are dropped. "Boop látja · most" = day-context
chips, not per-answer sources. Patterns: up to 3 swipe cards (`Nap/ObservationStack.swift`, "Mind" is a stub) and
the Energia "Minták" tab listing the same observations (`Nap/AreaRoom.swift:299`). Evening: one Boop sentence.
No memory / facts / forget screen, no day evaluation, no graph, no konzílium (owner: "Nem kell" for expert pages).

## Retired web UI (behaviour to recover)

Chat: streaming with "Utánanéz…" phase; `ToolWorkStrip` "Utánanézett · n forrás" expanding to per-tool label, why,
outcome; "Amire épült" refs footer; `RecalledMemoriesRow` "Emlékek · N" cards (label, date, similarity ring, gist,
per-memory feedback / suppress); people chip "Emlékszem: …"; turn-memory chips (Megjegyeztem + Visszavonom,
Megjegyezném Igen / Ne, Elfelejtettem, Rólam is); "nem ellenőrzött" badge; thumbs; thread picker with rename / delete.
Tudástár hub: facts (Javítom, Honnan tudom, Elhallgattatom, Elfelejtem), people, observations, effects, graph
categories → nodes; "Rólad" inbox of decision cards; "Emlékek" (daily narratives, similar days, weekly memoir).
Patterns: decision cards (confirm / monitor / reject), lifecycle buckets, detail with evidence. Day evaluation on the
Napom hub.

## Gaps that need server work

1. Ambient recall is off on the live path, so "the memories it worked from" would be empty unless a recall step or
   reporting of tool-fetched memories is added; facts, people and the day block are not reported as "used" at all.
2. Graph and character are not pushed into chat context; graph tables have had no new rows since mid-November.
3. No money or mail tool; daily summary and pattern metrics lack wearable and capacity inputs.
4. Remaining "mezo" wording in prompts (memoir; base identity lines).
