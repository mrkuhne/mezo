# Boop — where the AI capabilities appear in the app (design)

- **Date:** 2026-12-09 · **Issue:** `mezo-r36n9.311` (epic `mezo-r36n9`, slice B8)
- **Status:** approved by the owner 2026-12-09 („Jóváhagyom”)
- **Inputs:** the owner's ask of 2026-12-09, the B8 server map
  (`docs/superpowers/research/boop-standalone/18-b8-server-map.md`), the shipped chat slice
  (`2026-12-09-boop-egy-ai-chat-design.md`, `mezo-r36n9.18`), two recon reports (below), decisions #210–#215.
- **Scope:** product design only. It says what each capability becomes and where it lives; each build slice still
  gets its own simulator spike and plan.

## 1. Intent and why

The server runs eight kinds of AI capability; the app showed one of them. The owner wants the old AI experience
back, but asked: „hogyan tudjuk nem overwhelming szinten megjeleníteni és integrálni az appba ezeket a featureket.
melyiket érdemes összevonni, melyiknek van hozzáadott értéke, melyik csak bloat.” This spec is the answer: three
groups, at most two new pages, the bar unchanged, and an explicit list of what never gets a surface.

## 2. Goals, non-goals, anti-goals

**Goals**
- Every capability of the server map has one verdict: keep / merge / background / cut, and one place.
- At most **two new pages**; two existing places gain one element each; no new bar item, no new notification.
- Everything that asks for the owner's judgement (fact candidates, new patterns) arrives in **one weekly moment**.

**Non-goals**
- The look of the new pages (simulator spikes, per slice). The deeper chat context (graph, council, money and
  mail look-ups in answers: `mezo-r36n9.321`). Un-hiding Évad, Energia or Kapacitás; their capacity patterns and
  season experiments stay where they are.

**Anti-goals**
- An inbox, a badge or a counter that nags. A fourth score. A daily pattern card. A graph view. A second place
  where Boop explains itself, a second card surface or notification policy (product spec §5.1 rules).

## 3. Constraints

- Live shell: **Ma · Napló · Edzés · Test**, the „Kérdezd Boopot” row and „+” (Világos kit, both appearances).
  There is no Boop tab and no Évad tab; Évad, Energia, Kapacitás, Pénz, Levél are hidden.
- Owner rules: no plain text-and-list pages; a carousel is never inside a card; nothing changes without his tap;
  one voice (Boop), no expert pages; never emoji, never „Mezo”; UX bar of playbook §9.
- Privacy: no real health values in docs, fixtures or Notion.

## 4. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **A. Three groups on a weekly rhythm (picked, #210)** | Per-answer trace in the chat; one „Mit tud rólam Boop” page; a rhythm of „Boop a napról” (daily, text) and „A heted” (weekly, all judgement calls). | Two new pages. A candidate or a new pattern may wait up to a week. |
| B. Bring back the web hubs | Tudástár with five parts, Minták page, Rólad inbox, Emlékek, day evaluation with score. | Everything visible, five or more new places, most rarely opened; overlaps between hubs. |
| C. Chat only | Everything else stays on the server; ask Boop if you want to know. | Calmest, but no way to see or fix what Boop knows, and learning needs approvals that never arrive. |

## 5. Design

### 5.1 Verdict per capability

