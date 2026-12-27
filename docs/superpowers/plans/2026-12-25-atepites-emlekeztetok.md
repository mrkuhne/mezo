# Átépítés — Emlékeztetők visszahozása

> bd `mezo-r36n9.421.78` · map row 32 (new: the area was hidden, so it had none) · branch
> `claude/atlas-emlekeztetok-vissza-47b4ee` · behind `PorcelanLook.on` (default off).
> Owner, 2026-12-25: „az emlékeztetőket vissza kéne tenni kérlek, arra kell egy session".
> No server, API or data change. No new picture, no picture spend.

## 1. Why it was hidden, and what un-hiding does

The redesign of 2026-12-07 (spec `2026-12-07-boop-vilagos-ujrahuzas-design.md` §5.1, §8; `mezo-r36n9.288.3`, commit
`32fa79f33b`) cut the app down to its core pages. The owner's word for the rest: „Rejtsük el őket, a kódot ne
töröljük". Emlékeztetők went with Pénz, Levél, Évad, Energia, the Forma room and the capacity pages. Nothing in the
log says he disliked the area; it was not part of the core that redesign rebuilt.

One guard hides it: `HiddenAreas.hidden` (`ios/Boop/Shell/HiddenAreas.swift`). Removing `.emlekeztetok` from it:

| Reader of the guard | While hidden | After |
|---|---|---|
| `ReminderHub.Parts.hidden` → `ReminderScheduler.run` | **arms nothing and clears what the family armed**: saved reminders did not ring since 2026-12-07 | arms alarms 7 days and notifications 3 days ahead again, at the next launch |
| `ShellView` cover / sheet / `onChange(router.reminders)` | a request is dropped | the page and the new-reminder sheet open |
| `HiddenAreas.isHidden(CapturePick.reminder)` | no „Emlékeztető" door in the „+" panel (both panels read `CaptureSheet.doors`) | the door is back in both panels |
| `HiddenAreas.widgetReminders` | the widgets get an empty list | the „Mai nap" widget's tick rows and the „Következő" line get today's reminders (widget code untouched) |
| `BedtimeReminder.handleTap` | a tap on a late reminder notification opens nothing | opens the page |
| `SupplementGroups.swift:60` (`GroupReminderRow`) | no reminder row per supplement group | the row is back, but its host sheet (`SupplementEditSheet`) has had no door in either look since 2026-12-07 (map row 16) |

**What was never hidden:** the store (`reminders.json` in the user's folder, per account) was loaded at every launch;
Atlas's own nudges (three check-ins, the day's close, bedtime) read their settings from it and kept ringing; the
workout's rest-end signal, the habit chains' reminders and the install-expiry notice are their own families.

**Saved reminders:** they are still in the file, untouched (`ReminderStore` prunes only ticks of past days). After
the change they arm at the first launch without a prompt if the permissions were already given; a one-off whose day
has passed is not shown and never rings. A permission is asked only after he changes a reminder
(`shouldAskPermission`).

## 2. The area as it is today (code on main, 2026-12-25)

`ios/Boop/Emlekeztetok/` (14 files, ~1,950 lines) and `ios/BoopKit/Sources/BoopCore/Reminders/` (4 files). Tests:
`ReminderPresentationTests`, `ReminderSchedulerTests`, `ReminderActionsTests`, `RitmusRemindersTests`,
`BedtimeReminderTests`, and the Core tests of the planner and the store.

### Entries

