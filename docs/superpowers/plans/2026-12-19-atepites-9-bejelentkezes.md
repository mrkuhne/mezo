# Átépítés 9 — Bejelentkezés (`mezo-r36n9.421.22`)

> The daily check-in (Reggel · Délben · Délután) in Atlas · Porcelán behind the „Új kinézet" switch. Skill `/atepites`.
> Map row 10 (Esti zárás) is not part of this run. Branch `feat/atepites-9-bejelentkezes`.

## What the area is today

`ios/Boop/Ritmus/` holds 18 files (~4,300 lines) for two map rows. The split:

| Row | Files |
|---|---|
| **9 Bejelentkezés** (this run) | `CheckinView.swift` (the door), `CheckinDone.swift` (payoff), `Checkin/BoopMoodView.swift`, `Checkin/CheckinChartPager.swift`, `Checkin/CheckinInfoPager.swift`, `Checkin/CheckinSummaryModel.swift`; logic `CheckinFlow.swift` (shared by both faces, unchanged) |
| **10 Esti zárás** (not touched) | `EsteFlow.swift`, `EsteView.swift`, `ClosedDayCard.swift` |
| **Shared, not touched** | `RitmusEnvironment.swift` (ledger → outbox → flush), `RitmusRouter.swift`, `RitmusReminders.swift`, `RitmusPreview.swift`, `RefusedRow.swift`, `Checkin/CheckinQuestionScreen.swift` + `CheckinPalette.swift` + `CheckinFigure.swift` (the evening close asks its questions on the same screen) |

Changed since 2026-12-13: only the A1 merge (the character on the old screens behind the switch) and the credit counter
(`mezo-r36n9.458`). No prototype version exists; the pictures do (`ci-<question>-1/2/3`, `PCCheckinScene`).

## The door

Every entry builds `CheckinView(env:catchUp:onClose:)`; nothing else opens the check-in. So the switch sits **in
`CheckinView`**: switch on → `PCheckinFace` over the same `CheckinFlow` (same questions, same saving, same outbox);
switch off → today's screens, byte for byte in behaviour. The evening close (`EsteView`) is a different cover and is
not touched; `ShellView`, `PorcelanShell` and the Napló pages need no change.

## Entries (switch on)

