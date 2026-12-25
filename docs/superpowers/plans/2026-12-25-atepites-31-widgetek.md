# Átépítés 31 — Widgetek és élő kijelző (Atlas · Porcelán)

> Issue `mezo-r36n9.421.77`, row 31 of `.claude/skills/atepites/terkep.md`. Owner decision #321 (2026-12-24, „widgetekre
> is indíts egyet kérlek”) reversed #320. Procedure: `.claude/skills/atepites/SKILL.md`. One look-and-plan OK, then to
> the end without questions. No server, API or data change.

## 1. What exists today (the map)

Four surfaces drawn by the widget extension (`ios/BoopWidgets/`), fed by the app:

| Surface | Family | Code | Fed by | Tap |
|---|---|---|---|---|
| Következő | `systemSmall` | `NextFace` | `WidgetSnapshot` in the shared Keychain (`WidgetSnapshotWriter`) | opens the app |
| Mai nap | `systemMedium` | `DayFace` | same | opens the app; each tick runs `WidgetReminderTickIntent` in the app |
| Atlas · Következő | `accessoryRectangular`, `accessoryInline` | `LockFace` | same | opens the app |
| Edzés élő kijelző | Lock Screen card, Dynamic Island (compact, minimal, expanded) | `WorkoutLiveActivity`, `WorkoutCard` | `WorkoutActivityController` (ActivityKit, local updates only) | `boop://workout` → `RitmusRouter.openWorkout` → the Edzés page's player (the Porcelán one with the switch on, row 18); buttons `AddRestIntent`, `SkipRestIntent`, `LogPlannedSetIntent` |

States: `WidgetDay.State` normal / stale (plan not today's, or signed out: the snapshot is deleted) / empty (+ tomorrow's
first reminder); the gallery sample; a locked phone (the item is readable after the first unlock). Workout card: set ·
rest · rest over (stale) · technique (with or without a running rest) · debrief.

**Three facts found before the look round**

1. **They work on the phone today.** The widgets and the card were built for the free Apple team (`mezo-r36n9.172`,
   installed and walked through 2026-11-27): the app and the extension share a Keychain group, no App Group. Only the
   check-in widget and answering from a notification wait for the paid team (`mezo-r36n9.19`); neither is part of this row.