| # | Entry | Today | With the switch on, after this run |
|---|---|---|---|
| E1 | „+" panel → „Emlékeztető" (`CapturePick.reminder` → `router.openReminders()`) | hidden | `PCapturePanel` door (clay bell) → the new page |
| E2 | A reminder notification's tap, a snooze's tap, the install-expiry notice (`boop://emlekeztetok` → `handleTap`) | dropped | the new page |
| E3 | Ma: today's fold (`MaReminders` in the old day wall `MaBelow`) | unreachable since 2026-12-07 in both looks: the new Ma pages never got it | a card on `PMaPage`, only when something rings today; the card and its „Mind" open the page |
| E4 | The supplement group's reminder row (`GroupReminderRow`) | host sheet has no door | not rebuilt (no door to it; a linked reminder that exists is shown and edited on the page) |
| E5 | The alarm's buttons (`ReminderDoneIntent`, `ReminderSilenceIntent`) | nothing armed | unchanged code, alive again |
| E6 | The notification's actions „Kész", „10 perc múlva" (category `boop.rem`) | nothing armed | unchanged code, alive again |
| E7 | Widgets: „Mai nap" tick (`WidgetReminderTickIntent` → `ReminderActions.widgetTick`), „Következő" line | empty list | fed again; widget files belong to `mezo-r36n9.421.77` |
| E8 | `router.openNewReminder()` (`.new` → the edit sheet alone) | DEBUG only (`-previewOpen reminderNew`) | the new sheet |

### Screens

| Screen | Old type (stays, switch off) | New face (switch on) | States |
|---|---|---|---|
| The page | `EmlekeztetokPage` | `PEmlekeztetokPage` | signed out (no store) · empty · loaded · a row's arming: armed / alarm fell back to notification / notifications denied / failed · today's overflow · removed-notice |
| Edit sheet | `ReminderEditSheet` | `PReminderEditSheet` | new · existing · linked to a supplement group · delete confirm · cannot save |
| Ma fold | `MaReminders` (dead host) | `PMaEmlekeztetokCard` | hidden when nothing rings today · open and ticked rows |
| Atlas's own nudges (new door) | the page's last section | `PAtlasEmlekeztetoiPage` (sheet) | each off / on |
| „Tudnivalók" (new door) | the page's footer lines | `PEmlekeztetoInfoSheet` | with / without an install expiry and a horizon |

### Parity list

Place: **E** elöl · **A** ajtó mögött · **X** elhagynám (shown text only; the owner decides at the look OK).

