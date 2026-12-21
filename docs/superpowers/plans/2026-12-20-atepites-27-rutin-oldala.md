# Átépítés — 27 Rutin oldala (`mezo-r36n9.421.32`)

> Row 27 of the Atlas · Porcelán rebuild (`/atepites`). The Rutin page and its card in the final look, behind the
> „Új kinézet" switch. Branch `feat/atepites-27-rutin-oldala`. One OK covers the look and this plan (SKILL.md §5).

## The folder split (rows 27 and 28)

| File | Lines | Row |
|---|---|---|
| `Rutin/RutinHub.swift` — `RutinHub`, `RutinLaunch`, `RutinWizardCover`, `RutinMaCard`, `RutinPage` | 428 | **27** (the page and the card; the hub and the cover are shared plumbing, untouched) |
| `Rutin/RutinMotion.swift` — `RTLivingHero`, `RTCurveChart`, `RTFillLine`, `RTOrb`, `RTTick` used by the page and the card; the rest is the wizard's | 706 | shared; the new page uses none of them |
| `Rutin/RutinSteps.swift`, `RutinModel.swift`, `RutinFoodModel.swift`, `RutinArany.swift`, `RutinLancaid.swift` | 2 867 | **28** (the builder) — not touched |

Today's page is ~240 lines; the row is far below one session's size. Nothing is split off.

## Entries

| Entry | Today | With the switch on |
|---|---|---|
| Ma card (old `MaPage`, planned / running Rutin) | `RutinPage` | `RutinDoor.page` → `PRutinPage` |
| The running Rutin's scene on Ma (old `MaRutinScene`) | `RutinPage` | `RutinDoor.page` |
| Ma card and scene in Porcelán (`PMaRutinCard`, `PMaRutinScene`, A2) | `RutinPage` | `RutinDoor.page` |
| Weight page's 12-week sheet | the Súly + Alvás session adds a door on its own branch | it calls `RutinDoor.page` at its merge (theirs) |

