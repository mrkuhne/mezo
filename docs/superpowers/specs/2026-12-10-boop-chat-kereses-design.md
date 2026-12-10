# Boop chat — keresés a beszélgetések szövegében (mezo-r36n9.315)

Status: draft for owner OK · 2026-12-10 · epic mezo-r36n9 · follow-up of mezo-r36n9.18 (drawer searches titles only)

## Intent (owner's words)
„szövegeket, szavakat, mondatokat, szó részleteket vagy akár gondolatokat, hogy valamiről már egyszer beszéltünk de kb
van meg csak miről”. He wants to find an old conversation by an exact word or fragment **and** by a vaguely remembered
topic. Approach chosen: **Szó + jelentés** (2026-12-10).

## Goals
- One search field (the existing one in the conversation drawer) finds messages by **word / fragment / phrase**
  (accent- and case-insensitive: „vercukor” finds „vércukor”) **and** by **meaning** („amikor a térdemről beszéltünk”
  finds „guggolásnál fáj a térdem”).
- Each hit shows: the conversation's title and date, a short snippet of the message with the match emphasised.
- A tap opens that conversation **at that message**, briefly highlighted.
- Every conversation counts: the days' own, separate threads, and the web-era ones.

## Non-goals
- No search inside files or photo contents (only file names / photo notes as they appear in the text). No search of
  journal, check-ins or other app data (that is Boop's job in the chat). No saved searches, no filters.
- No new storage: meaning search reuses the memory platform's existing per-turn memory (`memory_item`
  `source_kind = chat_turn`, embedded; `source_id` = the assistant message).

## Anti-goals
- Never slow: results within ~1 s on the phone; word hits must not wait on the meaning call.
- Never wrong-looking: a meaning hit that is not about the topic is worse than none — a distance cut-off keeps them out.
- The search text is not stored anywhere new.

## Approaches considered
| | What | Trade-off |
|---|---|---|
| **A Szó + jelentés (chosen)** | Server endpoint: word match over message text + meaning match over the existing chat-turn memory; results list in the drawer; jump to the message | Most work; a fraction of a fillér per search (one query embedding) |
| B Csak szóra | Same list and jump, words/fragments only | Cheaper to build; misses the „kb. emlékszem, miről” case the owner asked for |
| C Kérdezd Boopot | Ask in the chat; Boop's conversation tools find it | No screen work; text answer only, no jump, slower |

## Design
**Server** (`feature/companion`): `GET /api/companion/search?q=` (operation `searchConversations`), q trimmed,
2–200 chars, else 400. Returns `{ hits: [ { conversationId, conversationTitle, daily, web, messageId, role, at,
snippet, highlights: [[start,end]...], kind: "word" | "meaning" } ] }`.
- **Word part:** caller's non-deleted messages in non-deleted conversations, `lower(unaccent(content)) like
  '%' || lower(unaccent(q)) || '%'` (pg_trgm/unaccent already installed; at today's volume — 36 conversations, 154
  messages — a plain scan is fine; a trigram index is the builder's call if cheap). Newest first, at most 20. Snippet:
  ±70 chars around the first match on word boundaries with „…”, highlight offsets of every occurrence in the snippet.
  A conversation **title** match with no message match yields one hit for the conversation (messageId null).
- **Meaning part:** embed q with the memory platform's query embedding (same version the retriever uses), nearest
  `chat_turn` items (`DenseMemoryQuery.nearest(..., sourceKind "chat_turn")`), at most 8, cut off by distance
  (builder calibrates against prod-shaped fixtures; start ~0.55 cosine distance), drop any whose message already is a
  word hit. The hit points at the turn's **question** (the user message before the assistant `source_id`) when it
  exists, else the answer; snippet = start of that message, no highlights. If the embedding call fails or times out
  (2 s), the response carries the word hits only (`meaningSkipped: true`) — never an error.
- Owner scoping on every query; LLM-log the embedding like other memory queries (feature `companion_search`).

**App** (`ios/Boop/BoopChat/ChatDrawer.swift`, BoopCore `ChatAPI.search`):
- Typing ≥ 2 characters (300 ms pause) replaces the three groups with **Találatok**: first word hits, then a quiet
  sub-head **Hasonló téma** with meaning hits. Each row: snippet (2–3 lines, match bold), under it title · date.
- Searching shows a small spinner in the field; no hits → „Nincs találat erre: „…””.
- Offline / server error: falls back to today's title filter with one quiet line „Net nélkül csak a címekben keresek”.
- Tap → drawer closes, `ChatStore2.open(threadId, focus: messageId)`; the list scrolls to the message and highlights
  it for ~1.5 s (reduced motion: no scroll animation, highlight only).
- VoiceOver: each hit reads „Találat: <snippet>. <title>, <date>”; Dynamic Type grows rows.

## What is left to the builder
Exact distance cut-off; snippet word-boundary rules; whether to add a trigram index; result ordering ties.

## Done when (summary — the plan carries the full *Kész, ha…*)
Word, fragment, accent-less and meaning queries find the right turn on fixtures; tap lands on the message; offline
fallback; backend ITs + ArchitectureTest; BoopKit + Boop tests; deployed; owner finds an old conversation on the phone.
