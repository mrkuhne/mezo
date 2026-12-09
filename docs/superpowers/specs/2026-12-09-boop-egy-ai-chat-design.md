# Boop — Az egy AI, slice 1: the chat (design)

- **Date:** 2026-12-09 · **Issue:** `mezo-r36n9.18` (epic `mezo-r36n9`, slice B8)
- **Status:** draft, waiting for owner approval
- **Inputs:** the owner's chat of 2026-12-09 (wish + seven Bevel Intelligence screenshots), research
  `docs/superpowers/research/boop-standalone/16-b8-prior-art.md`, `17-b8-terrain.md`, `18-b8-server-map.md`,
  the simulator spike on `spike/boop-egy-ai-chat` (screenshots `…/boop-standalone/b8-chat-spike/`).

## 1. Intent and why

The retired web app had a rich AI experience; the iPhone app shows only a bare answer, so the owner stopped using
the chat (97 messages in September, 2 so far in December) although every background engine still runs nightly.
His words: „szeretném ha visszavezetnénk az AI chatet, a több rétű memóriát, a memória építést, a mintákat, a
beszélgetést aminek tool calljai vannak és kontextusa van mindenről és rólad … jelezve voltak az emlékek, amiből
dolgozik, hogy milyen adatokat kért le … hogy mindig tudja ezeket az app.”

The whole wish is four slices (owner agreed the order): **1 the chat** (this spec) · 2 „Mit tud rólam Boop”
(facts, people, memories, fix and forget) · 3 patterns and the day's text evaluation · 4 deeper context (graph,
council, wearable and capacity in pattern search, money and mail).

## 2. Goals, non-goals, anti-goals

**Goals (slice 1)**
- The answer arrives word by word, and while Boop looks something up the chat says what.
- Under every answer, collapsed, three disclosures: **Utánanézett** (what data it fetched and why),
  **Emlékek** (which past days / entries it recalled), **Tudom rólad** (which confirmed facts were relevant).
- Boop searches its memory **before every question** again (owner decision), uses the result and shows it.
- Learning is visible in the conversation: „Megjegyeztem” with undo, „Megjegyezném?” Igen / Ne, „Elfelejtettem”.
- A recalled memory can be marked „Nem ide illik”.
- **The daily conversation stays the default, and a separate conversation can be started any time** (owner
  decision); one list shows both, with search; separate conversations can be renamed and deleted.