| # | Entry | Path | Lands on |
|---|---|---|---|
| 1 | „+" panel → Check-in | `PCapturePanel` → `ShellView.handle(.cover(.checkin))` → `RitmusRouter.open` → `ShellView` cover → `CheckinView` | new |
| 2 | Notification „boop://checkin" | `ReminderPresenter` → `RitmusRouter.open(.checkin)` → same cover | new |
| 3 | Ma · Szakértők card „check-in" button | `PMaSzakertokRow` → `router.open(.checkin)` | new |
| 4 | Ma · Szakértők today sheet | same | new |
| 5 | Napló · a moment „now" row | `PNaploPage.openPick(.cover(.checkin))` | new |
| 6 | Napló · „+" new check-in (today) | same | new |
| 7 | Napló · catch-up of a missed moment | `PNaploPage` own cover → `CheckinView(catchUp:)` | new (catch-up label, „Ahogy akkor voltál.") |

The bell has no check-in door (its evening card belongs to row 10). The chat's `.checkin` card writes a check-in from
the chat (row 3a, done) and does not open this screen.

## Screens

| Screen | Type | States |
|---|---|---|
| Question | `PCheckinQuestion` | first / middle / last question, pain gate, pain details, craving chips, catch-up, overwrite notice, saving, save problem, large type (figure steps aside) |
| Payoff | `PCheckinDone` | waiting for Atlas's line, line, offline (calm line + pill), none; no summary extras; refused; four moments done (glow) |
| Chart pages | `PCheckinCharts` | a page per item, energy with the prediction, no dots yet |
| Detail of a check-in | `PCCheckInDetail` (kit) | pending on the phone, refused |
| Info | `PCheckinInfo` | worked out · learning · lighter training · capacity proposal; each drops out when empty |
| Sentence row | `PCVoiceRow` (kit) | idle, recording, transcribing, saved typed / spoken / waiting for the net, no microphone |

## Parity list (50)

Question: 1 close on the first question · 2 back from the second · 3 swipe back from the left edge · 4 the steps,
spoken „N. kérdés az M-ből" (article and suffix follow the number) · 5 „Most csak ennyi" from the second (not in a catch-up), off while saving · 6 the moment
and time / the catch-up label · 7 the item's name · 8 „Ahogy akkor voltál." · 9 the question (heading) · 10 the
overwrite notice · 11 the character by thirds, the drawn figure when no sex · 12 the answer 1–10: drag, tap, a click
each step, VoiceOver adjustable with „N a 10-ből" and the ends as hint · 13 the ends' words · 14 pain Nem / Igen ·
15 Kihagyom on the gate · 16 the region chips + „Hol fáj? Aztán: mennyire?" · 17 the craving kinds · 18 Kihagyom ·
19 Tovább / Kész · 20 off while saving · 21 the save problem line · 22 large type keeps everything on the page ·
23 Reduce Motion.
Payoff: 24 the four moments (the saved one fills in, all four glow, success haptic) · 25 „DÉLUTÁN · 16:02" · 26 close ·
27 the mood picture · 28 the mood's name · 29 why · 30 offline pill · 31 Atlas's line · 32 the chart pages, opening on
Energia · 33 name, trend, latest · 34 today's line, the week's average with „heti átlag", energy's prediction ·
35 a dot opens / closes its check-in, spoken with value and time · 36 the newest dot springs in · 37 the names, tap to
jump · 38 the detail (moment and time, „még a telefonon", answers with chips, the note, pulse, HRV, steps, sleep) ·
39 „Nem sikerült elküldeni" + Újra · 40 worked-out rows · 41 learning (bar, „N / M nap", „Még N nap…") · 42 lighter
training Marad / Kérem · 43 capacity proposal Hagyjuk / Jóváhagyom or Felírom · 44 the figures refresh when the brief
arrives · 45 the week's proposals load · 46 the sentence row (all phases, typed with send) · 47 its problem line ·
48 a recording is dropped when the page goes · 49 Kész · 50 the keyboard leaves on scroll.

## Az én döntéseim

- **Hue: Ma's teal for the whole check-in.** The 14 question colours and the dark moving ground go; the character
  picture says which question it is. Another area's figure keeps its own hue (Terhelés rose in „Amit most
  kiszámoltunk").
- **Ground:** the light porcelain ground, dark in dark mode (today's check-in is always dark).
- **The step page is composed from existing parts** (round button, the drawn step marker, the question big, the scene,
  the answer, a secondary and the primary button). The step marker overlaps the onboarding redesign's (row 30), which is
  drawn at the same time; the canon unifies them later.
- **Payoff:** the mood is the one coloured card (the scene card), Atlas's line in its pearl; the three info cards are no
  longer a swipe pager but readings stacked under the charts (wells), the proposal a raised tile with two quiet
  buttons, so *Kész* stays the one primary action. The chart pages stay a swipe carousel with the names on one tray.
- **No sex in the profile:** the payoff shows the morning object instead of today's animated sun face; the question
  keeps its drawn figure in teal.
- Visible „Boop" becomes „Atlas" („Atlas tanul rólad", Atlas's line).
- The sentence row's recording logic moved out of the old payoff into `CheckinNoteModel`, used by both faces (no
  behaviour change); `CheckinDone.monday` / `.dots` became static for the same reason.

## The one open question for him — answered

The answer control is the step page's only new piece; three ways were built (`-pCheckinAnswer dial|ruler|tiles`):
A the big dial (drag or tap, like today) — recommended; B the canon's ruler; C ten numbers. His pick stays, the other
two are removed before the merge.

**Owner, 2026-12-19, typed in the row-9 session: „A tárcsa, mehet"** — the dial, and the OK for the look and this
plan. The ruler and the ten numbers were removed.

## Kész, ha…

Evidence stills are in the coordinator's notes folder (`9-bejelentkezes/`, outside the repo).

- [x] Parity: 50 / 50 *megvan* — stills of every screen and state shown in the look round, the fresh-context review
      read all 50 rows against the code (the small gaps it found — the watch heading, the chip tick — are fixed).
- [x] Switch off: the old check-in unchanged — the full app suite (1 175 tests) green except the known flaky
      `EsteFlowTests` (green alone, `mezo-r36n9.501`); `CheckinDialTests`, `CheckinDoneModelTests`, `CheckinFlowTests`
      green after the review fixes; still `v-off-checkin`.
- [x] Entries: 1–6 go through the router's `.checkin` cover in `ShellView` (`CaptureSheet.doors` for the Porcelán
      „+" panel, `PMaLegacyCards`, `PNaploPage` now / new, the notification route), 7 and the old Napló catch-ups
      construct `CheckinView` directly — the switch sits inside it (call sites checked by grep and by the review).
- [x] Looks: light and dark, the largest accessibility size (Pro Max and SE), iPhone SE (3rd gen): fitted in this
      round (figure and dial give way below ~700 pt, „Most csak ennyi" no longer cut), offline (wrapping line), a
      catch-up; refused and save problem checked in code by the review (same lines as the old screens); Reduce Motion
      guards on every animation (review fix).
- [x] VoiceOver: every control labelled (review), the figure hidden, the dial adjustable with both ends in the hint,
      the steps spoken with the right suffix (`PCheckinTests`).
- [x] Canon: one coloured card (the mood), Ma's teal, one scene per screen, `PCSymbol` for symbols the set knows.
- [x] Gates: `xcodebuild test` for BoopKit (green except known timing tests, green alone, `mezo-r36n9.217`) and Boop;
      `gen-codemap`; `lint-docs`.
- [x] Books: `terkep.md` row 9 `kész`, `kanon.md` §10 (step page, answer dial), `kepek.md` unchanged (no new picture),
      `docs/features/boop-ios.md`, the roadmap milestone entry, decision #285.
- [ ] Shipped: merged to main, pushed, primary checkout fast-forwarded, the issue closed, the tracker backup committed.
      **The phone install is the coordinator's** (on the owner's word).

## Amire most adsz engedélyt

- Merge to main and push (local `--no-ff`), no server change, no data change.
- Picture budget: **0 USD** (every picture exists; spent so far 9.44 of 10).
- Files outside the new folders: `Ritmus/CheckinView.swift` (the switch), `Ritmus/CheckinDone.swift` (the sentence
  logic moved to `Ritmus/Checkin/CheckinNoteModel.swift`, no behaviour change), one new kit file
  `BoopDesign/Porcelan/PCRitmus.swift`. No existing kit file, no shell, no other area's file.
- No phone install in this run (the coordinator installs).
