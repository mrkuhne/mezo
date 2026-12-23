# Átépítés 17b — Edzés aloldalai · többi (Aznapi mozgás, Egyedi edzés)

> bd `mezo-r36n9.421.75` · map row 17b · branch `claude/atepites-17b-edzes-tobbi-ee7777` · behind `PorcelanLook.on`
> (default off). With this row every reachable page of Edzés wears the Porcelán look (map: 41 / 43).
> No server, API or data change. No new picture, no picture spend.

## 1. What the run covers

| Screen | Old type (stays, switch off) | New face (switch on) |
|---|---|---|
| Aznapi mozgás | `NapiMozgasPage` | `PNapiMozgasPage` → `PNapiMozgasView` |
| One workout of the day (new door) | the open card of `NapiMozgasBlocks` | `PNapiMozgasBlockPage` |
| „Hogyan számolunk?" (new door) | the formula line of the summary card | `PNapiMozgasInfo` sheet |
| Day picker | the week strip | `PCCalendarSheet` behind the head's calendar button |
| Egyedi edzés list | `EdzesFulCustomLayer` / `EdzesFulCustomPage` | `PEgyediPage` |
| Editor of a custom workout | `BlockBuilderPage` (`.custom`) | already Porcelán (row 21), opened unchanged |

New code lives in `ios/Boop/Porcelan/EdzesTobbi/`; pure builders in `PTobbiText` with `PTobbiTextTests`.

## 2. Entries (each lands on the new face with the switch on)

The switch sits **inside the old view's body**, so every caller lands on the new face without knowing it.