- Boop's face in the chat is **Napszem** (owner pick from the spike): the warm orb with two eyes.
- **Answer mode** per question: Magától vált · Alapos · Gyors.
- **Personality** preset: Boop saját hangja (default = today's voice, unchanged) · Támogató · Tárgyszerű ·
  Adatmániás · Szigorú edző.
- Settings for the chat: steps open by default, suggested follow-ups, what Boop sees.
- The calendar and the day load are visible as sources when Boop used them (they already exist server-side).
- Every prompt on a path Boop uses says Boop, never mezo.

**Non-goals (later, in this order)**
- Photo sending (slice 1b, right after), file sending (1c). The „+” in the composer ships with **Étel rögzítése**
  only until then — no dead rows.
- „Mit tud rólam Boop” page, pattern page, day evaluation, graph / council in context, money and mail tools.
- A new home orb for the day load: handed to the Terhelés / Regeneráció work (`mezo-r36n9.288.20`, `.21`).
- A Google sign-in for the calendar: the iPhone's calendars (which include his Google calendar) are already read.
- Ghost mode, model picker, usage limits, health-record and file libraries from Bevel.

**Anti-goals**
- A list of „memories used” that is invented or decorative: every row must be something that was really put in
  front of the model for that answer.
- A second voice or a visible expert team; a second card surface or notification policy (spec
  `2026-11-11-boop-standalone-design.md` §5.1 rules).
- Losing a question when the net drops.

## 3. Constraints

- Look: the current Világos kit (`ios/BoopKit/Sources/BoopDesign/Vilagos/`), both appearances; no emoji; „Mezo” in
  no visible string. UX bar: playbook §9 (largest Dynamic Type, VoiceOver, reduced motion, smallest iPhone).
- Offline-first stays: a question asked without the net waits in the outbox and is answered when the net is back.
- Contract first; `companion` must not import `feature.boop`; health values never leave the product (no examples
  from real data in docs or fixtures).
- Cost: recall on every turn adds one embedding call and one vector search per question; Alapos mode uses the
  smart model. No new subscription or service.

## 4. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **A. Reuse the server contract, extend it narrowly (picked)** | Stream endpoint, `tools` / `refs` / `recalled`, turn-memory, retrieval feedback and thread endpoints already exist and are persisted with each message. Add: ambient recall on the live path, facts relevant to the turn, a `mode` on the request, a personality preference. Rebuild the app's chat screen on a streaming client. | Small server change, history shows the same disclosures, the web-era behaviour returns as it was. The app's chat store is largely rewritten. |
| B. App-only | Show what the sync answer already carries. | No streaming, „Emlékek” empty on most answers (no ambient recall), no modes or personality. Does not meet the wish. |
| C. Switch the server back to the old gear path | Ambient recall, graph and character blocks return at once. | Throws away the conversation-first design (ADR 0043) and its tool-driven reads; larger behavioural change than the owner asked for. |

The owner handed over the how; A is the builder's call.

## 5. Design

### 5.1 What he sees (spike = the executable reference)

- **Top bar:** list button · **Napszem next to the conversation's name** („Ma” + date, or its title) ·
  new-conversation button. No face beside the answers: his messages and Boop's answers use the full width
  (owner, spike round 2).
- **Empty conversation:** Napszem large, a greeting line, up to three ready questions.
- **His message:** bubble on the right. **Boop's answer:** text across the full width, then **one row**:
  - left, three icon pills with a count — magnifier (*Utánanézett*), memory (*Emlékek*), person card (*Tudom
    rólad*). A tap opens a **small bubble** over the row with that list: sources (name, why, what came back; a
    failed lookup marked; calendar and day load like any other source), memory cards (kind, date, gist, match %,
    „Nem ide illik”), or the facts that bear on the question (at most six). A pill with nothing is not drawn.
  - right, three **reactions — good · neutral · bad — as hand-drawn faces, no text** (owner, round 2). One can be
    picked; picking it again clears it.
  - with „Lépések kinyitva” on, the *Utánanézett* bubble opens by itself under the newest answer.
  - *Megjegyezném / Megjegyeztem / Elfelejtettem* chip when the turn produced one.
- **While answering:** Napszem in the title looks aside, a line „Utánanéz: …” names the sources as they are called,
  text streams.
- **Icons are the app's drawn 3D set** (owner, round 3: „az ikonok legyen a 3d ikonok… ezek nem passzolnak most
  az app designhoz”): the three info pills (`ikon-search`, `ikon-memory`, `ikon-facts`), the reactions
  (`ikon-react-good | -neutral | -bad`; unpicked ones dim once one is picked) and the attach sheet (`ikon-photo`,
  `ikon-gallery`, `ikon-file`, `meal-main`). Drawn to `docs/design_2.0/prototypes/boop-ios-spike/kaja/ikonok/BRIEF.md`;
  first versions are on the spike branch. **The attach sheet's rows carry a title only, no subtitle.**
- **Suggested follow-ups** (when switched on): **stacked one above the other right above the composer**, for the
  newest answer only (owner, round 2) — not a sideways scroller.
- **Composer:** text field; „+” (Étel rögzítése now; photo and file later); mode pill; mic; send.
- **List (drawer):** search · Napok (Ma, Tegnap, dates; first words of the day) · Külön beszélgetések (title, date;
  rename, delete) · Boop beállításai.
- **Boop beállításai:** Napszem, personality, Lépések kinyitva, Javasolt folytatások, Amit Boop lát (Naptár,
  Apple Health — read-only status rows; „Mit tud rólam Boop” arrives with slice 2 and is not shown before).
- **States:** loading history, failed answer with „Újra”, offline (question queued, chip), stream cut mid-answer
  (what arrived stays, „Újra” offered), degraded answer badge („nem ellenőrzött”).

### 5.2 Server

1. **Ambient recall on the conversation-first path.** Before the planner runs, embed the question once and run the
   existing recall (same budgets as the old gear path); its hits go into the prompt as the memories block and into
   `recalled[]`, with retrieval run/result ids so „Nem ide illik” can use the existing feedback endpoint. A failure
   of recall never fails the turn (savepoint pattern, bd memory `optional-db-reads-inside-a-turn-tx-use-jdbc-savepoint`).