| # | Row (old screen) | Place | New home |
|---|---|---|---|
| 1 | Back / close | E | round back in the head |
| 2 | Title „Emlékeztetők" | E | the page lead |
| 3 | Subtitle „Amire szólok" | X | repeats the title |
| 4 | Sentence „Ma 3 emlékeztető, ebből 1 ébresztő." / „Mára nincs emlékeztetőd." | E | the lead card: the next one's time and name, one bead per reminder of today; the sentence is its VoiceOver label; the empty-day sentence stays as text |
| 5 | „Új emlékeztető" | E | round „+" in the head |
| 6 | Removed-notice (once, cleared on close) | E | `PCAtlasNote`, only when there is one |
| 7 | Empty state | E | the lead card says how to make the first one |
| 8 | Ma: tick (done / undo; a linked one logs the intake) | E | round tick, as on Szokások |
| 9 | Ma: time, title | E | row |
| 10 | Ma: second line („kiegészítők", „egyszeri", the days) | X | the page's other trays say it; kept for VoiceOver |
| 11 | Strength mark ÉBRESZTŐ / ÉRTESÍTÉS | E | an icon on the row: clay clock = ébresztő, clay bell = értesítés (spoken) |
| 12 | Done row struck through and dim | E | same |
| 13 | Arm line + „Beállítások" (fell back / denied / failed) | E | under the row, only when wrong |
| 14 | Row tap opens the editor | E | same |
| 15 | Ismétlődő: time, title, days („minden nap", „H K Sz Cs P") | E | tray „Ismétlődő" |
| 16 | „· a kiegészítőknél szerkeszted" | A | said in the editor of a linked reminder (it already is) |
| 17 | On / off switch, dim when off | E | same |
| 18 | Egyszeri: time, title, date („dec. 2., kedd" / „ma") | E | tray „Egyszeri" |
| 19 | Section heads Ma · Ismétlődő · Egyszeri | E | three groups: heads stay (`kanon.md` §5.5) |
| 20 | Atlas's nudges: three check-in rows (name, time, switch) | A | door „Atlas emlékeztetői" → its sheet |
| 21 | The rows' subtitle „check-in" | X | the name says it („Reggeli kitöltés") |
| 22 | „Zárjuk le a napot": switch, minutes before bedtime (15–180, by 5) | A | same sheet |
| 23 | „Lefekvés": switch, minutes before the target (5–120, by 5) | A | same sheet |
| 24 | Footer „Az ébresztők néma módban és fókuszban is szólnak." | A | „Tudnivalók" door at the foot of the page (the editor's strength choice says it too) |
| 25 | Footer: the install expires on … | A | „Tudnivalók" door at the foot of the page, only while there is an expiry |
| 26 | Footer „Előre beállítva: …-ig" | A | „Tudnivalók" door at the foot of the page |
| 27 | Overflow warning (today's notifications do not all fit) | E | a line under today's tray, only when it happens |
| 28 | A supplement-linked reminder wears Étel's colour | E | honey on its mark only (`kanon.md` §2.4) |
| 29 | Editor: title „Új emlékeztető" / „Emlékeztető", close | E | `PCSheetPage` head |
| 30 | Editor: name field („pl. Esti magnézium"); linked: the group's name, read-only, „A kiegészítőknél szerkeszted" | E | `PCFieldTray` / a well |
| 31 | Editor: time wheel | E | the wheel in a well |
| 32 | Editor: Egyszer · Minden nap · Ezeken a napokon (not for a linked one) and their rules | E | three chips |
| 33 | Editor: the day of a one-off (from today) | E | compact date picker |
| 34 | Editor: seven day keys (a tap on „Minden nap" turns it into days) | E | seven round keys |
| 35 | Editor: strength, two choices with what each does | E | two choice rows (`kanon.md` §10 „Choice of two or three as rows") |
| 36 | Editor: note („nem kötelező") | E | second row of the field tray |
| 37 | Editor: „Mentem", off until it can be saved | E | the foot's filled round button, with the reason beside it |
| 38 | Editor: „Törlöm" + confirm („Törlöd ezt az emlékeztetőt?") | E | round trash in the foot, same dialog |
| 39 | Editor: section labels (MIRE SZÓLJAK? MIKOR? ISMÉTLÉS MILYEN ERŐSEN? MEGJEGYZÉS) | X (3 of 5) | field labels stay („Mire szóljak?", „Megjegyzés"); „Mikor?", „Ismétlés", „Milyen erősen?" are given away by the control and stay spoken |
| 40 | Ma fold: only when something rings today | E | same rule |
| 41 | Ma fold: head „Emlékeztetők" + „x / y kész" | E | head; the count is drawn as beads and spoken |
| 42 | Ma fold: rows with tick; a row opens the page | E | same |
| 43 | Ma fold: „Mind" | E | the card's head opens the page |
| 44 | Signed out: „Az emlékeztetőid bejelentkezés után itt vannak." | E | same line |

44 rows: 33 elöl, 7 ajtó mögött, 4 elhagyásra javasolva (3, 10, 21, 39). No control, input, route or state is dropped.

Changed since 2026-12-13: only the visible name („Atlas" in `InstallExpiry`), no behaviour. No prototype version exists.

## 3. Az én döntéseim (he can correct each)

- **Colour: Ma's teal.** The area has no main page of its own; its door for the day is on Ma, and its siblings in
  the daily rhythm (Szokások, Bejelentkezés, Esti zárás) wear Ma's teal. The alternative shown in the look round:
  neutral, as the „+" panel and the bell (`kanon.md` §9, #274).
- **Where it lives:** a full page over the app, opened from the „+" panel („Emlékeztető", always there), from a
  reminder's notification, and from Ma's card on a day when something rings. No new tab, no new door in the header.
- **Lead:** the one coloured card: what rings next today.
- **Scene:** `ebredes` on the page (waking to the alarm), `naptar` on the editor. Stand-ins that already exist; no
  new picture.
- **Icons:** clay `bell` (értesítés, the door), clay `clock` (ébresztő; the set has no alarm clock, `alarm.fill` is
  mapped to it at no cost), `pills` for a supplement-linked reminder, `sparkle` for Atlas's own nudges.
- **Old look:** un-hiding is one guard for both looks and the ringing must not depend on the look switch, so with
  the switch off the old page opens from the old „+" panel as it was on 2026-12-06 (question to the owner below).

## 4. Prior art (scout, 2026-12-25, `researcher` on sonnet)

- AlarmKit (iOS 26): authorization and `NSAlarmKitUsageDescription` as we have them; no documented alarm limit
  (`maximumLimitReached` is handled); `AlarmPresentation.Alert(title:stopButton:…)` is being deprecated for a system
  stop button: follow-up issue, not this run (no logic change here). Developer reports of alarms going silent across
  an OS update: our scheduler already compares the system's list with its own at every refresh.
- Local notifications: 64 pending per app; we arm dated one-offs three days ahead under our own cap of 24.
- HIG: a switch means „on", a separate tick means „done today" (kept: tick on today's rows, switch on the lists);
  ask for a permission in context (kept: only after he saves a reminder); never show a reminder as armed when it is
  not (kept: the arm line).
- Others: Apple Clock and Things keep today's items apart from the repeating ones; Oura keeps the app's own nudges
  apart from the user's content (our „Atlas emlékeztetői" door); Due marks the loud ones with a small glyph (our
  clock icon).

## 5. Build steps (after the one OK)

1. Un-hide: `.emlekeztetok` leaves `HiddenAreas.hidden`; tests for the guard and for the scheduler arming again.
2. The door: `ShellView`'s cover and sheet pick the `P…` screens when the new look is on.
3. `ios/Boop/Porcelan/Emlekeztetok/`: page, rows, editor, Atlas's nudges, info sheet, Ma card, preview flags.
4. Ma: the section rule (`maSections(hasReminders:)`, test first) and the card on `PMaPage`.
5. `alarm.fill` → `clock` in `PCIconSet.keys`.
6. One verification round (*Kész, ha…*), fresh-context review on the most capable model, gates.
7. Books, merge, push, tracker backup, issue closed. Notes on `mezo-r36n9.421.76` (Zárás) and `.77` (widgets).

## 6. Kész, ha…

The list of `atepites` §8, as the acceptance of `mezo-r36n9.421.78`, plus: a scheduler test proves that a stored
reminder arms again; the stored file is read unchanged.

## 7. Amire most adsz engedélyt

- Merge to main and push (app code only; no server, no data change).
- **No picture spend** (0 USD; the ledger stays at its committed total).
- Small door edits in files other areas own: `ios/Boop/Shell/HiddenAreas.swift`, `ios/Boop/Shell/ShellView.swift`,
  `ios/Boop/Ma/MaSections.swift`, `ios/Boop/Ma/MaPage.swift` (one ignored case), `ios/Boop/Porcelan/Ma/PMaPage.swift`
  (the card), `ios/BoopKit/Sources/BoopDesign/Porcelan/PCIcons.swift` (one line).
- From the first launch after the install his saved reminders ring again, in both looks.
- The phone install is the coordinator's, on his word. Ringing, alarms through silent mode and the widget's tick can
  only be proven on the phone.

## 8. After the OK (2026-12-26)

Owner: „Mehet az ajánlott” (teal, both looks, the four texts dropped). The fresh-context review ran after it (no Critical, six Important, all fixed): the linked reminder's note is editable (row 36), the lead goes by the clock, beads narrow and the lead, the title and Ma's card hold at the largest text, the arm line no longer overlaps its row, Atlas's nudges keep time and minutes in reach while off (rows 20, 22, 23), covers wait for each other in the shell, the cover pins light / dark. `PorcelanShell.swift` was not touched: the shared door is in `ShellView`. Follow-ups: `mezo-r36n9.536`, `mezo-r36n9.537` (review minors).
