# Boop — a napi négy bejelentkezés újratervezése (design)

> Owner brainstorm 2026-12-10 (session „Daily check-in kérdések és UX"). Issue: see §11. Language: technical English;
> owner-facing strings in Hungarian. Look canon: `2026-12-07-boop-vilagos-ujrahuzas-design.md` §11–§13 (the „világos"
> / Kaja-minta look, `VK*` kit) — this spec builds on it, never against it.

## 1. Intent and why

The owner wants to **see what affects his energy during the day** and believes the 14 check-in questions reveal a lot
that Boop should use. Today the phone asks only the five core items plus one rotating „question of the day", so
most of the 14 are thin; the summary screen is plain and its title („Ráesett a görbére") is meaningless to him; the
„Test" item is unclear; and the Napló shows one „Bejelentkezés" card without telling which of the four moments are
done. He wants check-ins that feel quick, alive and rewarding — „megérte megcsinálni".

Owner's words (verbatim, Hungarian): „mind a négyhez kéne mindegyik kérdés, ami megvan az appban" · „Jobban akarom
látni, mi hat az energiámra napközben" · „egy pici AI szöveg … ami reactol napi heti kontextusból az értékelésedre,
csak hogy érezzük, hogy itt van veled. olcsó modell snapshot kontext adatokkal" · „animált screen … szép … full
screen … egy pici reward hogy megérte" · „data reward akár vagy valami gamified".

## 2. Goals, non-goals, anti-goals

**Goals**
1. Every moment (Reggel · Délben · Délután · Este) asks a fixed, time-fitted, wider question set (§5.1), decided by the
   server (§5.2).
2. The question screens: full screen, a moving gradient background per question, a much larger dial, and a small
   animated 3D figure per question that reacts to the answer (§5.3).
3. The summary screen: full-screen, animated reward moment + a clear Hungarian title + Boop's short reaction from
   today's and this week's context; then a carousel: *Amit most kiszámoltunk* · *Boop tanul rólad* · *Javaslat*
   (§5.4).
4. The evening close stores the full evening set (§5.5).
5. Napló: a „Mai négy" strip showing each moment as done / missed (catch-up) / upcoming (§5.6).
6. A handover note for the two calculation sessions (§10).

**Non-goals (owner 2026-12-10: „regeneráció és terhelés számítást most ne piszkáljuk")**
- No change to how Forma/Regeneráció, Terhelés, the energy curve, capacity or training readiness are **computed**
  (`BoopScores`, `BoopTerheles`, `EnergyCurveModel`, `capacity/**`, `ReadinessAssessor`). Those belong to
  `mezo-r36n9.288.21` (Regeneráció) and `mezo-r36n9.288.20` (Terhelés). This work only reads what they publish.
- No new proposal kinds. The *Javaslat* card shows proposals the app can already make today.
- The parallel `ios/Rpg` app is not touched.

**Anti-goals (would make it a failure even if it works)**
- A check-in that feels long: no step may need more than one gesture per question; „Most csak ennyi" always works.
- Points, levels, streak counters or XP — the old gamification is hidden in Boop by decision (boop skill §2). The
  reward is **data and progress toward a finding**, not points.
- Any invented number or pattern on the summary: every figure shown is computed by an existing engine or hidden.
- Emoji, SF Symbols as figures (chevrons/arrows only), „Mezo" in a visible string.

## 3. Constraints

- Offline-first: a check-in always lands in the ledger first, then the outbox (`RitmusEnvironment`). The question
  set must be available offline (cached plan, built-in fallback).
- The check-in API already accepts any subset of the 14 items in any slot (`api/feature/checkin/checkin.yml`), so
  the phone→server write needs **no contract change**. The evening close does (`DayClosePayload`, §5.5).
- Item ids and scales stay unchanged (promised to the Regeneráció session): every scale 1–10; pain = boolean +
  regions + intensity 1–10; craving 1–10 + kinds; missing = NULL (asked + null = skipped; not asked = absent;
  `quickExit` on „Most csak ennyi").
- Look: `VK*` kit, both light and dark mode (§13 of the look spec), 3D icon set rules (§12.6), MeshGradient for
  painted backgrounds (`VKHeroPanel` pattern). Dynamic Type at the largest sizes, VoiceOver labels („Energia, 7 a
  tízből"), Reduce Motion → static figures, no animation loops.
- Boop's reaction uses the cheap model and must never block: offline or failed → the existing calm line.

## 4. Approaches

Where does the per-moment question set live?

| Approach | Trade-off | Decision |
|---|---|---|
| **A. The server decides** — the phone reads the slot's `items` from `GET /api/biometrics/checkin/plan` (already returned, ignored today), caches it per date in the ledger, falls back to the last cached / built-in list offline | One place to change; moving a question needs no reinstall; a bit more work now (ledger struct + fallback) | **Picked by the owner** („a szerver döntsön, mehet") |
| B. Hard-coded in the phone (`CheckInQuestions`) | Fastest; every change is a reinstall; server and phone lists can drift | Rejected |

Summary screen layout: reward hero + three stacked cards was offered; the owner chose **hero (reward moment + Boop
line) with the three cards in a carousel** („lapozós legyen … carouselben").

The rotating „question of the day" is retired (my call): with fixed full sets every item is asked daily, so the
planned-missingness rotation has nothing to balance.

## 5. What was decided

### 5.1 The question set per moment

Labels are the phone's. Every moment asks **the eight always-items** first, in this order:

1. Energia — „Mennyi energia van benned most?" (Üres … Tele)
2. Hangulat — „Milyen a hangulatod?" (Nagyon rossz … Nagyon jó)
3. Feszültség — „Mennyire vagy feszült?" (Nyugodt … Túlfeszült)
4. **Fizikai fáradtság** (item `body`, renamed from „Test") — question „Mennyire friss a tested?" with anchors
   „Fáradt, nehéz" … „Friss" (keeps the existing polarity: higher = better; my call on exact copy)
5. Fejtisztaság — „Mennyire tiszta a fejed?" (Köd … Éles)
6. Motiváció — „Mennyi kedved van a mai dolgaidhoz?" (owner: „motiváció napközben is számít")
7. Éhség — „Mennyire vagy éhes most?" (owner: „éhség … reggel is fontos és este is")
8. Sóvárgás — „Kívánsz most valamit?" + kinds (same owner line)

Then per moment:

| Moment (slot) | Extra items | Total |
|---|---|---|
| Reggel (06:30) | Kipihentség, Izomláz, Fájdalom | 11 |
| Délben (10:00) | Emésztés | 9 |
| Délután (14:00) | Emésztés, Fájdalom | 10 |
| Este (20:00, the evening close) | Emésztés, Kapcsolódás, A nap mérlege | 11 |

Config change: `mezo.checkin.plan.slots` in `application.yml` gets exactly these lists; the adaptive item is
switched off (e.g. `adaptive.enabled: false` or `random-share` + empty need pool — builder's choice, the plan must
return `adaptive: null`). `CheckInItem` copy on the server follows the phone's labels for `body`.

**Speed rules:** the dial starts at today's last answer for that item (existing `startValue`), else 5; *Tovább*
keeps it; „Most csak ennyi" from the second item saves what is answered; pain „Nem" skips regions/intensity; target
≈ 45 s for 11 items.

### 5.2 The server is the source of the set

- The phone reads `items` (ordered ids) from the slot plan and caches them in `CheckInPlanLite` (new optional field,
  old day files decode it as nil).
- Order of fallback: today's cached plan → the most recent cached plan for the same slot → a built-in copy of the
  §5.1 lists. An id the build does not know is skipped (never a crash).
- The question copy (label, question, anchors, kind, options) stays in `CheckInQuestions` on the phone, kept in step
  with the server's `CheckInItem` by hand (existing comment); only *which* and *in what order* come from the server.

### 5.3 The question screens (all four moments)

- **Full screen**, background a 3 × 3 MeshGradient in the question's own hue pair, slowly drifting; moving to the
  next question cross-fades the gradient to the next hue (≤ 0.6 s). Each item gets its own hue pair (builder picks
  from the look spec's palette; energy keeps the Terhelés/energy hue already used).
- **The dial** (`VKDialRing`) grows to ~80 % of the screen width (bounded so the question and buttons fit on the
  smallest iPhone at default Dynamic Type), big number in the middle, the anchor words under it. Swipe on it stays
  (soft haptic per step); add **tap on the ring position** to jump to a value (one gesture).
- **An animated 3D figure per item** above the question, in the 3D icon set's style (§12.6: SVG, glossy, top-left
  light), that **reacts to the value**:
  energia — battery filling · hangulat — cloud that clears to sun · feszültség — spring that relaxes ·
  fizikai fáradtság — figure/muscle from slumped to upright · fejtisztaság — fog that clears from a lens ·
  motiváció — lightning bolt brightening · éhség — plate filling/emptying · sóvárgás — sweet treat ·
  kipihentség — moon to sunrise · izomláz — muscle with warmth glow · fájdalom — body outline with a soft pulse
  at the chosen region · emésztés — stomach calm vs. bubbly · kapcsolódás — two dots drawing together ·
  a nap mérlege — scale tipping.
  Technique (builder's call, settled in the spike): 2–3 value-stage SVG variants cross-faded and/or SwiftUI
  transforms on layered parts, plus a gentle idle breathe (scale 1.0 ↔ 1.03, 3 s). Reduce Motion → the stage
  variant only, no idle motion. Reuse existing `ikon-*` art where it fits (battery = `ikon-recovery`).
- **Top**: the moment name + time („Délben · 12:40"), progress dots (one per item, current one wide).
- **Bottom**: *Tovább* (primary), *Kihagyom*, and „Most csak ennyi" from the second item — as today.

### 5.4 The summary screen

Full screen, no plain ground: the moment's hue as a MeshGradient behind the hero.

**Hero — the reward moment**
1. **A nap négy bejelentkezése**: four segments (Reggel · Délben · Délután · Este); the one just saved fills with an
   animation; when all four are done a short celebration (a ring closing + soft glow, ≤ 1.5 s, haptic success).
2. **Title** — a plain Hungarian sentence replacing „Ráesett a görbére": the energy number + its verdict against the
   predicted curve, e.g. „7-es energia — jobb, mint vártuk" / „5-ös energia — ahogy vártuk" / „3-as energia —
   kevesebb, mint vártuk". The existing `CheckinFlow.verdict` logic gives the comparison; without a predicted curve
   the title is „7-es energia most". Small overline: „DÉLBEN · 12:40".
3. **The big energy curve** (`VKEnergyCurveCard`, taller than today — ~1.5×), the new dot **drops onto the curve**
   with a spring; earlier dots of the day visible; tap a dot → its answers (as today).
4. **Boop's reaction** — one or two sentences reacting to *this* check-in in the light of today and this week
   (owner: „napi heti kontextus", cheap model). Extends the existing check-in line (`DayCloseLineWriter`
   `checkInPrompt` / `POST /api/day-close/{date}/checkin-line`): the prompt gets **all answered items** of this
   check-in (not only the core five), today's earlier check-ins (all items), and a compact 7-day context (per-item
   week average and the item that moved most vs. its week average). No new endpoint. Offline/failed → the calm line.

**Carousel** (`NKCarousel`-style swipe row under a bare section head, dots under it; never inside a card — boop
skill §2):
- ***Amit most kiszámoltunk*** — only real computed figures:
  - today's **load budget** from the brief: `terheles {score, targetMin, targetMax, state}` (exists today);
  - **Regeneráció**: the Forma score, and — once the Regeneráció session ships it — how many points the morning
    check-in moved it (`regeneracio.contributors[key=checkin].points`); the delta line hidden until then;
  - **the item that moved most this week** (e.g. „A feszültséged 3 napja csökken") from the check-in history — a
    plain per-item comparison, gated (≥ 3 days of answers for the item, else not shown).
- ***Boop tanul rólad*** — progress toward a finding. Source: Boop's live hypotheses that read a check-in series
  (`PatternEntity` proposed/monitoring with a check-in test plan, as `HypothesisCheckInNeedSource` already finds
  them): title in plain Hungarian („Hat-e az ebéd a délutáni energiádra?"), a progress bar „5 / 8 nap", and „még 3
  …, és megmondom". When the gate is reached the card says the result is ready and opens it. No live hypothesis →
  the card shows the next thing Boop can learn from the check-in series that is thinnest, or is left out. Never a
  made-up finding. Which one: the live hypothesis closest to its gate (production has 12, all with an 8-day
  minimum); titles not in Hungarian are rewritten for display or the hypothesis is skipped. A new read endpoint (or a field on an existing one) may be needed — builder's call, contract first.
- ***Javaslat*** — present only when an existing engine has an open proposal for today relevant to how he feels,
  with its „miért?" and one-tap accept. Sources (my call, both exist server-side — wiring, not new maths):
  1. **training readiness** — `GET /api/train/readiness/today` (`api/feature/train/train-readiness.yml`): when it
     carries a lighten suggestion and no choice yet → „Könnyebb edzés ma" with its reasons as „miért?"; accept /
     keep posts the existing day choice (LIGHTENED / KEPT);
  2. **capacity** open proposals for today (the existing `ios/Boop/Kapacitas/ProposalCard.swift` look and accept).
  Readiness first. Neither → the card is not in the carousel.

**Bottom**: „Mondj hozzá egy mondatot" (voice/typed, as today) and *Kész*.

### 5.5 The evening close stores the full evening set

The evening close (`EsteFlow`) becomes, in order:
1. **the evening check-in** in the question-screen style — the server's `20:00` item list minus `day` (today:
   the eight always-items, energy first — no separate energy step — then emésztés, kapcsolódás). The list comes
   from the 20:00 slot plan like the other moments (a fourth plan path, cached per date; built-in fallback); an id
   the build does not know is skipped. „Most csak ennyi" here jumps to step 2, keeping what was answered;
2. **the day's goal** (as today);
3. **„A nap mérlege"** in the old rating position, on the 1–10 dial — it **replaces** the 1–5 rating (my call: one
   rating). It stays **required to close**, as the rating is today (not skippable, not covered by „Most csak
   ennyi");
4. *Mesélj* and *Lezárom a napot* (as today).

Server: `DayClosePayload` gains optional evening check-in values (same shape as `CheckInPayload.values` +
pain/craving fields + `askedItems`/`quickExit`) and an optional `dayBalance` 1–10. `mergeEvening` writes all of
them to the 20:00 slot (`day_rating` = the 1–10 value as given). **The `day_close` record keeps its 1–5
`day_rating`** (no migration, capacity's `GOOD_RATING = 4` and other readers unchanged): the server derives it as
`ceil(dayBalance / 2)` when the new field is sent. Old phones sending the old 1–5 `dayRating` keep working as today
(×2 into the slot). Contract change → regenerate + sync the iOS openapi.

### 5.6 Napló — „Mai négy"

The single „Bejelentkezés" card (`NaploCheckinCard`) becomes a four-segment strip, one column per moment:

```
 REGGEL     DÉLBEN     DÉLUTÁN      ESTE
 ✓ 7:40     ✓ 12:40    ○ kimaradt   · 20:00-tól
 energia 6  energia 7  [Pótlom]
```

- **done** — check time + energy, the moment's figure small; tap → that check-in's answers (existing detail view).
- **missed** — „kimaradt" + *Pótlom* (the existing catch-up, `NaploCatchUp`, stamped at the moment's own time).
- **upcoming** — when it opens, by the phone's own windows (`CheckInMoment.moment`: Délben from 10:00, Délután
  from 14:30, Este from the evening close's time); the current one is highlighted with *Most kitöltöm*.
- Este = the evening close: done when the day is closed.
- Past days show the same strip read-only (missed ones with *Pótlom* within the existing 7-day window).
- Keeps the existing *Napzárás* entry in the evening.

### 5.7 Simulator spike outcome — binding, supersedes §5.3/§5.4 where they differ (owner, 2026-12-10)

Spike: branch `feat/boop-napi-negy-bejelentkezes`, `ios/Boop/Spike/CheckinSpike*.swift` (DEBUG, `-checkinSpike
kerdes|osszegzo|naplo|figurak`), three owner rounds; owner OK „Jó, jöhet a terv". The spike is the executable look;
the build moves its code into the real screens and deletes the spike folder.

**Question screens**
- **Every item has its own drawn figure** (owner: „nagyon tetszenek … legyen mindegyiknek saját és picit mozogjanak
  is"). The figures are **drawn in SwiftUI** (shapes + gradients + gloss, the 3D icon set's light and shadow), not SVG
  assets, because they react continuously to the dial; each has a value state (1–10) **and** a gentle time loop
  (`TimelineView`), Reduce Motion → value state only. The set (spike `SpikeFigure.Kind`):
  energia — battery filling, bubbles, bolt when full · hangulat — sun behind a cloud, rays turning, rain when low ·
  feszültség — stacked-ring spring, trembling when tense, slow bounce when calm · fizikai fáradtság — white little
  figure, slumped → waving · fejtisztaság — **light bulb**, dark → lit, rays, glint · motiváció — yellow bolt on a
  **violet** ground · éhség — plate emptying, steam, fork tapping · sóvárgás — **follows the chosen kind**: édes =
  cookie, sós = pretzel, zsíros = fries, bármit = cookie · kipihentség — moon with twinkling stars → rising sun ·
  izomláz — **dumbbell** sinking, red ache glow pulsing stronger, on a **slate** ground · fájdalom — body outline,
  the red pulse **moves to the chosen region** · emésztés — tummy, bubbly/yellowish → calm/green with a smile ·
  kapcsolódás — two orbiting dots drawing closer · a nap mérlege — balance tipping to a **gold** pan on a **teal**
  ground. Hue pairs per item as in the spike's `SpikeItems.all` (chosen for contrast with each figure).
- **„Fizikai fáradtság"** copy: question „Mennyire fáradt a tested?", anchors „Nagyon fáradt" … „Egyáltalán nem"
  (higher = better, unchanged polarity; owner did not understand „friss test").
- **Pain**: first „Fáj valami?" with *Nem* / *Igen* (Nem = `pain=false`, next item); *Igen* → region chips (the 12
  regions) + the intensity dial, figure pulse at the region.
- **Craving**: the kind chips (Édes, Sós, Zsíros, Bármit) on the screen with the dial.
- **Back**: from the second item the top-left button is a back arrow to the previous question; a swipe right from the
  left edge does the same; answers given so far are kept (owner: „nem tudok visszalépni"). On the first item it closes.
- Dial ~62 % of the width (smaller when chips are shown), swipe + tap-to-value.

**Summary screen**
- **Hero = Boop's mood**, not the four-ring (owner: „túl nagy a hero és nem mond semmit … cuki kis animated mozgás
  booptól ami attól függően változik, hogy milyen összesítéseket logoltál … legalább 10 státusz"). Boop's sun face
  („Napszem", `VKBoopFace` look) with its own eyes, mouth, motion and props per state; title + one „why" sentence
  built from the answers; the four moments as tiny pills next to „DÉLBEN · 12:40". Background: **`VKHeroPanel`**
  (the Ma page's top band, owner: „mint a Ma oldalon"), tone by state.
- **15 states, picked by priority** (first match wins; spike `SpikeMood.pick`; thresholds are a starting point,
  builder may tune with tests):
  1 Fájós nap — pain intensity ≥ 5 · 2 Feszült vagy — stress ≥ 7 · 3 Lemerültél — energy ≤ 3 and body ≤ 4 ·
  4 Ködös a fejed — mental ≤ 3 · 5 Borús hangulat — mood ≤ 3 · 6 Korog a gyomrod — hunger ≥ 8 · 7 Nasira vágysz —
  craving ≥ 7 · 8 Izomlázas vagy — morning, soreness ≥ 6 · 9 Álmos vagy — rested ≤ 3 · 10 Ragyogó formában —
  energy ≥ 8, mood ≥ 8, stress ≤ 3 · 11 Lendületben vagy — energy ≥ 7, motivation ≥ 7 · 12 Jó napod volt —
  evening, day ≥ 8 · 13 Jó volt emberek közt — evening, connection ≥ 8 · 14 Nyugodt vagy — stress ≤ 3, mood ≥ 6 ·
  15 Kiegyensúlyozott — otherwise.
  The „why" sentence is assembled on the phone from the deciding answers plus a comparison when available (today's
  earlier answer, the item's 7-day average from the ledger): e.g. „8-as feszültség, magasabb a heti 5-ös átlagodnál".
  Pure function, unit-tested; no model call. Boop's cheap-model reaction (§5.4, owner: „egy pici AI szöveg") is shown
  as Boop's card **under the hero** (between the hero and the chart pager) when it arrives; the rule-built „why" in the
  hero shows at once and offline.
- **Charts = a screen-to-screen pager, no card** (owner: „ne csak energia … carousel és screen to screen ne kártya …
  halványan mutatjuk mi van balra és jobbra … középre van scrollozva energiára"): pages in order Hangulat ·
  Feszültség · **Energia (opens here)** · Fejtisztaság · Fizikai fáradtság · Motiváció · Éhség · Sóvárgás; each page
  ~84 % wide, neighbours peek at 32 % opacity, scaled 0.9; content: the item label + a trend phrase (vs. the week
  average), today's latest value large, today's answers as connected dots over 06–22, the week average dashed; the
  energy page also draws Boop's predicted curve. A name strip under the pager (current lit, tap to jump).
- **Info pager** (*Amit most kiszámoltunk* · *Boop tanul rólad* · *Javaslat*) uses the same peeking pager (cards),
  dots under it. Contents as §5.4.
- Then „Mondj hozzá egy mondatot" and *Kész*.

**Napló „Mai négy"** as in the spike (§5.6 unchanged).

## 6. Prior art (researcher, 2026-12-10)

- **EMA burden** — prompts per day did not predict compliance; **items per prompt did** (JMIR 2024 factorial trial
  https://www.jmir.org/2024/1/e50275; EMA compliance meta-analysis https://pmc.ncbi.nlm.nih.gov/articles/PMC9999286).
  *Adopted partly:* four fixed-time moments kept; the owner chose 9–11 items, so speed rules (one gesture, prefill,
  „Most csak ennyi") carry the burden. *Rejected:* the 3–5 item cap (owner wants the data).
- **Bearable** factor-vs-no-factor reports with a minimum-sample gate
  (https://bearable.app/support-archive/page/7/) → *adopted* as the rule for *Boop tanul rólad*: progress toward a
  gate, association wording, never causal.
- **Visible** baseline-relative score, first score after ~4 days, graceful when a check-in is missed
  (https://help.makevisible.com/en/articles/10125371-morning-stability-score) → handed to the Regeneráció session.
- **Whoop / Bevel** keep recovery physiological; subjective measures track load more sensitively (Saw et al. BJSM
  2016, https://pmc.ncbi.nlm.nih.gov/articles/PMC4789708) → handed over (§10), out of scope here.
- **HealthKit State of Mind** (WWDC24 10109) — *not adopted now*: our 1–10 items are finer; a later option.

## 7. Codebase terrain (investigator, 2026-12-10)

- iOS: `BoopCore/Ritmus/CheckInQuestions.swift` (asks core 5 + adaptive; `others` copy), `CheckInSlot.swift`
  (moments → slots 06:30/10:00/14:00 by capture clock), `RitmusPayloads.swift` (`CheckInPayload.values` already
  generic; `DayClosePayload` dayRating 1–5), `DayLedger.swift` (`CheckInPlanLite` keeps only adaptive),
  `ios/Boop/Ritmus/{CheckinView,CheckinFlow,CheckinDone,EsteFlow,EsteView}.swift`,
  `ios/Boop/Naplo/{NaploCards,NaploPage,NaploCatchUp}.swift`.
- Backend: `feature/biometrics/checkin/service/{CheckInItem,CheckInPlanService,AdaptiveItemChooser,CheckInService}`
  (`mergeEvening` writes energy + day_rating only), `application.yml` `mezo.checkin.plan.slots` (shipped 9/7/8/11
  items, ignored by the phone), `feature/dayclose/service/{DayCloseService,DayCloseLineWriter}` (check-in line sees
  only core 5), `CheckInText` (the single prompt-side renderer of all 14 — reuse it for the line).
- Consumers that change behaviour with denser data (read, don't edit their maths): `MetricSeriesService` day
  averages, companion flag rules on `CheckInSavedEvent`, `DayScoreService.countsAsFilled` (core-5 rule — still
  holds, the five stay in every set), capacity `CapacityCheckinAdapter` (latest slot), `ReadinessAssessor` (morning
  rested/soreness/motivation/pain — now always present in the morning).
- Traps: the brief's input hash covers only slot + done (`BoopBriefService`); `CheckInQuestions` ↔ `CheckInItem`
  copy kept by hand; the evening merge overwrites; ArchUnit ports for cross-feature reads (companion);
  regenerate `docs/CODEMAP.md` after merges; focused ITs with `-Dmezo.test.use-testcontainers=true`; existing tests
  pin today's behaviour (`CheckinFlowTests`, `EsteFlowTests`, `CheckInQuestionsTests`, `CheckInCatchUpTests`,
  `CheckInPlanServiceIT`, `CheckInPlanApiIT`).

## 8. Calls made by the session (owner may override)

1. The question of the day is retired.
2. „Test" → „Fizikai fáradtság", question „Mennyire friss a tested?", polarity unchanged.
3. Tap-to-value on the dial in addition to swipe.
4. The evening rating becomes the 1–10 „A nap mérlege" (one rating, required to close); the `day_close` record
   keeps a derived 1–5 so capacity and other readers are untouched.
5. *Javaslat* shows only existing proposal kinds (training readiness, capacity); *Amit most kiszámoltunk* hides any
   figure not yet published.
8. The evening check-in follows the server's 20:00 list like the other moments.
6. Figures per item, the hue per item and the animation technique are settled in the simulator spike.
7. The Rpg app is not touched.

## 9. Left to the builder

- Exact hue pairs per item; figure art (drawn to `kaja/ikonok/BRIEF.md`), stage count per figure.
- How the adaptive item is switched off in config; the read surface for *Boop tanul rólad* (contract first).
- The 7-day context shape in the check-in line prompt and its token budget (cheap model).
- Carousel card sizes; how the „item that moved most" is worded (association language only).

## 10. Handover to the calculation sessions

`docs/superpowers/handovers/2026-12-10-bejelentkezes-adatok-handover.md` — what data the redesigned check-ins
produce, field names and scales, and what the summary screen reads from them.

## 11. Delivery

Issue under `mezo-r36n9` (Owns: `ios/Boop/Ritmus/**`, `ios/BoopKit/Sources/BoopCore/Ritmus/**`,
`ios/Boop/Naplo/NaploCards.swift` + the check-in parts of `NaploPage.swift`, new figure assets under
`ios/Boop/Assets.xcassets/Ikon/`, backend `feature/biometrics/checkin/**` plan + evening merge, `feature/dayclose/**`
line + payload, `api/feature/checkin/checkin.yml` + dayclose contract). Simulator spike (question screen, summary,
Napló strip) → owner OK → plan with *Kész, ha…* → build → gates → merge → deploy → install → live check.