No other place opens the page today: the onboarding's last step, the chat's proposal, Testadatok, Edzés, Mezociklus,
the diet settings and the Test page open the **builder** (row 28), unchanged. The bell has no Rutin item (only the
weekly menu, an Étel door); the account sheet has no Rutin row; the Szokások page has no link to the Rutin (its
„Rutin szerint" resets a reminder time) — the link runs Rutin → Szokások, and that tile opens `SzokasokDoor`.
The Ma card itself was rebuilt by A2 (`PMaRutinCard`); only its door changes.

## Parity list (28 / 28 megvan in the first cut)

| # | Today (`RutinPage`) | New (`PRutinPage`) |
|---|---|---|
| 1 | back in the page bar | round back „Vissza" + „Rutin" |
| 2 | season title | lead card title |
| 3 | date range | lead card line (`PRutinLines.dates`) |
| 4 | scene `cel` beside the ring | the lead `PCSceneCard`'s figure |
| 5 | week ring, „N. hét a M-ból" | `PCDial` + „hét / M", same spoken label + pace |
| 6 | „Trend X kg" under the ring **and** in the weight card | once, in the weight well (repeat cut, §5.1) |
| 7 | pace pill, five wordings (`RutinPage.pace`) | `PCStatusPill`, same words; plain words at the largest sizes |
| 8 | „Súlyod" card when the season has a pace: trend / „nincs mérés", last weigh-in line, planned course | read-only well, the course as `PCSpark` (no wiggle, no glow) |
| 9 | section title „A Rutinod" | spoken label of the shelf (text diet) |
| 10 | block: title / „Edzésblokk", „heti N nap + M sport", fill = week of weeks | shelf row, rose mark, `PCBar` |
| 11 | Étel: „edzésnapon … kcal · pihenőnapon … · … g fehérje" | shelf row, honey mark |
| 12 | Alvás: „7 ó 30 · lefekvés 22:45", fill = average / need | shelf row, violet mark, `PCBar` |
| 13 | Szokások tile (flag + store): two chains, done/total, streak; empty sentence; hint „Megnyitja a Szokások szobát" | raised tile, `PCDial` per chain, flame + days; opens `SzokasokDoor` |
| 14 | problem line | same, `PC.worseText` |
| 15 | „Rutin módosítása" → `hub.modifyLaunch` → today's builder | primary button, same call |
| 16 | „Rutin lezárása" / „Lezárom…", disabled while closing | secondary destructive button, same |
| 17 | close dialog: title, both buttons and hints, both messages | identical, word for word |
| 18 | close: `RutinClose.run`, dismiss, „A Rutin lezárult, de …" | identical code path |
| 19 | „Nincs futó Rutinod" | title on a `tervez` scene card |
| 20 | problem line on the empty page | same |
| 21 | „Építsük fel" → `hub.startLaunch` | primary button, same call |
| 22 | „Még fut egy edzésblokkod (…), ezért az Edzés mutatja a napjait." | well with the rose dumbbell |
| 23 | „Leállítom az edzésblokkot" / „Leállítom…" + its dialog | identical words and dialog |
| 24 | stop block: `plan.closeBlock`, its two error texts | identical code path |
| 25 | loading skeleton, „Töltöm a Rutinodat" | `PCBone`s, same spoken label |
| 26 | on open: overview, Súly snapshot, running block | identical |
| 27 | wizard cover | `RutinWizardCover`, untouched |
| 28 | Szokások destination | `SzokasokDoor.room` (the new Szokások page with the switch on) |

**Eltér (small, mine):** with no Rutin read and no net or a server fault, the old page said „Nincs futó Rutinod" and
offered to build one; the new page says the store's own error sentence (`evadErrorText`) with a round „Újra". When the
page shows a cached Rutin offline, a quiet „… órája" age line sits under the lead (`EvadStore.ageText`).

## Az én döntéseim

- **Hue: Ma's teal** (candidate: neutral by #274). The card lives on Ma, and Szokások chose the same (#282).
- One scene: `cel` on the lead card (today's picture); `tervez` on the empty page. No new picture, no money.
- The three parts are read-only, so they sit in one pressed-in well (the „read-only summary rows" pattern of row 11),
  each in its own area's colour on its mark: Edzés rose, Étel honey, Alvás violet. The Szokások tile is the only
  raised card besides the lead, because it opens a page.
- No new pattern.

## Kész, ha…

- [ ] Parity: 28 / 28 rows above *megvan*, stills or tests as evidence.
- [ ] Switch off: `RutinPage` and the old Ma unchanged; app tests pass.
- [ ] Entries: the four doors land on `PRutinPage` with the switch on, `RutinPage` with it off.
- [ ] Looks: light and dark, the largest text size, iPhone SE width, loading / empty / running block / offline /
      error, Reduce Motion.
- [ ] VoiceOver: every control labelled, the removed „A Rutinod" and the trend repeat carried by labels, figure hidden.
- [ ] Canon: one coloured card, teal, one scene, `PCSymbol` for every symbol, `IZLES.md` checked.
- [ ] Gates: `PRutinLinesTests` (pure builders, TDD), `xcodebuild test` for BoopKit and the app, `gen-codemap`,
      `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 27 `kész` + „Állás", `docs/features/boop-ios.md`, roadmap row + milestone, decision in
      `14-decisions.md` (next free number at merge time).
- [ ] Shipped: merged to main (`--no-ff`, detached `origin/main`), pushed, primary checkout fast-forwarded. **Phone
      install: the coordinator, on the owner's word** (not this session).

## Amire most adsz engedélyt

- Merge to main and push, without further questions.
- No picture money (0 USD; the running total stays as booked).
- No file another open issue owns; the weight page's Rutin door stays the Súly session's and meets `RutinDoor` there.

## Második kör (owner, 2026-12-21)

> „a hero oké, de minegyik más túlságosan egybefolyik és jelentkételennek tűnik … építsd át úgy hogy, tudjak nézni infot
> ha akarok részletesen beágyazott oldalon a részegységekről" (+ a reference of card-grid smart-home UI, own colours kept)

- The page keeps the lead card; the weight well and the one-shelf pillars are replaced by **„A Rutinod részei"**: four
  raised tiles two by two (one column at accessibility sizes) — Edzés · Étel · Alvás · Súly — each with its clay mark in
  its own hue, its main number, one line, and the last seven days' count as a bar (Súly: its course). A tap pushes the
  part's page (`PRutinPartPage`, `PRutinDetail.swift`). Szokások tile and the two actions stay.
- Every part page: the part's tinted lead card (its one coloured card) with the plan's numbers; „Az elmúlt 7 nap"
  (the overview's `adherence`, the same count as the tile, plus seven day marks read with `EvadClient.adherence` for
  the same seven days); the part's own sections; Atlas's insight that belongs to it (`PRutinPart.of(insight:)`).
  - Edzés: block title and its Rutin weeks, gym days / sport / block weeks, the week plan (gym and sport days), the
    sport slots, the Rutin's weeks strip (`evadSeasonWeeks`) with the lighter week and the end (`upcoming`).
  - Étel: edzésnapon kcal, pihenőnapon, edzés + sport napon (when any), fehérje; engedett ételek, receptek, NOVA.
  - Alvás: need, bedtime, average; base need, anchor, the average against the need.
  - Súly: trend, last weigh-in, target or band, pace per week; the course chart (measured, plan, target / band) with
    the pace pill; target, band, target date, change to the end, the pace verdict.
- **Parity moves (nothing lost):** the trend and the last weigh-in line move from the page to the Súly tile and page;
  the block / food / sleep lines move into the tiles and their pages. Everything shown is from the overview the page
  already reads (the old hidden Évad room showed the same fields); the only new read is the seven judged days.
- An insight with an unknown key stays on the Rutin page as an Atlas note.
- Round 3 (owner, 2026-12-21: „a 7. hét / 12 és karikában plusz a tempóban vagy pillanat három eltérő egység … legyen az,
  hogy 7. hét és alatta 12 db csík … már van ilyen design. nem kell több"): the hero's foot is „7. hét" over the Ma
  card's weeks road (`PRutinWeekRoad`, the drawing of `PMaRutinScene.weeks`); the dial and the pace pill go. The pace
  stays on the Súly page (its pill over the chart), so nothing is lost.

## Eredmény (2026-12-21)

- Owner OK: „Mehet így" (typed in this session, after round 3). Decision #293.
- Review (fresh, most capable model) fixes: part pages pushed with `.vkPage()` (swipe back, no system bar); training
  marks from gym and run sessions; the weight chart on dates; the pace pill and the word „trend" always shown; count
  and marks from one response; one-shot DEBUG push; Szokások chain label without a wrong case ending. Kept as stated:
  the error card instead of „Nincs futó Rutinod" when the server cannot be read.
- Gates: app tests 1 277 passed; BoopKit 2 197 with one known timing test (`LearningPauseTests`) failing under the
  parallel run and passing alone (no BoopKit change); `PRutinLinesTests` 11 passed.