2. **Facts relevant to the turn.** All enabled facts stay in the prompt as today; the response additionally lists
   the facts most similar to the question (≤ 6) — as `recalled` entries of a fact kind or a new `facts[]` field,
   whichever fits the contract with less churn (builder's call). Persisted with the message.
3. **Answer mode.** Optional `mode` on the send / stream request: `adaptive` (default, today's behaviour), `thinking`
   (smart model, higher reasoning effort, full planner budget), `fast` (cheap model, at most one look-up round, shortest answer). Stored on the message for the record.
4. **Personality.** One server-side preference (`default | supportive | factual | data | strict`; `default` adds
   nothing, so nobody's voice changes silently) rendered as a short
   tone block in the personal context; it changes tone only, never facts, safety lines or honesty rules.
5. **Suggested follow-ups.** Up to three short questions delivered with the finished answer (`done` / sync
   response); how they are produced (trailing structured block or a cheap follow-up call) is the builder's call,
   but they must not delay the first word. Omitted when the preference is off.
6. **Boop wording.** Base identity and memoir prompts say Boop for Boop conversations / this account's surfaces.
7. **Reactions.** The existing answer feedback (`putFeedback`, kind `chat_message`, `up | down`) gains a third
   verdict `neutral`; the app's three faces map to it. No reason picker in this slice.
8. **Separate conversations.** Created with a title; the daily one stays keyed by date as today. Both are Boop
   conversations. Rename and delete use the existing endpoints; the daily conversation cannot be deleted from the app.

### 5.3 App

- A streaming chat client (`delta`, `tool`, `phase`, `done`, `error`) beside the outbox: online → stream; offline →
  queue as today, delivered by the sync call, the answer then shows its disclosures from the stored message.
- The chat store keeps: the open conversation, its messages with tools / refs / recalled / facts / turn-memory,
  the conversation list, the chosen mode, the preferences; history is cached so the last conversation opens
  instantly and refreshes behind.
- Napszem replaces `VKBoopDot` in the chat (and only there in this slice; the Ma card's dot is the redesign's call).
- Generator filter gains the operations used (stream stays hand-written if the generator cannot do SSE).

### 5.4 Calls made after the builder check (mine, not the owner's — listed for his veto)

- Sync and stream paths behave the same: recall, mode, personality and follow-ups live in the shared turn logic, so a
  question queued offline gets the same answer quality.
- `adaptive` = exactly today's routing. `fast` = the cheap model, low reasoning effort and at most one
  look-up round, so it can still read data but does not dig. `thinking` = smart model + full planner budget.
- Recall budgets: the `ambient-recall.*` keys still in `application.yml`; recall runs concurrently with building the
  rest of the context so it adds little wait; its failure never fails the turn.
- „Tudom rólad” is labelled as *the facts about you that bear on this question* — all confirmed facts are in front
  of the model on every turn; this row shows the closest ones, not a claim about which the model leaned on.
- Web-era conversations appear under „Külön beszélgetések” with their old titles (they are his); their old answers
  show whatever was stored with them (many have no disclosures).
- A separate conversation gets the same day block as the daily one (today's date), and the nightly summary and the
  learners treat it like any chat of that day. Its title is the first words of his first message; he can rename it.
- Search is local, over titles and each conversation's first words. Full-text search is a later follow-up.
- Deleting a conversation removes its text; the sheet asks once „Felejtsem el azt is, amit ebből tanultam?” (existing
  forget-learned endpoint). The daily conversation is not deletable, enforced on the server too.
- „Nem ide illik” hides the card (with undo) and sends the existing retrieval feedback.
- The „nem ellenőrzött” badge rule is unchanged in every mode.
- Preferences (personality, steps open, follow-ups) are stored server-side with the existing companion preferences.

## 6. Left to the builder

Field shapes for facts and follow-ups; where the mode is stored; cache format; exact motion; the wording of every
row label (Hungarian, plain); how many history messages load at once; test fixtures (invented content only).

## 7. Open follow-ups (not in this slice)

- Graph tables have no new rows since mid-November; one council expert's calls fail often (21 of 31 in a week).
  Both get their own bd issues; neither blocks slice 1.
- `origin/feat/emlekezet-learning-pause` („Most ne tanulj”) — decide reuse in slice 2.