| Entry | Path | Evidence |
|---|---|---|
| Edzés page, round button „Aznapi mozgás" (today after a workout, or a past day with movement) | `actions.movement` → `fulLayer = .movement` → `NapiMozgasPage.body` | simulator walk, full app on sample data |
| Old Edzés page's „Aznapi mozgás" (a rebuilt page never shows it, but the door is the same) | same view | same body switch |
| Debug root `-previewNapiMozgas` | `NapiMozgasPage` | still, switch on and off (that root has no navigation stack, so a workout's own page opens only from the app or from `-previewTobbi`) |
| Edzés page door „Egyedi edzés" | `fulLayer = .custom` → `EdzesFulCustomLayer.body` | simulator walk |
| Chat button `sajat_edzes` (both shells) | `router.ownWorkoutAsked` → Edzés tab → `.custom` → same view | by code: one door, the same view |

Routes out: a workout card → its own page (new, `navigationDestination(item:)`); calendar → `onPick` (the room's
day change, as the week strip did); list card → the editor cover (unchanged); play → the room's start path →
Eligazítás (unchanged); „Új saját edzés" → the editor with an empty draft (unchanged).

## 3. Parity list with the sorting (elöl · ajtó mögött · elhagynám)

### Aznapi mozgás — 31 rows: 17 elöl · 12 ajtó mögött · 2 elhagyásra javasolva

| # | Row of today's page | Place | Where |
|---|---|---|---|
| 1 | Back | elöl | head |
| 2 | Page title „Aznapi mozgás" | elöl | head |
| 3 | The day's date | elöl | lead card's title („Kedd, dec. 8."; „Ma, …", „Tegnap, …") |
| 4 | Week strip: pick another day, dots on days with movement | ajtó mögött | calendar button in the head; dots kept; any past day can be picked |
| 5 | Total movement time | elöl | lead, one line with icon |
| 6 | Total energy burned („kb." when estimated) | elöl | lead |
| 7 | Number of workouts | elöl | lead |
| 8 | Section title „Összesítő" | **elhagynám** | the lead card is the summary; the title only repeats |
| 9 | Izomterhelés: level word + bar | elöl | lead's foot panel |
| 10 | Megmozgatott súly of the day (stands in for the muscle bar when the day has no bar, as today) | elöl | lead's foot panel, the row „Megmozgatva" |
| 11 | Szívterhelés: level word + bar | elöl | lead's foot panel |
| 12 | Formula line („Izom: szettek × …") | ajtó mögött | „i" button → „Hogyan számolunk?" |
| 13 | Muscle figure, front and back | elöl | „Megdolgoztatott izmok" |
| 14 | Muscle rows: bar + sets or „sport" | elöl | same card |
| 15 | Section title „Kereszthatások" | **elhagynám** | two icon rows in a well say it without a title |
| 16 | Evés és égetés sentence | elöl | well row, flame icon, one whole sentence (the row title „Evés és égetés" goes with row 15) |
| 17 | Fehérje sentence | elöl | well row, protein icon |
| 18 | Workout card: name | elöl | card |
| 19 | Workout card: kind (Edzőterem / Órával mérve …) | elöl | the mark's picture + VoiceOver label; written on the workout's page |
| 20 | Workout card: clock span (20:31–21:57) | ajtó mögött | the workout's page, lead overline |
| 21 | Stars (gym) | elöl | card, beside the name |
| 22 | Verdict sentence | ajtó mögött | the workout's page, lead |
| 23 | Duration (gym: active time) | elöl | card |
| 24 | Total time (gym) | ajtó mögött | the workout's page, „Az edzés számokban" |
| 25 | Energy + who measured it | elöl (number) · ajtó mögött (source) | card · the workout's page |
| 26 | Megmozgatott súly (gym) / distance (sport) | elöl | card |
| 27 | Pace, average and top heart rate (sport) | ajtó mögött | the workout's page, „Számokban" |
| 28 | New records | ajtó mögött | the workout's page, „Új csúcsok" |
| 29 | Compared with the last one | ajtó mögött | the workout's page |
| 30 | How hard it was (score + sentence) + exercises with sets | ajtó mögött | the workout's page, „Terhelés", „Gyakorlatok" |
| 31 | Heart: curve, zones, recovery; or the „no heart data" note | ajtó mögött | the workout's page, „Pulzus" |

Controls and states (never dropped): open/close of a workout card → the card now opens the workout's own page;
„Újra" on a failed load; loading (bones); offline with nothing saved; offline with the saved day (shown at once,
with the note „A legutóbb látott adat…"); a day without a workout; a past day.

### Egyedi edzés — 11 rows: 8 elöl · 1 ajtó mögött · 2 elhagyásra javasolva

| # | Row of today's page | Place | Where |
|---|---|---|---|
| 1 | Back | elöl | head |
| 2 | Page title „Egyedi edzés" | elöl | head |
| 3 | The explaining line under the title | elöl | lead card, in every state („A blokkon kívül, bármikor. A súlyokat és a rekordokat ugyanúgy megjegyzem."; in the empty state it closes the sentence about how to make the first one) |
| 4 | „Új saját edzés" + „Összeállítom" button | elöl | one button pinned at the bottom: „Új saját edzés" |
| 5 | Its explaining text („Adj neki nevet, …") | **elhagynám** when he already has workouts | shown in the empty state, where it is the way forward |
| 6 | Section title „Saját edzéseim" | **elhagynám** | the lead card says „Saját edzéseid" |
| 7 | Workout: name | elöl | card |
| 8 | Workout: number of exercises and sets | elöl | card, two icon values |
| 9 | Workout: muscles | elöl | card |
| 10 | Pencil → editor (rename, change, delete live there) | ajtó mögött | the card itself opens the editor; no separate pencil |
| 11 | „Indítás" → start | elöl | filled round play button on the card; opens Eligazítás first, as today |

States: loading (bones), problem + „Újra", empty („Még nincs saját edzésed" + how to make the first), many items
(lazy list), toast after save / delete.

## 4. My decisions (he can correct them)

- Hue: Edzés rose on both pages, also on a sport workout's page (the sport's blue stays on its mark only).
- Scenes (all existing, no new picture): the day → `terheles`; no workout → `piheno`; offline → `nincsnet`;
  a workout's page → the workout's or sport's own scene; the list → `terem`.
- The week strip became the calendar button (as on the other rebuilt pages); the open-in-place cards became cards
  that open the workout's own page, built from the approved closing-page parts (#300).
- First-cut check 5, one known exception: the number tiles on the workout's page keep the small label under the
  number, because they are the approved closing-page tiles (#300) reused as they are.
- Text: „A mezociklustól függetlenül, bármikor." became „A blokkon kívül, bármikor." (the door on the Edzés page
  already says it this way).

## 5. Files outside the run's own folder

| File | Change |
|---|---|
| `ios/Boop/Edzes/NapiMozgas/NapiMozgasPage.swift` | `body` picks the face; the old body moved unchanged into `classicFace` |
| `ios/Boop/EdzesFul/EdzesFulLayers.swift` | `EdzesFulCustomLayer`: `body` picks the face, its state and `load()` are no longer private; the old view is `classicFace` |
| `ios/Boop/RootView.swift` | one DEBUG branch for `-previewTobbi` |

## 6. *Kész, ha…*

- [ ] **Parity:** every row of §3 reachable with a still or a test, or dropped by the owner at the look OK.
- [ ] **Switch off:** old pages unchanged (app tests pass; stills).
- [ ] **Entries:** every entry of §2 lands on the new face.
- [ ] **Looks:** light, dark, the largest text size, the smallest iPhone, empty / loading / error / offline, a past
      day, gym + sport day, Reduce Motion.
- [ ] **VoiceOver:** every control labelled; moved texts carried by labels; the figure hidden.
- [ ] **Canon + first cut:** one coloured card, the area's hue, one scene; `elso-valtozat.md` §3 ticked.
- [ ] **Gates:** `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] **Review:** fresh-context review on the most capable model, with this list and the diff.
- [ ] **Books:** `terkep.md` row 17b `kész` (41 / 43), `kanon.md` §10, `kepek.md`, `docs/features/boop-ios.md`,
      roadmap + milestone, decision in `14-decisions.md`.
- [ ] **Shipped:** merged to main and pushed. Phone install: by the coordinating session, on the owner's word.

## 7. Amire most adsz engedélyt

- Merge to main and push (the switch stays off by default).
- The three small edits of §5 in files outside the run's folder.
- **No** picture spend (0 USD; total stays 11.64 of 13), no server or data change, no phone install by this session.