2. **How a widget knows the switch.** The switch lives in the app's own settings, which the extension cannot read. The
   app copies it (and the profile's sex field, for the figure) into a second small Keychain item
   (`BoopShared/WidgetLook.swift`, `WidgetLookStore`) and reloads the widgets; the provider puts it into every timeline
   entry. The workout card gets it in its own state (`ContentState.porcelan`), because the Lock Screen's renderer may not
   read the Keychain. Nothing stored, unreadable or `nil` = the shipping faces.
3. **Pictures and colours without a project-file change.** `BoopDesign` (tokens, `PCRaised`, `PCPressed`, `PCSeatDisc`,
   Outfit) is already linked into the extension. The pictures live in the app's catalog, so the extension gets its own
   small catalog `ios/BoopWidgets/Assets.xcassets` (8 clay icons, 12 figures, downscaled to the size they are drawn,
   1.8 MB): the folder is a file-system synchronized group, so `ios/Boop.xcodeproj/**` is **not** edited.

## 2. The look

- **Következő**: one lead card in the hue of the next thing's area (meal honey, gym rose, bed violet, the day's own
  things and reminders Ma's teal, a supplement honey); the clay icon on its bevelled seat, „még …” in a pressed-in pill,
  the time large in Outfit, the name under it.
- **Mai nap**: the shared porcelain ground; left the next three things, each with its own clay icon in its own hue; right
  the reminders with round raised ticks (raised = tappable), a ticked one filled in the action colour. With no reminder
  today the character stands there in the scene of the next thing (`etkezik`, `suly`, `alvas`, `este`, `piheno`,
  `reggel`); without a known sex the thing's clay icon.
- **Zárolt képernyő**: the system draws it in one colour; the wordmark „ATLAS” in Outfit, the time in Outfit numbers.
- **Élő kijelző**: the porcelain ground (light, or deep ink in the dark); the clay dumbbell, the day's name, one rose bar
  with „7 / 16”; the exercise in Outfit; the target in a pressed-in rose pill; the clay clock, the countdown and its bar
  in rose; „+15 mp” a raised white capsule, the main button the one action colour. In the Dynamic Island (always black)
  the same card in the night palette, the dumbbell on the left, the countdown in rose on the right. No character
  (`kanon.md` §6: sets during a workout).
- A tinted or clear Home Screen: seats and raised parts are not drawn, pictures keep their shading without colour.

**My decisions** (he can correct them): the hue follows the thing, as the sky did; the figure only on the medium widget
and only when the right side is free; the supplement wears Étel's honey; a sport row wears Ma's teal and the sun icon,
because the snapshot does not say it is a sport (follow-up issue); the widgets' type does not grow with the text size
setting, exactly as today (fixed frames).

## 3. Parity list (54 rows: 45 in front, 0 behind a door, 9 proposed to drop)

**Következő (12)** — hue ground by the next thing · the time · the name · „még 1 ó 20 p” / „most” · stale with a next
reminder: the line under the name · stale without (signed out): the message · empty: „Mára nincs több teendő” ·
„holnap 7:30 · …” · tap opens the app · gallery name, description and sample · one VoiceOver element · **drop:** the
„KÖVETKEZŐ” label (the icon and the layout say it; spoken as „Következő: …”).

**Mai nap (14)** — the next three rows (time, name) · stale message · empty message · tomorrow line · divider ·
three reminders at most, open ones first, in clock order · tick = done, tick on a done one = open again · a supplement's
tick logs the intake · done state shown · no reminders = no right column · tap elsewhere opens the app · label, value
and hint on every tick · **drop:** the „MA” label · the „EMLÉKEZTETŐK” label (both spoken) · the strike-through on a done
reminder (the filled tick and the quieter name say it).

**Zárolt képernyő (7)** — time and name · the reminder line „· még nincs kész” · stale / empty message · the one-line
form (time and name / „Atlas” / empty) · the system's own ground · tap opens the app · header: „ATLAS” · **drop:** the
word „KÖVETKEZŐ” in the header (spoken as „Atlas, következő”).

**Élő kijelző (21)** — ground · the day's name · the exercise · the four sublines · the target „80 kg × 8” / „8 ism.” ·
the countdown · the shrinking bar · „Lejárt a pihenő” · „+15 mp” · „Tovább” (rest, technique) · „Kész · 80 kg × 8” · tap
goes back to the running workout · island left · island right (countdown / „3/4”) · island minimal · island opened ·
keyline · every VoiceOver label (header, target, rest, buttons) · **drop:** the words „EDZÉS ·” and „SOROZAT” (the
dumbbell and the bar; spoken) · the „cél” label under the target (spoken) · the „PIHENŐ” label (the clock; spoken).

Not invented: no new text, number or control. New pictures only (icons, the figure).

## 4. Steps

1. First cut behind the switch — **done** (`6ea6c907c7` and follow-ups): `BoopShared/WidgetLook.swift`,
   `ios/BoopLive/{WidgetCopy.swift,Porcelan/**}`, `ios/BoopWidgets/{DayWidgets,WorkoutLiveActivity}.swift` pick the face,
   `ios/Boop/Porcelan/Widgetek/**`, two lines in `RootView.swift`, one in `WorkoutActivityController.swift`.
2. Tests: `PWKind` mapping, the card's copy and buttons (`WorkoutActivityAttributes.ContentState`), a state without
   the flag decodes to the shipping card, `WidgetLook` round trip and default; `WorkoutLiveActivityTests` untouched.
3. The old Lock Screen header „BOOP · KÖVETKEZŐ” → „ATLAS · KÖVETKEZŐ” (#315: the phone says Atlas; one word).
4. Verification round (§5), fresh-context review on the most capable model with this list and the diff, fixes.
5. Books: `terkep.md` row 31 + Állás, `kanon.md` §10, `kepek.md`, `docs/IZLES.md` if he rejects something,
   `docs/features/boop-ios.md`, roadmap + milestone, `14-decisions.md`, `ios/README.md` flag table, CODEMAP.
6. Local `--no-ff` merge from a detached `origin/main`, push, primary checkout fast-forward, tracker backup, issue closed.

## 5. Kész, ha…

- [x] Parity: each of the 54 rows has a still or a test; the 9 drops are the owner's (#323). The fresh-context review
      went through the list row by row and found no hole.
- [x] Switch off: the shipping faces draw. Seen on the simulator's real Home Screen (flip off → the old widgets, flip
      on → the new ones); app tests pass.
- [x] Exits: the same intents and the same `boop://workout` URL as the shipping faces (review, code). *Not tapped on
      the real Home Screen* (the sample day was empty at the time of the check); the intents and the router are untouched.
- [x] Looks: light and dark, every family and state of §1 in the gallery (also at 338 × 158 and 148 pt); the real Home
      Screen in both, the real Lock Screen card and island. *Tinted Home Screen: code only* (seats, pills and raised
      ticks are full-colour only, pictures desaturated), not seen on a device.
- [x] VoiceOver: labels as in §3 (code and review); pictures hidden. The Lock Screen does not expose its tree to the
      simulator tool, so nothing was read back there.
- [x] Canon: one hue per thing, existing clay icons, half relief via the kit's parts; `elso-valtozat.md` §3.
- [x] Gates: `xcodebuild test` BoopKit (2283 tests) and app (1517 tests), one full round: four timing tests failed
      under load (`LearningPauseTests`, the Sport store's cache test, `EtelHetLoadTests`; none touched here) and passed
      alone; the touched suites re-run green after the review fixes. `gen-codemap`; `lint-docs` 0 errors.
- [x] Books (step 5). No Notion, no `docs/boop-handbook/`.
- [x] Shipped: merged, pushed. **Phone install: the coordinator, on the owner's word.**

### Deviations from the plan (decided by the session)

- Review fixes after the OK: an unknown figure keeps the stored one and sign-out forgets it (one line in
  `ReminderHub.deactivate`, a third small edit outside the widget folders); the medium widget's reminder column is
  narrower (126 pt) and its seats 28 pt so plan names fit a 390 pt phone; the small widget's stale-with-reminder state
  uses a smaller seat and time; the workout card is about 8 pt lower (it measured over the Lock Screen's 160 pt);
  where the system removes the ground (StandBy) the faces use their dark colours; the progress track is visible on
  the dark ground.
- Not done: a flip of the switch reaches a *running* workout card only with its next update (next set, rest or
  button). Re-sending at once would need a new entry point on the Edzés store, outside this run's files.
- Follow-up: the sport row's own mark (`mezo-r36n9.421` child issue).

## 6. Amire most adsz engedélyt

- Merge to main and push (app only; nothing is deployed).
- **No picture budget: 0 USD.** Only existing pictures are used (copies in the widget's own catalog).
- Files another issue owns: none. Two small edits outside the widget folders: `ios/Boop/RootView.swift` (two lines) and
  `ios/Boop/Edzes/WorkoutActivityController.swift` (one line).
- The nine proposed drops of §3 and the one-word fix of step 3 (visible with the switch off too).
- Phone install by the coordinator session; after it the widgets may need to be re-added once on the Home Screen if iOS
  keeps the old drawing.

## 7. Not checkable before the phone

- How the Lock Screen draws the card's light ground on his wallpaper and with the always-on display (Apple gives the
  card's renderer no reliable light/dark; the card reads in both).
- The real Home Screen and Lock Screen in the simulator need the owner's permission for this session's device
  („Atlas · Widgetek”); until then the stills come from the app's debug page, which draws the very same views.
