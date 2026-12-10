# Boop — „Mit tud rólam Boop” (design)

- **Date:** 2026-12-10 · **bd:** `mezo-r36n9.319` (epic `mezo-r36n9`) · **Status:** owner OK on the shape 2026-12-10 („mehet”), spike next
- **Parent spec:** [`2026-12-09-boop-ai-megjelenes-design.md`](2026-12-09-boop-ai-megjelenes-design.md) §5.2 (decisions #210–#218)
- **Learning pause base:** `2026-10-07-most-ne-tanulj-design.md` + plan `2026-10-07-most-ne-tanulj.md` on
  `origin/feat/emlekezet-learning-pause` (`mezo-rrjxe`; spec, plan and a web prototype only — no code)

## 1. Intent and why

One quiet page where the owner sees what Boop knows about him and keeps it in hand, before „A heted”
(`mezo-r36n9.320`) starts feeding Boop more candidates. Today the server keeps 87 confirmed facts and 11 people
(prod read 2026-12-09), with fix / evidence / mute / forget operations, and the app shows none of it.

## 2. Goals, non-goals, anti-goals

- **Goals:** „Így ismerlek” picture; facts by topic; people; per fact Javítom · Honnan tudod · Most ne használd ·
  Felejtsd el; the full „Most ne tanulj” switch (step 2).
- **Non-goals:** candidate inbox (lives in the chat and „A heted”), knowledge graph, observations, effects, similarity
  numbers, memory layers, adding a fact by hand, creating / editing people themselves (name, relationship).
- **Anti-goals:** a plain all-rows list page (#119, „puritán és béna”); a switch that promises more than every
  learning path honours (pause D5); any visible „Mezo” or emoji.

## 3. Constraints

- Look: the current Világos kit (`BoopDesign/Vilagos/`, `VK*`, both looks via `VK.fg`/`VK.ink`), cards with visual
  hierarchy, a carousel never inside a card (`VKSceneCarousel`, dots under it).
- Server operations already exist (`api/feature/companion/companion.yml`, `api/feature/people/people.yml`); the app
  calls them through a hand-written lenient client over `RawJSONClient` (pattern: `BoopCore/Napertekeles/DayReview.swift`).
- Shared code: the client is owned here and reused by `.320` (agreed 2026-12-09, notes `tudas-client.md`).
- Privacy: nothing of his real data in commits, docs, previews (preview texts are invented).

## 4. Approaches

1. **Chosen — app over the existing server operations + one new small server text.** Facts, evidence, mute, forget,
   people are already served; only „Így ismerlek” needs a new read model. Cheapest, no duplicate logic.
2. Rejected — reuse the Karakter dossier portraits (`feature/character`): that is the expert council, background per
   #210; its prose is per dimension, in expert voices.
3. Rejected — ask the model for topics too (LLM regrouping): extra cost and non-determinism for a grouping the
   server's four categories already give.

Learning pause, owner decision 2026-12-10 („Két lépésben, teljesen”): **step 1** ships the page without the switch
(so `.320` can start); **step 2** builds the full October promise server-side (every learning path honours it), then
the switch appears at the bottom of the page and a strip shows on the page and in the chat.

## 5. Design

### 5.1 Entry points
- Chat → drawer → **Boop beállításai** sheet (`ChatSettingsSheet`): a row „Mit tud rólam Boop” near the top.
- Fiók sheet (`Shell/AccountSheet.swift`): the same row.
- The page opens as a full page over the current layer (push from the sheet), not in the bar.

### 5.2 Page, top to bottom
1. **Hero „Így ismerlek”** — Boop's face, the 3–4 sentence picture, a meta line „87 dolog · 11 ember · frissítve ma”.
2. **Témák** — one tinted card per topic, each with a small ring (facts used now / all) and its count; tap opens the
   topic sub-page. Topics = the server categories, in this order and naming (builder's call, §9 of parent spec):
   Egészség (`health`), Edzés (`train`), Étkezés (`fuel`), Életmód (`life`). Empty topics are hidden.
3. **Emberek** — a bare section head + `VKSceneCarousel` of person cards (initial, name, relationship, count of facts);
   tap opens the person sub-page.
4. **Most ne tanulj** (step 2 only) — switch row with the promise line.

### 5.3 Topic sub-page
Facts ordered by strength (reinforcement, then newest); muted ones (`includeInPrompt = false`) under a fold
„Most nem használom (n)” at the bottom. A long topic (> 8) shows the first 8 and „Mind a 52”.

### 5.4 Fact sheet (tap a fact)
Full text, source word („beszélgetésből”, „heti átnézésből”, „te írtad” …) and date, then four actions at the bottom:
- **Javítom** → edit field (1–500 chars) → `PATCH /api/companion/fact/{id}` `{factText}`.
- **Honnan tudod** → `GET …/fact/{id}/evidence` (≤ 5 items): record items as date + Hungarian source name + his own
  quote; tag items as text. Empty → „Ennek nincs megőrzött forrása.”
- **Most ne használd** / **Használd újra** → `PATCH … {includeInPrompt:false|true}`.
- **Felejtsd el** → confirm sheet → 5 s undo toast → `DELETE …/fact/{id}` (server: veto, never relearned from the
  same source).
Writes are online only; offline the actions are disabled with „Most nincs kapcsolat”.

### 5.5 Person sub-page
Head (initial, name, relationship), the person's active facts with Javítom (`PATCH /api/people/{pid}/facts/{fid}`
`{factText}`) and Felejtsd el (`DELETE` = `undoPersonFact`, confirm + undo). No graph, mood trend or mention stats.

### 5.6 „Így ismerlek” — new server read model
- `GET /api/companion/portrait` → `{text, factCount, peopleCount, generatedAt}`; `text` null when < 3 usable facts.
- Inputs: active facts with `includeInPrompt = true` (top ~40 by strength) + people names/relationships. Cheap-tier
  model, Boop's voice, second person, 3–4 sentences, Hungarian, no numbers of health values invented, no names beyond
  the input.
- Stored per user (one row: text, fingerprint of the input set, generated_at). Regenerated on read only when the
  fingerprint changed **and** the last generation is older than 24 h (first generation is immediate). Failure → the
  last stored text, or null.
- Respects the companion switch and the AI daily cost guard like other cheap calls.

### 5.7 States
Empty (< 1 fact and no people): „Még keveset tudok rólad” + „Mesélj magadról” → opens the chat. Loading: card
skeletons. Failed: the cached page + a quiet line, or an error card with „Újra”. Offline: cached page read-only.
Cache: `ServerCache` key `tudas/page` (facts + people + portrait), fresh behind.

### 5.8 Step 2 — „Most ne tanulj”
Build the October plan's backend slices B1 + B2 (store in `feature/auth`, online gates on chat/notes/csapatfal,
batch gates, leak matrix, expiry sweep, „Újra figyelek”) adapted to today's code; then the app: switch row + duration
sheet („ma estig” · „holnap reggelig” · „amíg vissza nem kapcsolom”) with the promise sentence verbatim, and a strip
„Szünetel a tanulás · eddig: …” with one-tap resume on this page and in the chat header. The web Tudástár parts of
the old plan are dropped (web retired, #52). The switch ships only when the leak matrix is complete (D5).

## 6. Left to the builder
Exact copy of labels and the evidence source names; the portrait prompt; skeleton visuals; how the ring is drawn;
whether the portrait call is triggered by the page read only (yes unless a reason appears).

## 7. Builder-check answers (2026-12-10; builder's calls unless marked)

1. People come from `GET /api/people` (`getPeopleBootstrap`): each `PersonResponse` carries its active `facts`, so no
   per-person fetch; the cache holds the whole response.
2. Forget (fact or person fact): confirm → 5 s undo toast → the DELETE fires when the toast ends **or** when the page
   is left / the app goes to the background (committed on leave); only „Visszavonom” cancels it.
3. The ring = facts with `includeInPrompt = true` / all shown facts of the topic. The „Most nem használom” fold lists
   only `mutedReason = user` (or null with `includeInPrompt = false`) and offers „Használd újra”; facts muted as
   `refuted`, `superseded` or `merged` are not shown at all (the server replaced them).
4. Every count (hero meta line, topic cards) is computed from the facts and people lists, never from the portrait
   response; the portrait's own counts are only its fingerprint input.
5. Portrait freshness: the once-a-day cap applies to changes Boop made itself (new learned facts). When the owner's own
   act removed or changed an input fact (Javítom, Most ne használd, Felejtsd el), the next read regenerates at once, so
   the picture never repeats something he just took back. (Reads the spirit of #215; listed for the owner.)
6. The portrait reads only confirmed facts — maintenance of existing knowledge — so the learning pause does not stop
   it. It goes through the same cheap-model routing and daily cost guard as the other cheap companion calls.
7. Javítom edits the text only (no topic move). A server 400 shows its message in Hungarian under the field.
8. Source words cover every `source`: chat „beszélgetésből”, pattern „egy észrevételből”, manual „te írtad”,
   weekly_review „heti átnézésből”, question „egy kérdésre válaszoltad”, team_chat „beszélgetésből”, person_fact
   „egy emberről szóló beszélgetésből”, merge „összevont tény”. For pattern facts, „Honnan tudod” leads with the
   pattern's title (`patternTitle`) before the evidence items.
9. Step 1 is its own merge, deploy, install and release row (owner, 2026-12-10: the page first); step 2 is a second
   release.
10. Back from the page returns to the sheet it was opened from. The empty state's „Mesélj magadról” closes the page
    and the sheet and opens the chat with the input focused.

## 8. Round 2 — the shelf look (owner 2026-12-10: „Igen, jó”)

Supersedes the page layout of §5.2–§5.5 (behaviour unchanged). The owner asked for a livelier, colourful page that
stays browsable with many facts. Approved direction „polcok”: a compact hero (face, „Így ismerlek”, coloured count
chips per topic); a „Frissen tanultam” shelf of big coloured cards (last 14 days); one shelf per topic with small
groups (for example Gyomor · Térd · Alvás) as coloured tiles with a drawn picture and a count; people as coloured
initial circles; tapping a tile or a person opens a deck of big fact cards with the four actions on each card. The
groups and their pictures come from the same once-a-day portrait call (§5.6), from a fixed list of drawn pictures;
facts with no group sit in an „Egyéb” tile. Rejected in this round: a card-deck-only page (slow overview) and a
star-map of bubbles (hard to read, close to the cut knowledge graph). Spike: `spike/boop-mit-tud-rolam`,
`TudasPolcSpike.swift`.

## 9. Round 3 — the full-screen card, certainty, use, confirming (owner 2026-12-10: „Igen, jó”)

The owner asked to show where Boop uses each fact, how often it was confirmed and how sure Boop is, to find a way to
confirm the 69 of 87 facts never reinforced, and to make the card a full page. Prod read 2026-12-10: the memory
retrieval log (`memory_retrieval_run` + `memory_retrieval_result`, since 2026-11-10) records every time a fact was
picked and for what (≈1200 picks in a month; morning message ≈500); there is no per-fact confidence number (only a
per-search ranking score, meaningless alone), so certainty is a word from a rule, never a percentage.

- **Card = a full-screen page per fact**, paged sideways inside its group: coloured head with the group's drawing,
  „TÉRD · 1 / 3”, the fact large; chips source + date; **certainty** card (three bars + word + „n× megerősítve” + white
  „Igaz, megerősítem”); **use** card („Az elmúlt hónapban 14-szer használtam”, rows per place with a drawing, bar and
  count, „utoljára: …”; zero use says so and suggests forgetting if no longer true); **Honnan tudom** inline; three
  round coloured buttons Javítom · Most ne használd · Felejtsd el.
- **Certainty rule:** „erős” = the owner confirmed it, or he wrote / answered it (`manual`, `question`), or
  reinforced ≥ 3; „megerősödött” = reinforced 1–2; „egyszer hallottam” = 0.
- **Places** (from the retrieval consumer): reggeli üzenet (morning briefing) · beszélgetés (chat) · heti összefoglaló
  (weekly memoir) · új dolgok felismerése (extraction) · háttérelemzés (reflection, prediction and character evidence).
- **Confirming:** the card button and the quick review „Igaz még?” — a hero entry when facts heard once exist
  („12 dolgot még csak egyszer hallottam. Nézzük át? 1 perc”), a swipe deck (right = igaz, left = már nem → Javítom or
  Felejtsd el), max 10 per run, a thank-you summary. A confirmation is the owner's own act: +1 reinforcement, sets
  `owner_confirmed_at`, works during a learning pause. „A heted” may ask the same question weekly (agreed with `.320`).
- Main page gains two shelves: „Ezt használom a legtöbbet” (top 6 by use) and „Még nem használtam” (zero use, max 6).
- **„Legutóbb ehhez kellett”** (owner question 2026-12-10, „hol vagy mire használjuk”): under the use bars, up to 3 newest
  picks: date · place · for the chat his own question quoted („Mire figyeljek ma az edzésen?”); a day-summary pick reads
  „a napod összefoglalása”. Source: the retrieval run's query; only the owner's own words are shown.