| Capability (server map) | Verdict | Where it lives |
|---|---|---|
| AI chat (streaming, conversations) | keep — **shipped** | „Kérdezd Boopot” |
| What it looked up (tools, why, outcome) | merge → answer trace — **shipped** | icon row under the answer |
| What it remembered (recalled memories, relevant facts) | merge → answer trace — **shipped** | same icon row |
| Learning in the conversation (Megjegyezném / Megjegyeztem / Elfelejtettem) | keep — **shipped** | chip in the chat |
| Confirmed facts, people, fix / evidence / mute / forget | keep, one page | **„Mit tud rólam Boop”** (§5.2) |
| Fact candidates left over from conversations, from patterns and the weekly review | merge → weekly | „A heted” · „Ezt tanultam rólad” (§5.4) |
| „Most ne tanulj” (learning pause) | keep, finish it | switch at the bottom of „Mit tud rólam Boop” |
| Knowledge graph | background | no surface; feeds topic grouping and recall. Repair: `mezo-r36n9.322` |
| Long-term memory search, similar days, memory-layer overview, retrieval bookkeeping | background | only through the chat when he asks |
| Patterns: new ones to judge | merge → weekly | „A heted” · at most 3, evidence one tap down (§5.4) |
| Patterns: confirmed | merge | kept shelf on „A heted”; woven into Boop's morning message and answers when valid that day |
| Old swipe „Boop észrevette” card, Energia „Minták” tab, a Minták page | cut | — (legacy code may be removed with the slice) |
| Day evaluation, prose | keep, short | **„Boop a napról”** after the evening close and on the closed day in Napló (§5.3) |
| Day evaluation, 0–100 score and dimension breakdown | cut from the app | — |
| Daily summary | background | input of „Boop a napról”, the weekly text and recall |
| Weekly summary, weekly review lessons, weekly memoir | merge → weekly | „A heted” (§5.4) |
| Monthly summary | merge | „A hónapod” section on the first Monday's „A heted” |
| Predictions, feed, experiments, challenges, weekly suggestion (proactive) | cut / stay off | — |
| Council / character (experts) | background | only as lines in existing „miért?”; no page |
| What it knows at every question (day, facts, people, background) | background | invisible; deepening is `mezo-r36n9.321` |

### 5.2 „Mit tud rólam Boop” (new page 1, #215, #211)

- **Opens from** the chat's settings („Boop beállításai”) and the account sheet. Not in the bar.
- **Top:** a short picture written by Boop, „Így ismerlek” (a few sentences from the confirmed facts; regenerated
  when the facts change, never more than once a day).
