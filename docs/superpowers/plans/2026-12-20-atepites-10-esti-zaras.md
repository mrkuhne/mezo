# Átépítés 10 — Esti zárás (`mezo-r36n9.421.33`)

> The evening close in Atlas · Porcelán behind the „Új kinézet" switch. Skill `/atepites`. Branch
> `claude/atepites-10-esti-zaras-21f011`. Builds on row 9 (the check-in's step page and dial) and row 11 (the Napló's
> closed-evening rows).

## What the area is today

`ios/Boop/Ritmus/`: `EsteFlow.swift` (392 lines, the logic: the evening questions, goal, balance, *Mesélj*, the close
through the outbox, re-open, retries), `EsteView.swift` (326, the screens and the recording), `ClosedDayCard.swift`
(48, „A mai napod"; also used by the old, hidden Napló days list). The evening questions are shown on the old
check-in's `CheckinQuestionScreen`. Since 2026-12-13 only the A1 merge touched them (the character behind the switch).
No prototype version exists; the pictures do (`este`, `alvas`, the check-in scenes).

## The door

Every entry builds `EsteView(env:brief:date:onClose:)`; nothing else opens the evening close. So the switch sits
**in `EsteView`**, as row 9's sits in `CheckinView`: switch on → `PEsteFace` over the same `EsteFlow`, with the
recording logic, the refreshes and the leave-cleanup staying in `EsteView` (passed in, not copied); switch off →
today's screens, byte for byte in behaviour. `EsteFlow`, `ClosedDayCard`, `ShellView`, `PorcelanShell`, the Ma and
Napló pages are not changed.

## Entries (switch on)

| # | Entry | Path | Lands on |
|---|---|---|---|
| 1 | Ma · first steps „zárás" | `PMaPage.openFirstStep` → `RitmusRouter.open(.este)` → `ShellView` cover → `EsteView` | new |
| 2 | Old Ma evening card and path row (switch off only shows them; same door) | `MaPhases` / `ritmusTap` → router | new |
| 3 | Bedtime / evening reminder notification `boop://este` | `ReminderPresenter` → `RitmusRouter(route:)` → same cover | new |
| 4 | Bell · „Nyitva az esti bejelentkezés" | opens the Napló page (today, unchanged); its evening row → #5 | new (two taps, as today) |
| 5 | Napló · the evening moment's „now" row | `PNaploPage.openPick(.cover(.este))` → router | new |
| 6 | Napló · a past evening's catch-up | `PNaploPage` own cover → `EsteView(date:)` | new („PÓTLÁS · TEGNAP") |
| 7 | Napló · a past closed day's summary | row 11's `PNaploEveningSummary` (stays; the evening reuses its rows) | — |

## Screens

Owner, 2026-12-21, after the first cut (one page with four numbered steps): „nem kell a 4 egység címe, hanem ez legyen
négy külön full screen oldal, kicsit mint a wizard vagy az onboarding" — the evening check-in, the day's goal, the
rating 1–5 with *Mesélj* under it, a full-screen summary; Atlas's own goals only on the summary. The wizard's page is
the face's own view state; every answer goes into `EsteFlow` as before.

| Screen | Type | States |
|---|---|---|
| Evening questions | `PCheckinQuestion` (row 9) over `flow.run` | first / middle / last, pain gate + regions, craving chips, „Most csak ennyi", catch-up label |
| The day's goal | `PEsteGoalPage` (only when Ma has a goal) | nothing picked, picked; catch-up; re-opened |
| Rating + Mesélj | `PEsteRatePage` | not rated, rated; recording / transcribing / saved; mic problem; save problem; catch-up; re-opened |
| The closed day | `PEsteSummary` | waiting for Atlas, Atlas's sentence, offline, refused + Újra, recording waiting / failed + Újra, no Atlas goals, no bedtime |

## Parity list (57, wizard version)

Questions: 1 close on the first · 2 back · 3 swipe back · 4 the steps (spoken) · 5 „Most csak ennyi" · 6 „ESTE · 21:32" /
„PÓTLÁS · ESTE" · 7 the item's name · 8 the question · 9 the character acting it out · 10 the dial (drag, tap, click,
VoiceOver adjustable) · 11 the ends' words · 12 pain Nem / Igen · 13 Kihagyom on the gate · 14 regions + „Hol fáj?
Aztán: mennyire?" · 15 craving kinds · 16 Kihagyom · 17 Tovább / Kész · 18 Reduce Motion.
Wizard: 19 back (to the questions / the goal page) and the left-edge swipe · 20 close („Bezárom") on every page ·
21 the wizard's steps (spoken „1. lépés a 2-ből") · 22 „A NAP CÉLJA" / „A NAP MÉRLEGE", „PÓTLÁS · <nap> · …" on a past day ·
23 one figure per page (the target for the goal, the day's own check-in scene for the rating, following it) ·
24 the goal's text as the page title · 25 „Sikerült ma?" · 26 Sikerült / Részben / Nem (selected, haptic) · 27 *Tovább*
(the goal is optional) · 28 no goal → the goal page is skipped (was „Ma nem tűztél ki célt.") · 29 „Értékeld a napot" ·
30 1–5 keys, chosen filled in teal, each spoken („4 az 5-ből") · 31 „Nagyon rossz" / „Nagyon jó" · 32 the stored balance
stays 1–10 (rating × 2; an old 7 shows as 4) — see decisions · 33 „Mesélj a napodról", „ha van kedved" once · 34 the
sentence row (idle, recording, transcribing, saved typed / heard, no microphone) · 35 its problem line · 36 *Lezárom a
napot* only with a rating (hint „Előbb értékeld a napot.") · 37 „Nem sikerült elmenteni a telefonra…" · 38 a kept
recording is thrown away on leave · 39 the keyboard leaves on scroll · 40 Reduce Motion: pages change without motion ·
41 „Atlas céljai · maguktól" moved to the summary (was „Boop") · 42 each Atlas goal: tick, title, result, „még előtted" ·
43 dropped on purpose (owner): the four step titles and ticks, „Energia N · a kérdések megvannak", the pencil, the
footnote „A napot a nap mérlege zárja le…", „Húzd vagy koppints a tárcsán.", the dial.
Closed: 44 „LEZÁRVA · 21:33" · 45 „Jó éjszakát" · 46 offline · 47 the sleeper · 48 Atlas's sentence (waiting, his
line, offline, refused) · 49 mérleg (now „4 / 5”) / cél / energia; the „Atlas céljai n / m” count gives way to the list (41–42) · 50 the evening's line · 51 „Hangfelvétel ·
szöveggé alakítom, amint lesz net" · 52 „… nem sikerült leírni" + Újra · 53 „A zárás · nem sikerült elküldeni" + Újra ·
54 „22:00-kor szólok a lefekvés miatt" · 55 Kész · 56 Módosítom (clears the sentence row, re-opens) · 57 the day
refreshes on open, Atlas's goals follow a late brief, Atlas's sentence follows delivery.

## Az én döntéseim

- **Hue: Ma's teal**, like the check-in (the close is the day's last check-in; its doors sit on Ma and in the
  notifications). The old screen's sleep violet stays only on the bedtime row's bell.
- **The wizard wears the check-in's page** (row 9): the same top row (back · steps · close), overline + big title, one
  figure, the answer, the button pinned at the bottom — so questions → goal → rating read as one run.
- **Pictures, all existing:** the goal page shows the target scene (`cel`), the rating page the day's check-in scene
  that follows the rating (low / middle / high), the summary keeps the sleeper on its one coloured card.
- **Rating 1–5 on top of the stored 1–10** (the owner asked for 1–5; the close, the Napló, Atlas and the trends read
  1–10): a rating is stored as ×2, so the close's old 1–5 field gets exactly the rating back; an old 7 shows as 4.
  The old look keeps its 1–10 dial. Asked in the look round together with the wizard.
- **No goal → no goal page** (one page fewer instead of a page that says „Ma nem tűztél ki célt.").
- **The summary** reuses row 11's rows, the balance shown as „4 / 5", Atlas's goals listed one by one (their count row
  goes), Atlas's sentence, the bedtime line, Módosítom / Kész. No „A mai napod" title (kanon §10).
- **Text diet:** „ha van kedved" is said once; offline, the pill on the card goes because Atlas's note says the same.
- Visible „Boop" → „Atlas". **New pattern:** the full-screen wizard page after the check-in (kanon §10 at the end).
## Kész, ha…

- [x] Parity: 57 / 57 *megvan* (stills + the fresh-context review against the code).
- [x] Switch off: the old close unchanged — Boop suite green (`EsteFlowTests` alone if it flakes, `mezo-r36n9.501`).
- [x] Entries 1–6 land on the new face (all build `EsteView`; checked by grep and in the simulator from the router).
- [x] Looks: light and dark, the largest accessibility size, iPhone SE, offline, refused, save problem, catch-up,
      re-opened, Reduce Motion.
- [x] VoiceOver: every control labelled, the wizard's steps and the rating keys spoken, the figure hidden.
- [x] Canon: one coloured card, Ma's teal, one scene, `PCSymbol` for the symbols the set knows.
- [x] Gates: `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs`.
- [x] Books: `terkep.md` row 10 `kész`, `docs/features/boop-ios.md`, the roadmap entry, a decision in `14-decisions.md`
      (kanon §10: the wizard page; `kepek.md`: `cel` and the day scenes on the evening).
- [x] Shipped: merged to main, pushed, primary checkout fast-forwarded, issue closed, tracker backup committed.
      **The phone install is the coordinator's** (on the owner's word) — not ticked here.

## Amire most adsz engedélyt

- Merge to main and push (local `--no-ff`); no server, API or data change.
- Picture budget: **0 USD** (every picture exists).
- Files outside the new ones: `Ritmus/EsteView.swift` (the switch only). No kit file, no shell, no other area's file
  (row 9's dial is no longer touched).
- No phone install in this run (the coordinator installs).

## Eredmény (2026-12-21)

- Owner OK: „Mehet” (to the wizard with 1–5 stored ×2). Review (fresh context): nothing serious; fixed — the Porcelán
  Napló's past day shows „n / 5” too, Reduce Motion on the questions → wizard change, the dead offline pill and catch-up
  overline removed; at the largest sizes the goal title shrinks instead of breaking a word.
- Gates: Boop 1274 tests — only `EsteFlowTests.heardOnThePhoneIsSentAsText` failed, the known flake (`mezo-r36n9.501`),
  3 / 3 green alone; touched suites (PEste, PNaploEvening, EsteFlow) green. BoopKit 2197 — only the known timing tests
  (LearningPause, SportStore, MorningClient; `mezo-r36n9.217`), green alone; no kit file changed.
- Stills: light, dark, iPhone SE, the largest accessibility size, offline summary, switch off (old face).
- Not walked in the simulator: the refused-close and save-problem states and Módosítom (traced in the review).
