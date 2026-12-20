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

| Screen | Type | States |
|---|---|---|
| Evening questions | `PCheckinQuestion` (row 9) over `flow.run` | first / middle / last, pain gate + regions, craving chips, „Most csak ennyi", catch-up label |
| The four steps | `PEstePage` (steps) | nothing answered, partly, all; no goal; no Atlas goals; recording / transcribing / saved; mic problem; save problem; catch-up; re-opened |
| The closed day | `PEstePage` (summary) | waiting for Atlas, Atlas's sentence, offline, refused + Újra, recording waiting / failed + Újra, no bedtime |

## Parity list (57)

Questions: 1 close on the first · 2 back · 3 swipe back · 4 the steps (spoken) · 5 „Most csak ennyi" · 6 „ESTE · 21:32" /
„PÓTLÁS · ESTE" · 7 the item's name · 8 the question · 9 the character acting it out · 10 the dial (drag, tap, click,
VoiceOver adjustable) · 11 the ends' words · 12 pain Nem / Igen · 13 Kihagyom on the gate · 14 regions + „Hol fáj?
Aztán: mennyire?" · 15 craving kinds · 16 Kihagyom · 17 Tovább / Kész · 18 Reduce Motion.
Steps: 19 close („Bezárom") · 20 the clock · 21 „ESTI ZÁRÁS · EGY PERC" / „PÓTLÁS · <nap>" · 22 „Zárjuk le a napot" ·
23 the evening scene · 24 four numbered ticks (now also spoken) · 25 „Energia N · a kérdések megvannak" · 26 Módosítom →
back to the questions · 27 the goal's text · 28 Sikerült / Részben / Nem (selected, haptic) · 29 „Ma nem tűztél ki célt." ·
30 „Atlas céljai · maguktól" (was „Boop") · 31 each goal: tick, title, result, „még előtted" · 32 „Milyen volt a napod
összességében?" · 33 the balance figure → see decisions · 34 the dial, not chosen until touched (spoken „még nincs
megadva"), ends · 35 „Húzd vagy koppints a tárcsán." · 36 „ha van kedved" · 37 the sentence row (idle, recording,
transcribing, saved typed / heard, no microphone) · 38 its problem line · 39 *Lezárom a napot* only with a balance ·
40 „A napot a nap mérlege zárja le, a többi elhagyható." · 41 „Nem sikerült elmenteni a telefonra…" · 42 a kept
recording is thrown away on leave · 43 the keyboard leaves on scroll.
Closed: 44 „LEZÁRVA · 21:33" · 45 „Jó éjszakát" · 46 offline · 47 the sleeper · 48 Atlas's sentence (waiting, his
line, offline, refused) · 49 mérleg / cél / energia / Atlas céljai n / m · 50 the evening's line · 51 „Hangfelvétel ·
szöveggé alakítom, amint lesz net" · 52 „… nem sikerült leírni" + Újra · 53 „A zárás · nem sikerült elküldeni" + Újra ·
54 „22:00-kor szólok a lefekvés miatt" · 55 Kész · 56 Módosítom (clears the sentence row, re-opens) · 57 the day
refreshes on open, Atlas's goals follow a late brief, Atlas's sentence follows delivery.

## Az én döntéseim

- **Hue: Ma's teal**, like the check-in (the close is the day's last check-in; its doors sit on Ma and in the
  notifications). The old screen's sleep violet stays only on the bedtime row's bell (Alvás wears violet on its mark).
- **One scene: on the lead card** — the evening tea while closing, the sleeper once closed (the object when the
  profile has no sex). The balance step's second, smaller figure goes (one scene per screen); the dial carries the
  value.
- **The steps are flat on the table**, each with a tick that fills in teal; only the controls are raised (the outcomes,
  the dial on its plinth, the sentence row, the pencil). Step 1's „Módosítom" became a round pencil.
- **The closed day reuses row 11's rows** (same icons, values and order as the Napló's past day), in teal, with the
  old Újra rows added; no „A mai napod" title (kanon §10).
- **Text diet:** „ha van kedved" is said once (in the sentence row); offline, the pill on the card goes because
  Atlas's note under it says the same; both stay spoken.
- Visible „Boop" → „Atlas" („Atlas céljai", Atlas's note).
- No new pattern: everything is composed from the kit and rows 9 and 11. No new picture.

## Kész, ha…

- [ ] Parity: 57 / 57 *megvan* (stills + the fresh-context review against the code).
- [ ] Switch off: the old close unchanged — Boop suite green (`EsteFlowTests` alone if it flakes, `mezo-r36n9.501`).
- [ ] Entries 1–6 land on the new face (all build `EsteView`; checked by grep and in the simulator from the router).
- [ ] Looks: light and dark, the largest accessibility size, iPhone SE, offline, refused, save problem, catch-up,
      re-opened, Reduce Motion.
- [ ] VoiceOver: every control labelled, the ticks spoken, the figure hidden, the dial's unset state spoken.
- [ ] Canon: one coloured card, Ma's teal, one scene, `PCSymbol` for the symbols the set knows.
- [ ] Gates: `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs`.
- [ ] Books: `terkep.md` row 10 `kész`, `docs/features/boop-ios.md`, the roadmap entry, a decision in `14-decisions.md`
      (kanon §10 unchanged: no new pattern; `kepek.md` unchanged).
- [ ] Shipped: merged to main, pushed, primary checkout fast-forwarded, issue closed, tracker backup committed.
      **The phone install is the coordinator's** (on the owner's word).

## Amire most adsz engedélyt

- Merge to main and push (local `--no-ff`); no server, API or data change.
- Picture budget: **0 USD** (every picture exists).
- Files outside the new ones: `Ritmus/EsteView.swift` (the switch only), `Porcelan/Ritmus/PCheckinAnswer.swift` (the dial
  can show „not chosen yet", additive). No kit file, no shell, no other area's file.
- No phone install in this run (the coordinator installs).