- **Facts by topic** (for example: célok, szokások, étkezés, egészség, életmód; the final topic set is the
  builder's call, 5–7 at most) and **the people** he has told Boop about.
- **On a fact:** Javítom · Honnan tudod · Most ne használd · Felejtsd el. „Honnan tudod” shows the evidence the
  server already keeps.
- **No candidate inbox here.** Candidates are asked in the chat on the spot or in „A heted”.
- **Bottom:** the „Most ne tanulj” switch, with a line saying what it stops.
- **Not shown:** graph, observations, effects, similarity numbers, the memory layers.
- States: empty („Még keveset tudok rólad” with a way into the chat), loading, failed, offline (cached, read-only).

### 5.3 „Boop a napról” (existing places, #213, revised #217)

- **Revised 2026-12-09 (#217):** the evening close was used once ever, while the server's evaluation of the previous
  day is ready every morning (26 of the last 30 days, 3–5 sentences, written for morning reading). So the text is
  read **in the morning**: one quiet row „Boop a tegnapodról” in the existing Boop card on Ma opens it (no new card),
  and **every past day in Napló** shows it. The evening close keeps its one sentence.
- Source: the day evaluation's prose (`getDayEvaluation`, pre-generated nightly). No score, no dimension list.
- No text for a day (thin, empty, failed) → nothing is drawn; never a placeholder that promises one.

### 5.4 „A heted” (new page 2, #214, #212, #211)

- **One card on Ma on Mondays**, gone once he has gone through it, back next Monday. It replaces the separate
  „Heti tanulás” card of 2026-12-08; that feature becomes a section here and its detailed page stays behind it.
- **The page, top to bottom:**
  1. *A hónapod* — only on the first Monday of a month (the monthly summary, short).
  2. *A hét története* — the weekly memoir / summary, short.
  3. *Mi ment jól, mi a tanulság* — the weekly review's lessons.
  4. *Új minták* — at most 3; each: Igaz · Figyeljük tovább · Nem rólam szól; evidence one tap down.
  5. *Ezt tanultam rólad* — at most 5 fact candidates: Igen · Nem · Pontosítom.
  6. *Megtartott minták* — the shelf of confirmed and watched patterns.
  7. *Heti tanulás* — the existing section, leading to its own page.
- A section with nothing to show is not drawn. Candidates and patterns beyond the caps wait for next week, best
  first; ones he never answers age out quietly on the server's existing rules.
- Earlier weeks can be paged from the page head. No notification of its own; it may at most register one
  candidate with the existing two-a-day policy (decided in the slice).
- Must follow the owner's page rules: hero, cards, a small graphic of the week's shape; no bare list.

### 5.5 What the app looks like after this

New pages: 2. Existing places with one new element: the Boop card on Ma + every past Napló day („Boop a napról”, #217), Ma on Mondays
(„A heted”). Bar: unchanged. Invisible for good: graph, day score, nightly machinery, council, similar days,
predictions.

## 6. Build order after the chat (proposal)

| # | Slice | Issue | Why this order |
|---|---|---|---|
| 1 | „Boop a napról” | `mezo-r36n9.327` | Smallest, daily value, no new page; the server text exists (morning + Napló, #217). |
| 2 | „Mit tud rólam Boop” | `mezo-r36n9.319` | The place to fix what Boop knows must exist before the weekly flow feeds it more. Includes finishing „Most ne tanulj”. |
| 3 | „A heted” | `mezo-r36n9.320` | Largest; folds in patterns, candidates, weekly and monthly texts, and the Heti tanulás card. |
| — | Repairs alongside | `.322` (graph stopped growing), `.323`, `.324` | Background health; none shows in the app. |
| 4 | Deeper context in answers | `mezo-r36n9.321` | Unchanged, last. |

Each slice: short brainstorm → simulator spike (owner OK) → plan with *Kész, ha…* (owner OK) → build.

## 7. Prior art (researcher, 2026-12-09)

Coverage is thin: three pages opened, the rest search summaries; no Apple HIG text was retrieved.
- **Adopted — memory in one quiet place behind the AI's own settings, by category, each item mutable, no inbox:**
  WHOOP „My Memory” (<https://gadgetsandwearables.com/2026/05/08/whoop-memory/>), Oura Advisor memories
  (<https://support.ouraring.com/hc/en-us/articles/39512345699219/>).
- **Adopted — explicit facts plus a short inferred picture:** ChatGPT memory (search summary,
  <https://help.openai.com/en/articles/8590148-memory-in-chatgpt>) → „Így ismerlek” above the facts.
- **Adopted — few insights, a kept shelf, evidence on demand:** Bearable's „Discoveries” and its own note that some
  correlations are noise (<https://bearable.app/support/troubleshooting/my-correlations-are-wrong-dont-make-sense/>);
  „insight fatigue” from obvious findings (<https://babbageinsight.substack.com/p/the-tyranny-of-the-obvious>).
- **Rejected — a visible knowledge graph:** no app was found where it is valued (absence of evidence, not proof).
- **Not verified:** that daily AI evaluations are valued; hence short text, no score, and weekly as the main cadence.

## 8. Codebase terrain (investigator, 2026-12-09)

- Live shell `ios/Boop/Shell/VilagosShell.swift` (tabs Ma, Napló, Edzés, Test; chat as a layer); hidden areas in
  `ios/Boop/Shell/HiddenAreas.swift`. Ma: `ios/Boop/Ma/MaPage.swift` (three score rings, Monday „Heti tanulás”
  card, Boop message card). Napló: `ios/Boop/Naplo/NaploPage.swift`, past day `NaploDayDetail`. Evening close:
  `ios/Boop/Ritmus/EsteFlow.swift` (`day_close.boop_line`). Account: `ios/Boop/Shell/AccountSheet.swift`.
- The Ma wall, `ObservationStack` and the Energia „Minták” tab exist only on legacy / hidden paths.
- Server read models not called by the app: `getDayEvaluation` (`api/feature/me-week/me-week.yml`), facts /
  candidates / evidence / forget, people, patterns list / monitor / reply (`api/feature/companion/companion.yml`),
  weekly review, memoir, period summaries (`api/feature/proactive/proactive.yml`), graph. Text lengths not measured.
- Patterns to follow: a new operation joins the generator filter or a hand-written lenient client; cached content
  first (`ServerCache`), fresh behind; writes through the outbox with `clientRef` where offline matters.
- Traps: `docs/features/boop-ios.md` §1–§2 still describe the old ring home; the learning pause lives on
  unmerged branches (`origin/feat/emlekezet-learning-pause*`, `mezo-rrjxe`); memoir prompt wording (`.324`).

## 9. Left to the builder

Topic set and the wording of every label; how „Így ismerlek” is produced; ranking of candidates and patterns for
the weekly caps; whether a short server text is needed for „Boop a napról” or the existing prose is trimmed;
cache formats; whether „A heted” rings once through the existing policy.
