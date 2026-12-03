# ALV — Alvás (sleep) area inventory

Snapshot: commit 6366ec00 of Boop. All paths are repo-relative (`ios/...`). The sleep area has no separate screen file: it is the shared `AreaRoom` page with `hue == .alvas` (tabs Ma / Hét / Előzmények), plus the detail sheet `SleepSheet`, the manual night sheet `SleepLogSheet`, the bedtime reminder (`BedtimeReminder`), the Emlékeztetők settings rows, and the HealthKit night pipeline. Naming: the hue is `.alvas`; Pulzus is called "Energia" (CHK scope).

## Alvás room shell (`AreaRoom`, hue `.alvas`)
Opened from the home ring orb "Alvás" (`RoomEntry(.alvas)` → `NapView(initialRoom:)` → `MaiView` → `AreaRoom`), from Ma timeline stations (sleep/wake/bedtime/wind), from the Forma "MI HAT RÁ MA" rows. Page = head (orb, verdict) + tab content + own bottom bar.

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-001 | Head back button "Vissza" | Closes the room: calls `closeRoom` env if present (room opened from the ring: back to the ring), else `dismiss()`. Navigation bar hidden. | - | - | ios/Boop/Nap/AreaRoom.swift:148 | Open Alvás from ring, tap back: ring is shown again |
| ALV-002 | Head title "Alvás" and eyebrow "ALVÁS · MA" / "ALVÁS · HÉT" / "ALVÁS · ELŐZMÉNYEK" | Eyebrow = `areaName · selected tab`, uppercased by the kit; moon glyph. | - | - | ios/Boop/Nap/AreaRoom.swift:59,141 | Switch tab: eyebrow word changes to the tab name |
| ALV-003 | Head orb with score number | Level = score/100, display = integer score; no score → still half-saturated orb with no number (a 0 is never shown). Score = server metric score; while the brief state is `learning` only Forma is blanked, Alvás keeps its score. | `Brief.metrics[alvas]` from `GET /api/boop/brief` (`getBoopBrief`) | learning, no score | ios/Boop/Nap/AreaRoom.swift:129-143; ios/BoopKit/Sources/BoopCore/Morning/OrbScore.swift:8 | Brief with alvas score null: still orb, no number |
| ALV-004 | Head headline + sentence | `maiCopy(brief,.alvas)`: server headline; empty headline → "Még tanulom a ritmusod" (learning) or "Még nincs adat". Sentence = server sentence. | `Brief.metric(.alvas).headline/.sentence` | learning, empty | ios/Boop/Nap/MaiView.swift:43-62 | Unit test `maiCopy` with empty headline in both states |
| ALV-005 | Head round button "Keresés" | Shows toast "Keresés · Alvás · hamarosan" (not built). | - | placeholder | ios/Boop/Nap/AreaRoom.swift:146; ios/Boop/Nap/LensActionRow.swift:30 | Tap: toast appears, nothing opens |
| ALV-006 | Head round button "Beállítások" | Shows toast "Alvás beállításai · hamarosan" (not built). | - | placeholder | ios/Boop/Nap/AreaRoom.swift:147 | Tap: toast appears, nothing opens |
| ALV-007 | Own bottom bar: tabs "Ma", "Hét", "Előzmények" + "Boop" | Tab tap selects with 0.22 s ease and a selection haptic; no badges for Alvás; selected tab announced as selected button. Page scrolls back up to the tab row only when scrolled below it (0.3 s, no animation under Reduce Motion). Default tab "Ma". Glyphs: Ma sun, Hét/Előzmények chart. | `areaTabs(.alvas)` | - | ios/Boop/Nap/AreaRoom.swift:27-30; ios/BoopKit/Sources/BoopDesign/Napkelte/Area.swift:169-198,239-251,371-425 | Tap Hét: week content shown, bar marks Hét selected |
| ALV-008 | Bottom bar item "Boop" | Opens the Boop chat (`openDestination(.chat)`). | → area Boop chat | - | ios/Boop/Nap/AreaRoom.swift:149; ios/BoopKit/Sources/BoopDesign/Napkelte/Area.swift:421-425 | Tap: chat opens |
| ALV-009 | Edge swipe back | `RoomSwipeBack` helper lets a swipe from the edge close the room. | - | - | ios/Boop/Nap/AreaRoom.swift:154; ios/Boop/Nap/RoomSwipeBack.swift:1 | Edge swipe right closes the room |
| ALV-010 | Dynamic Type cap | Head headline capped at accessibility2; page forced dark. | - | - | ios/BoopKit/Sources/BoopDesign/Napkelte/Area.swift:352-356 | Largest size: words do not break mid-word |

## Alvás · Ma tab (`AreaRoom.alvasMa`)
Blocks in order: highlight, stat row, hypnogram (only with stages), "AZ ALVÁS TERÜLET" menu, ask row, then the "MIT TEHETSZ" tail.

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-020 | Highlight card, label "az éjszaka" | Text = the Alvás headline; sub = `nightSub`: with a night "{H}ó {M}p[, ebből *{deep} perc mély*][. {bedtime}-kor aludtál el]. {sentence}"; without a night only the server sentence. `*…*` marks emphasised words. | `Brief.day.sleep` (`totalMin`,`deepMin`,`bedtime`) | no night | ios/Boop/Nap/AreaRoom.swift:192,240-245 | totalMin 432, deepMin 96, bedtime "23:10" gives "7ó 12p, ebből *96 perc mély*. 23:10-kor aludtál el. …" |
| ALV-021 | Highlight button "Az éjszaka részletei" | Primary button; opens the sleep detail sheet (`onLink(.sleep)` → `DetailSheet.sleep`). | → ALV sleep sheet | - | ios/Boop/Nap/AreaRoom.swift:193; ios/Boop/Nap/NapView.swift:97 | Tap: sheet "Alvás · ma éjjel" opens at medium detent |
| ALV-022 | Stat "alvás" (lit) | Value `hoursMinutes(totalMin)` = "{minutes/60}ó {minutes%60}p"; no night → "–" with caption "nincs friss adat". | `Brief.day.sleep.totalMin` | no night | ios/Boop/Nap/AreaRoom.swift:195; ios/Boop/Nap/MaiTiles.swift:44 | `hoursMinutes(432)` == "7ó 12p" |
| ALV-023 | Stat "mély alvás" with trend arrow | Value "{deepMin} p". Trend from `deepDelta` = round(today deep − mean of the earlier known days of `deepSleepWeek`), nil without earlier days; arrow up if >0, down if <0, none if 0 or nil (green up / pink down). | `Brief.day.sleep.deepMin`, `deepSleepWeek` | no deep, no earlier days | ios/Boop/Nap/AreaRoom.swift:196,247-250; ios/Boop/Nap/DetailSheet.swift:111-115 | `deepDelta(deep:96, week:[80,nil,100,96])` == round(96−90)=6 |
| ALV-024 | Stat "nyugalmi pulzus" (unit bpm) | Value = last element of `restingHrWeek` (today); nil → "–". | `Brief.day.restingHrWeek.last` | no value | ios/Boop/Nap/AreaRoom.swift:198,252 | Week ending nil shows "–" |
| ALV-025 | Block "AZ ÉJSZAKA MENETE": hypnogram | Shown only if the night has ≥1 hypnogram segment (`roomShowsHypnogram`); stepped bars (stage 0 awake top … 3 deep bottom), width proportional to minutes, connectors between segments, height 110; hidden from accessibility. | `Brief.day.sleep.hypnogram [Segment(stage,minutes)]` | no stages → block absent | ios/Boop/Nap/AreaRoom.swift:200-212,61; ios/BoopKit/Sources/BoopDesign/Napkelte/Charts.swift:16-41 | Segments [(3,60),(2,120)] draw 2 bars at rows 3 and 2, widths 1:2 |
| ALV-026 | Hypnogram end labels | Left = `bedtime ?? "–"`, right = `wakeup ?? "–"` (monospaced). | `Brief.day.sleep.bedtime/wakeup` | missing times | ios/Boop/Nap/AreaRoom.swift:205 | Night without times shows "–" both sides |
| ALV-027 | Hypnogram caption | Fixed text "A magasabb szakaszok a mély alvás." | - | - | ios/Boop/Nap/AreaRoom.swift:207 | Text under chart |
| ALV-028 | Block "AZ ALVÁS TERÜLET": menu grid | Four doors, two per row, each a button with combined accessibility: ALV-029…032. | - | - | ios/Boop/Nap/AreaRoom.swift:213,217-225; ios/BoopKit/Sources/BoopDesign/Napkelte/AreaBlocks.swift:842-885 | All four doors in this order |
| ALV-029 | Door "Lefekvés" (sub "Emlékeztető {time}-kor" / "Emlékeztető kikapcsolva") | Tap = `ctx.toggleReminder()` (bedtime reminder toggle, ALV-122/123). Sub reads reminder state: on → "Emlékeztető HH:mm-kor" (ring time), off → "Emlékeztető kikapcsolva". | `BedtimeReminder.isOn/.time` | on/off | ios/Boop/Nap/AreaRoom.swift:218-220 | Tap while off with a target: toast "Emlékeztetlek 22:15-kor", sub changes |
| ALV-030 | Door "Előzmények" (sub "A hét napjai") | Switches to the Előzmények tab. | - | - | ios/Boop/Nap/AreaRoom.swift:221 | Tab Előzmények selected |
| ALV-031 | Door "Pulzus" (sub "Nyugalmi és napi pulzus") | `ctx.drill(.pulzus)` → `MaiView.openRoom` appends the Energia room to the nav path if the path is empty (ignored if a room is already pushed). | → area Energia | see Unclear | ios/Boop/Nap/AreaRoom.swift:222; ios/Boop/Nap/MaiView.swift:221-224 | Tap opens Energia room (see Unclear for ring-opened mode) |
| ALV-032 | Door "Mi hat rá" (sub "Amit a számaidban látok") | Switches to the Hét tab. | - | - | ios/Boop/Nap/AreaRoom.swift:223 | Tab Hét selected |
| ALV-033 | Ask row "Kérdezd meg Boopot az alvásodról" | Opens Boop chat. | → area Boop chat | - | ios/Boop/Nap/AreaRoom.swift:214 | Tap opens chat |

## Alvás · Hét tab (`alvasHet`)
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-040 | Block "MÉLYALVÁS · 7 NAP": stepped bars | One bar per day that has a value (nil days are omitted, never 0); labels = short day names V H K Sze Cs P Szo of the 7 days ending on `brief.date` (index into the full 7); last bar lit; heights relative to the max; accessibility reads "{label} {value}, …". No value at all: "Ehhez még nem gyűjtök heti képet — hamarosan." | `Brief.day.deepSleepWeek [Int?]` (7) | no data | ios/Boop/Nap/AreaRoom.swift:228,477-491; ios/Boop/Nap/AreaData.swift:40-52; ios/BoopKit/Sources/BoopDesign/Napkelte/AreaBlocks.swift:652-690 | Week [nil,80,…,96]: 6 bars, last lit |
| ALV-041 | Caption under the bars | "Balról jobbra a hét napjai; az utolsó oszlop a mai." | - | with bars only | ios/Boop/Nap/AreaRoom.swift:486 | Present when bars exist |
| ALV-042 | Week stat row | "heti átlag" = round(mean of known days) "p"; "a hét legjobbja" = max; "ma" = last element (nil → "–") with trend: equal to the average none, above up, below down; "ma" lit. | derived from `deepSleepWeek` | - | ios/Boop/Nap/AreaRoom.swift:494-507 | Week [80,100,90]: avg 90, best 100, ma 90 no arrow |
| ALV-043 | Block "AMI HATOTT RÁ": list | Only when `brief.day.observations` is non-empty; each item title = bold phrase, body = `lead+bold+tail` (`*bold*` emphasis); not tappable. | `Brief.day.observations [id, lead, bold, tail, strength]` | empty → block absent | ios/Boop/Nap/AreaRoom.swift:229-231,455-460; ios/BoopKit/Sources/BoopDesign/Napkelte/AreaBlocks.swift:922-940 | Two observations → two items in server order |
| ALV-044 | Ask row "Kérdezd meg Boopot, mitől alszol jobban" | Opens Boop chat. | → area Boop chat | - | ios/Boop/Nap/AreaRoom.swift:232 | Tap opens chat |

## Alvás · Előzmények tab (`alvasElozmenyek`, `daysBehind`)
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-050 | Block "A NAPOK MÖGÖTTE": row list | One row per day of the deep-sleep week, **today on top** (reversed). Title = capitalised weekday name of the 7 days ending on `brief.date` ("Szerda"…"Kedd"); value "{n} p" or "–"; level bar = value / week max (0 for missing, 0 if max is 0); today's row lit; moon glyph; rows not tappable. | `Brief.day.deepSleepWeek` | missing day | ios/Boop/Nap/AreaRoom.swift:462-475; ios/Boop/Nap/AreaData.swift:15-28 | `drillDays(.alvas,brief)` for [nil,48,96]: today row "96 p" fill 1.0 |
| ALV-051 | Empty card "Még nincs mit sorba tennem" | When no day has a value: eyebrow "MÉG NEM ÉL", line "Néhány nap adat után itt sorakoznak a napjaid, a legfrissebb elöl." | - | empty | ios/Boop/Nap/AreaRoom.swift:465-466 | All-nil week shows it |
| ALV-052 | Ask row "Kérdezd meg Boopot a hosszú távú alvásodról" | Opens Boop chat. | → area Boop chat | - | ios/Boop/Nap/AreaRoom.swift:237 | Tap opens chat |

## "MIT TEHETSZ" tail (end of every tab of Alvás, `AreaRoom.actions`)
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-060 | Proposal cards for this area | `desk.shown(...)` filtered by `proposalHue(kind) == .alvas`. The only kind (`moveSession`) maps to Mozgás, so no proposal card ever shows in the Alvás room today. | `Proposals.from` | always empty here | ios/Boop/Nap/AreaRoom.swift:512-516; ios/Boop/Nap/ProposalDesk.swift:81-85 | Pending session-move proposal: no card in Alvás |
| ALV-061 | Alvás short path (`OrbPathCards` → `DayPath`) | Timeline of stations from `PathBuilder.steps(for:.alvas)`; stations sorted by clock key, a "Most" marker inserted. Rows are not tappable in the room (no onTap); stations with `opens` hang a card. | `Brief.day.sleep/.bedtimeTarget/.recovery` | evening vs day, kímélő | ios/Boop/Nap/MaiPath.swift:37-51; ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:21-42,86-112 | Pure test of `PathBuilder.steps` for fixture night + target |
| ALV-062 | Station "Elalvás" (sleep-in) | Only when not evening and the night has bedtime and wakeup; time = bedtime, moon glyph, done, no card; sort key bedtime minutes (−1440 if later than wake). | `sleep.bedtime/wakeup` | not evening | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:89-93 | Evening clock hides the three night stations |
| ALV-063 | Station "Az éjszaka" (sleep-night) | Time = midpoint of bed and wake; sub "{h} ó {m} p"; `opens` → card with only the line "Az alvásszakaszaidat erről az éjszakáról nem látom." and only when the night has no hypnogram. | `Brief.day.sleep` | no stages | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:94-96; ios/Boop/Nap/MaiPath.swift:75-76,141-146 | No hypnogram: line shown; with hypnogram: no card |
| ALV-064 | Station "Ébredés" (wake) | Time = wakeup, sun glyph, done. | `sleep.wakeup` | not evening | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:97-98 | Present with wakeup |
| ALV-065 | Station "Esti levezetés" (wind-down) | Only in the evening with a target: time = target − 30 min, book glyph, `opens`; card = bedtime card (ALV-067). | `bedtimeTarget` | evening | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:103-106; ios/Boop/Nap/MaiPath.swift:77-78 | Evening target 23:00 → station 22:30 |
| ALV-066 | Station "Lefekvés" / "Korai lefekvés" (bedtime) | Target = `bedtimeTarget`, or 22:00 in kímélő mód without one; a target before 06:00 sorts to the end of the day (+1440). Kímélő: title "Korai lefekvés", sub "Ma pihenj többet". `opens` only when not evening. While the reminder is on the sub gets " · emlékeztető {time}-kor" (or just "emlékeztető {time}-kor"). | `bedtimeTarget`, `recovery` | kímélő, evening, reminder on | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:100-110; ios/Boop/Nap/MaiMode.swift:90-99 | Recovery fixture without target: "Korai lefekvés" at 22:00 |
| ALV-067 | Bedtime card | Moon glyph + `brief.tonightTip`. With a reminder target (`reminderTarget`): reminder on and a time → outlined pill "Emlékeztetlek {time}-kor" (tap turns off); off → filled pill "Emlékeztess" (tap turns on, permission flow ALV-122). No target → no pill. | `Brief.tonightTip`; `BedtimeReminder` | on/off, no target | ios/Boop/Nap/MaiPath.swift:148-167; ios/Boop/Nap/BedtimeReminder.swift:250 | Tap "Emlékeztess" with target: scheduled and pill flips |
| ALV-068 | "Most" marker | Inserted before the first station whose key ≥ now (else at the end); time = now HH:mm, sun glyph, title "Most". | - | - | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:38-41 | Now between two stations: marker between |
| ALV-069 | Repeated station ids | A repeated id gets suffix "-2", "-3". | - | - | ios/BoopKit/Sources/BoopCore/Morning/PathBuilder.swift:225-233 | - |
| ALV-070 | Bottom spacing | 10 pt footer; the area page adds room for its bar (and the floating "+" when present). | - | - | ios/Boop/Nap/AreaRoom.swift:151; ios/BoopKit/Sources/BoopDesign/Napkelte/Area.swift:260 | - |

## Sleep detail sheet (`SleepSheet`, via `DetailSheetView`)
Opened from: Alvás Ma button "Az éjszaka részletei"; the bold phrase with link `sleep` in "Boop mondja" on Ma; DEBUG `-previewSheet sleep`. Presented at page level outside the nav stack (over Ma and over a pushed room).

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-080 | Sheet frame | Eyebrow "Alvás · ma éjjel"; title "{H}ó {M}p alvás" or "Nincs adat". Detents medium + large (starts medium), drag indicator, glass close "Bezárom", corner radius 34. | `Brief.day.sleep` | no night | ios/Boop/Nap/SleepSheet.swift:44-61; ios/Boop/Nap/DetailSheet.swift:22-48; ios/BoopKit/Sources/BoopDesign/Napkelte/Frames.swift:374-439 | Open: medium sheet "7ó 12p alvás" |
| ALV-081 | Link routing | `Brief.Link` sleep → sleep sheet, heart → pulse sheet, day → day sheet. Sheet uses `store.brief ?? brief` (fresh after a session move). | `Brief.Line.link` | - | ios/Boop/Nap/DetailSheet.swift:8-19; ios/Boop/Nap/NapView.swift:205-209 | Each link opens its own sheet |
| ALV-082 | No-night card "AZ ÉJSZAKA" | "Erről az éjszakáról nincs alvásadatom. Ha az órád rögzítette, a következő frissítés után itt lesz." (then week card and verdict still show) | - | no night | ios/Boop/Nap/SleepSheet.swift:54-56 | sleep nil shows the text |
| ALV-083 | Tile "MÉLY" | Value `hoursMinutes(deep)`; note: delta 0 "mint a heti átlag", else "{+/−}{n} p a heti átlaghoz" (`signed`: U+2212 minus, zero "±"); no delta "a legpihentetőbb szakasz"; triangle up if delta>0, down if <0. Without deepMin: "–", "nincs szakaszadat". | `deepMin`, `deepSleepWeek` | no deep | ios/Boop/Nap/SleepSheet.swift:63-72; ios/Boop/Nap/DetailSheet.swift:117-118 | `signed(-4,unit:" p")` == "−4 p" |
| ALV-084 | Tile "ELALVÁS" | Value bedtime or "–"; note "ébredés {wakeup}" or "nincs időadat". | `bedtime`,`wakeup` | missing times | ios/Boop/Nap/SleepSheet.swift:73 | - |
| ALV-085 | Card "SZAKASZOK": hypnogram | Same chart (height 110), accessibility label "Alvásszakaszok". No segments: "Az alvásszakaszaidat erről az éjszakáról nem látom, csak a teljes időt." | `hypnogram` | no stages | ios/Boop/Nap/SleepSheet.swift:77-94 | - |
| ALV-086 | Hypnogram axis | `axisTimes(start: bedtime, minutes: sum of segment minutes, count: 4)`: four evenly spaced HH:mm from bedtime wrapped mod 1440; empty when bedtime unreadable. | derived | no bedtime | ios/Boop/Nap/SleepSheet.swift:32-39,88-93 | `axisTimes("23:00",480,4)` == ["23:00","01:40","04:20","07:00"] |
| ALV-087 | Stage legend | `sleepLegend`: server minutes in order [awake, rem, light, deep]; all nil → sum the hypnogram by stage; stages with nil/0 minutes left out; labels "Ébren","REM","Könnyű","Mély"; time `shortDuration` ("45p" under 60 else "1ó 30p"); share = minutes / total of stages shown, shown as rounded %; each row one combined accessibility element; empty when total 0. | `awakeMin remMin lightMin deepMin`, `hypnogram` | fallback, empty | ios/Boop/Nap/SleepSheet.swift:8-29,95-98; ios/BoopKit/Sources/BoopDesign/Napkelte/Charts.swift:44-64 | `sleepLegend(deep:90,rem:nil,light:nil,awake:nil,hypnogram:[])` → one row "Mély" 100% |
| ALV-088 | Card "MÉLYALVÁS · 7 NAP" | `WeekBars`, 7 bars, height 140: missing day = dashed stub (never 0), dashed average line "átlag {n}p" (mean of days with a value), last bar lit with its number; scale lo = min×0.85, hi = max×1.04 (flat data widened ±1); per-bar accessibility "{day}: {n}p" or "{day}: nincs adat". No data: "Ezen a héten még nincs mélyalvás-adatom." | `deepSleepWeek` | no data | ios/Boop/Nap/SleepSheet.swift:102-112; ios/Boop/Nap/DetailSheet.swift:55-59; ios/BoopKit/Sources/BoopDesign/Napkelte/Charts.swift:115-183 | `weekBarScale` of equal values: lo−1…lo+1 |
| ALV-089 | Boop verdict card | `boopVerdict(brief.metric(.alvas))`: bold headline + ". " + sentence; nothing when both empty. | `Brief.metric(.alvas)` | empty | ios/Boop/Nap/DetailSheet.swift:162-166 | - |
| ALV-090 | Weekday helpers | `weekLabels` V H K Sze Cs P Szo, `weekdayNames` full capitalised, `dayLine` "Kedd, november 10."; computed in UTC Gregorian from `yyyy-MM-dd`; unreadable date → blanks. | `Brief.date` | bad date | ios/Boop/Nap/DetailSheet.swift:61-108 | `weekLabels(endingOn:"2026-11-10",count:7)` ends with "K" |

## Manual night entry sheet (`SleepLogSheet`)
Opened from the "+" capture sheet door "Alvás" → quick sheet `QuickLog.sleep` (`ShellView.quickSheet`); DEBUG `-previewOpen sleep`. Closes itself with a toast.

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-100 | Capture door "Alvás" (sub "éjszaka kézzel") | One of the ten doors of the "+" sheet; moon glyph; opens this sheet. | → area capture "+" | - | ios/Boop/Capture/CaptureSheet.swift:135 | Door sits between "Napló" and "Kiadás" |
| ALV-101 | Sheet frame | Eyebrow "Gyors rögzítés", title "Alvás"; one bottom button riding above the keyboard. | - | - | ios/Boop/Capture/QuickSheets.swift:183,202-204 | - |
| ALV-102 | Time box "LEFEKVÉS" | Compact hour+minute picker, default 23:00 today; text "HH:mm" 24 h. | local state | - | ios/Boop/Capture/QuickSheets.swift:167,186,212-222 | Opens at 23:00 |
| ALV-103 | Time box "ÉBREDÉS" | Same picker, default 07:00. | local state | - | ios/Boop/Capture/QuickSheets.swift:168,187 | Opens at 07:00 |
| ALV-104 | Computed length | Shows `sleepHoursText` "{h} ó {m} p" and caption "alvás". `sleepDurationHours`: wake at or before bed = next day (+24 h); identical times or unreadable → nil → "–" and the button is disabled; result rounded to 2 decimals of an hour. | `sleepDurationHours(bedtime,wakeup)` | equal times | ios/Boop/Capture/QuickSheets.swift:31-34,180,189-192; ios/BoopKit/Sources/BoopCore/Ritmus/RitmusPayloads.swift:210-221 | 23:00→07:00 = 8.0; 23:00→23:00 = nil; 22:30→06:45 = 8.25 |
| ALV-105 | Stepper "Milyen volt (1–10)" | Starts "–" (unset). − : max(1, q−1) if set (stays "–" if unset); + : min(10, (q ?? 6)+1), so the first + shows 7. Range 1–10. Optional: unset sends no quality. Adjustable-action accessibility (increment/decrement). | `SleepLogPayload.quality` | unset | ios/Boop/Capture/QuickSheets.swift:193-196; ios/BoopKit/Sources/BoopDesign/Napkelte/Train.swift:602-650 | First + → 7; − at 1 stays 1 |
| ALV-106 | "Mikor" row "MELYIK REGGEL ÉBREDTÉL" | Chips Ma / Tegnap / Más nap; resolved day printed at right ("ma", "tegnap", "nov. 22. · szombat"); "Más nap" opens a compact hu_HU date picker limited to today and the previous 6 days with the note "Egy hétre visszamenőleg tudsz rögzíteni."; default Ma; chosen day = the morning the night is filed on. | `WhenChoice` | - | ios/Boop/Capture/QuickSheets.swift:197; ios/Boop/Capture/WhenRow.swift:8-37; ios/BoopKit/Sources/BoopDesign/Napkelte/When.swift:11-78; ios/BoopKit/Sources/BoopCore/When/When.swift:14-39 | Picker cannot reach before today−6 |
| ALV-107 | Past-morning hint | For any choice except Ma: "Ha az órád már mérte ezt az éjszakát, csak a minősítésed kerül mellé." (server keeps a Health-measured night and takes only the rating). | - | choice ≠ now | ios/Boop/Capture/QuickSheets.swift:198; ios/BoopKit/Sources/BoopCore/When/When.swift:79-84 | Tegnap shows the note, Ma none |
| ALV-108 | Standing hint | "Ha az órád mérte az éjszakát, nem kell beírnod — ez a kézi út, például óra nélkül vagy egy délutáni alváshoz. Arra a reggelre kerül, amelyiket választod." | - | - | ios/Boop/Capture/QuickSheets.swift:199 | Text visible |
| ALV-109 | Button "Rögzítem" | Disabled (50 % opacity) while length is nil or busy; busy label "Rögzítem…". Tap: payload `SleepLogPayload(date: morning, bedtime, wakeup, durationH, quality)` with morning = `ritmus.day(of: whenResolved(when, now))`; enqueues an outbox item (`sleepLog`, rollbackOnFailure) and triggers a send; success closes the sheet with toast "Alvás {h} ó {m} p rögzítve" (+ " · tegnap" / " · MMM d." when not today). Enqueue failure: line "Nem tudtam eltenni a telefonra — próbáld újra." above the button. No ritmus env or nil hours: "A két időpont egyforma." | OutboxKind `sleepLog`; `POST /api/biometrics/sleep` (`logSleep`, `LogSleepRequest`: date, bedtime, wakeup, durationH, quality) | busy, error, offline (queued) | ios/Boop/Capture/QuickSheets.swift:203,224-237; ios/Boop/Ritmus/RitmusEnvironment.swift:266-270; ios/BoopKit/Sources/BoopCore/Ritmus/RitmusClient.swift:256-267; ios/BoopKit/Sources/BoopCore/Ritmus/RitmusPayloads.swift:195-208 | Airplane mode: tap saves and shows the toast; sent after reconnect |
| ALV-110 | Outbox rules for a night | Own chain key `sleep|<uuid>` (a refused night never blocks the next); 201 → sent; 400/401/other codes mapped by `RitmusClient.map`; undecodable payload → refused "sleep log". | OutboxKind `sleepLog` | retry, refused | ios/BoopKit/Sources/BoopCore/Ritmus/Outbox.swift:17,243; ios/BoopKit/Sources/BoopCore/Ritmus/RitmusClient.swift:91,257-267 | Item with undecodable payload is refused, not retried |
| ALV-111 | Clock / day helpers | `clockLabel(Date)` = zero-padded "HH:mm"; `whenDayString` = yyyy-MM-dd in the calendar's zone. | - | - | ios/Boop/Nap/MaiView.swift:78-81; ios/BoopKit/Sources/BoopCore/When/When.swift:36-39 | - |

## Bedtime reminder (`BedtimeReminder`, `ReminderCenter`, `BedtimeTime`, `BedtimeText`)
Used by: door "Lefekvés" (ALV-029), the path bedtime card pill (ALV-067), the Ma "Lefekvés" lens pill; configured on the Emlékeztetők page (ALV-130…). One instance per `MaiView`.

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-120 | Ring time | Rings `lead` minutes before the target ("HH:mm" local; default lead 30; configurable 5–120 step 5). A target after midnight counts as the evening before: (target − lead) mod 1440, so "00:15" rings 23:45. Invalid time (hour not 0–23, minute not 0–59, not "H:M") → no trigger. | `BedtimeTime.trigger/label` | invalid | ios/Boop/Nap/BedtimeReminder.swift:211-225 | `label("22:45")` == "22:15"; "00:15" → "23:45" |
| ALV-121 | Target source | The brief's `bedtimeTarget`; in kímélő mód without one "22:00". A brief with no target keeps the **last known target** (stored) and re-derives the reminder from it, never from a bare time. | `Brief.day.bedtimeTarget`; UserDefaults `bedtimeReminder.target` | none, kímélő | ios/Boop/Nap/MaiMode.swift:86-88; ios/Boop/Nap/BedtimeReminder.swift:256-262 | Brief without target after one with 22:45: ring stays 22:15 |
| ALV-122 | Turn on (tap while off) | Ignored while another tap runs (`busy`). No target → toast "Még nincs lefekvési célod, így nem tudok időben szólni." Permission denied → toast "Rendben, nem zavarlak. Ha mégis kéred, a Beállításokban engedélyezd a Boop értesítéseit." with toast action "Beállítások" (opens iOS Settings); not determined → system prompt (alert + sound), refused → same denied toast. Allowed → schedules a repeating daily local notification id `boop.bedtime` (title "Fél óra múlva lefekvés" at 30 min lead, else "{lead} perc múlva lefekvés"; body "Tedd le a telefont, és kezdd a levezetést. Holnap hálás leszel érte."; default sound, no badge) and toasts "Emlékeztetlek {HH:mm}-kor". Scheduling error → "Most nem sikerült beállítani, próbáld újra egy kicsit később." | `UNUserNotificationCenter`; `bedtimeEnabled`; UserDefaults `bedtimeReminder.on/.time/.target` | denied, notDetermined, failed, no target | ios/Boop/Nap/BedtimeReminder.swift:229-241,310-332,373-379; ios/Boop/Nap/MaiView.swift:233-242 | Fake centre: denied → toast with Beállítások action |
| ALV-123 | Turn off (tap while on) | Cancels `boop.bedtime`, clears time and target, `bedtimeEnabled=false`; toast "Lefekvés-emlékeztető kikapcsolva". | same | - | ios/Boop/Nap/BedtimeReminder.swift:316-320 | Tap while on: toast and pending request removed |
| ALV-124 | Refresh | Runs when Ma appears and whenever the target, `bedtimeEnabled` or `bedtimeMinutesBefore` change (task keyed by `BedtimeRefreshKey`): with a store the settings decide (off → cancel; on → reschedule); notifications withdrawn in iOS Settings → turns itself off; on with no target → cancel and off; same label/target and still pending → nothing; a refresh asked for mid-run goes round once more. | `ReminderHub.store.file.builtIn` | - | ios/Boop/Nap/BedtimeReminder.swift:336-371; ios/Boop/Nap/MaiView.swift:198-200; ios/Boop/Nap/MaiMode.swift:77-84 | Switch off on the Emlékeztetők page: request cancelled at once |
| ALV-125 | State storage | With a signed-in store, `bedtimeEnabled` (default **false**) is the single source of truth; the old UserDefaults key `bedtimeReminder.on` is migrated once (true → on) then removed; without a store the UserDefaults flag rules. | `BoopReminderSettings.bedtimeEnabled`; UserDefaults `bedtimeReminder.on/.time/.target` | no store | ios/Boop/Nap/BedtimeReminder.swift:281-307,381-393 | Legacy flag true with a store → setting on after init |
| ALV-126 | Foreground presentation | The bedtime notification shows as banner + sound while Boop is open (daily-loop reminders `boop.rit…` and the rest-end alarm stay silent there). Delegate installed once at launch. | `ReminderPresenter` | - | ios/Boop/Nap/BedtimeReminder.swift:152-177; ios/Boop/BoopApp.swift:11 | At ring time inside the app a banner appears |
| ALV-127 | Notification-centre seam | Operations: status, request (alert+sound), daily schedule, dated one-time schedule (route, category `boop.rem` + key for Boop's own reminders), schedule at an exact moment, cancel, isPending, pendingIds(prefix), removeDelivered(ids/prefix). Daily trigger = repeating calendar trigger on hour+minute (survives midnight/DST). DEBUG: `request()` returns false when launched with `-preview`. | `UNUserNotificationCenter` | - | ios/Boop/Nap/BedtimeReminder.swift:12-147 | - |
| ALV-128 | Pill title | "Emlékeztetlek {time}-kor". | - | - | ios/Boop/Nap/BedtimeReminder.swift:240,250 | - |
| ALV-129 | Lens action text (Mai hero) | Alvás: evening "Esti levezetés"; else "Lefekvés {target} · Emlékeztess" (or "Lefekvés · Emlékeztess" without a target); kind `.bedtime`; the "hamarosan" toast name for an unbuilt action "Emlékeztető". | `LensAction` | evening | ios/BoopKit/Sources/BoopCore/Morning/Lens.swift:26-29; ios/Boop/Nap/LensActionRow.swift:37 | Evening fixture: "Esti levezetés" |

## Emlékeztetők page rows for bedtime (settings)
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-130 | Row "Lefekvés": toggle | Title "Lefekvés", sub "a célidő előtt {n} perccel"; toggle "Lefekvés be- és kikapcsolva" writes `bedtimeEnabled` (default off); row dims to 50 % when off. A change re-arms or cancels the notification at once (ALV-124). | `ReminderStore.file.builtIn.bedtimeEnabled` (local file) | off | ios/Boop/Emlekeztetok/EmlekeztetokPage.swift:139-141,171-183; ios/BoopKit/Sources/BoopCore/Reminders/BoopReminderSettings.swift:22 | Toggle on with permission: notification pending |
| ALV-131 | Row "Lefekvés": stepper | Visible only when on: "{n} perc", range 5–120, step 5, default 30; accessibility "Lefekvés: hány perccel korábban". | `bedtimeMinutesBefore` | on | ios/Boop/Emlekeztetok/EmlekeztetokPage.swift:140,185-190; ios/BoopKit/Sources/BoopCore/Reminders/BoopReminderSettings.swift:23 | 30→35 moves the ring time 5 min earlier |
| ALV-132 | Row "Zárjuk le a napot": lead before bed | Close reminder: "lefekvés előtt {n} perccel", range 15–180 step 5, default 75, toggle default on; counts back from the bedtime target (21:30 without a target; a target after midnight rings the evening before). Tied to sleep only through the target (belongs to check-in/Este scope). | `closeEnabled`, `closeMinutesBeforeBed`; `RitmusReminders.closeTime` | no target → 21:30 | ios/Boop/Emlekeztetok/EmlekeztetokPage.swift:135-138; ios/Boop/Ritmus/RitmusReminders.swift:172-176 | Target 22:45, lead 75 → 21:30 |

## Sleep data from HealthKit (night pipeline)
No UI of its own except the connect steps. Runs inside `HealthSync` (foreground on activation when the last run is older than 10 min, manual refresh, HealthKit background wake). Read-only HealthKit.

| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-140 | HealthKit read type | `HKCategoryType(.sleepAnalysis)` is a read type; stage map: inBed, awake, asleepCore→core, asleepDeep→deep, asleepREM→rem, asleepUnspecified; other values dropped. A sample keeps source name, bundle id and device model. | HealthKit | not authorised → no nights | ios/BoopKit/Sources/BoopCore/Health/HealthKitReader.swift:29,49-80; ios/BoopKit/Sources/BoopCore/Health/HealthReader.swift:3-20 | - |
| ALV-141 | Session split | Per source, asleep samples (core/deep/rem/unspecified) sorted by start; a new session starts when the gap to the latest end so far is **> 90 min**. | pure | - | ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:133-148 | A gap of exactly 90 min stays one session |
| ALV-142 | Nap rule | A session whose wake-up hour is 14:00–17:59 local is dropped. | pure | - | ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:25-26 | Session ending 15:30 is not sent |
| ALV-143 | One night per wake day | Night date = local wake-up day; several sessions on one day: lowest source rank wins (0 Apple Watch = bundle `com.apple.health…` and device containing "watch"; 1 Oura/Ultrahuman/RingConn; 2 Sleep Cycle; 3 other), then most staged minutes (deep+REM+core), then most asleep minutes. | pure | - | ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:20-36,43-70 | Watch night beats a longer phone-app night |
| ALV-144 | Night payload | externalId `hk-night-<wake day>`, date, bedtime/wakeup HH:mm local, durationH = asleep minutes/60 rounded to 2 decimals, inBedMin (only when inBed samples exist), awakeMin, lightMin (core+unspecified), remMin, deepMin, hypnogram, sourceApp (name ≤ 80 chars), sleepingHr (rounded mean HR over the asleep intervals, from a Health statistics query). Samples clipped to [bed, wake]. | `Components.Schemas.SleepNightIn` | - | ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:92-103; ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift:180-186 | Fixture samples give these exact fields |
| ALV-145 | Hypnogram encoding | One letter per bucket from bedtime: the stage covering most of the bucket (D deep, R REM, L core/unspecified, A awake or nothing recorded); bucket starts at 5 min and grows in 5 min steps until ≤ 200 letters; none when span < 5 min. | `Hypnogram(bucketMin, stages)` | - | ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:105-131 | 8 h → bucket 5 → 96 letters |
| ALV-146 | Upload | `POST /api/wearable/sleep-nights` (`ingestSleepNights`) in batches of 30 nights (a deletion-window rebuild goes in one call of up to 100 with `windowFrom`/`windowTo`); the anchor moves only after all batches are acknowledged. | `POST /api/wearable/sleep-nights`; UserDefaults `boop.health.anchor.<user>.sleep` | server/offline error keeps old anchor | ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift:161-236 | 5xx leaves the anchor unchanged |
| ALV-147 | When nights are rebuilt | Anchored read of sleep analysis from 60 days back −18 h: no anchor → rebuild from the regular window (first run 60 days, afterwards last synced day −2); any deleted sample → rebuild the whole 60-day window with `windowFrom/To` so the server drops vanished nights (limitation: a window with zero nights cannot be sent); added samples → from the earliest added day (not earlier than 60 days); no change → nights skipped. Nights waking before the window start are not re-sent. | HealthKit anchored query | - | ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift:160-187 | - |
| ALV-148 | Triggers | App becomes active and last run older than 10 min (`HealthLink.debounce`); manual `syncNow`; HealthKit background delivery for sleep with immediate frequency, ~25 s budget, skipped on a locked phone; runs never overlap. After a foreground run that sent ≥1 night/day/workout the brief is reloaded. | HealthKit observers | locked phone | ios/Boop/RootView.swift:246-256; ios/Boop/Connect/HealthLink.swift:22-65; ios/BoopKit/Sources/BoopCore/Health/HealthBackground.swift:5-70; ios/Boop/Nap/NapView.swift:123-127,265-268 | Active after 11 min triggers a sync |
| ALV-149 | Snapshot sleep minutes | The check-in snapshot's `sleepMinutes` = round(durationH×60) of the night dated today (rebuilt from the last Health samples); failed read or none → nil. | `SnapshotBuilder` | - | ios/BoopKit/Sources/BoopCore/Ritmus/SnapshotBuilder.swift:69-71 | - |
| ALV-150 | Connect step "Kössük össze" | Row "Apple Egészség" with tag "alvás, mozgás, pulzus"; button "Engedélyezem" (requests HealthKit read, then continues), "Most kihagyom". iPhone usage text: "A Boop az alvásodból, a mozgásodból, a pulzusodból, a testsúlyodból és a hangulatodból mondja meg, milyen napod lesz." | HealthKit authorisation | busy | ios/Boop/Connect/PermissionsStep.swift:13-15; ios/Boop.xcodeproj/project.pbxproj:229 | - |
| ALV-151 | Backfill step "Behúzom az elmúlt 60 napot" | Progress percent and "N éjszaka · N nap · N edzés" (or "Éjszakák · napok · edzések" before counts); done / failed states. | `HealthSync.pending` | running, done, failed | ios/Boop/Connect/BackfillStep.swift:11-69 | - |
| ALV-152 | Learning copy by nights | "{n} éjszakát látok, {needed} kell, hogy pontos legyek…" and orb caption "éjszaka" (needed = `NapEmptyState.nightsNeeded`). | `HealthSync.totals.nights` | learning | ios/Boop/Nap/NapView.swift:289-290 | - |

## Sleep shown elsewhere in the app
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-160 | Mai tiles (Alvás) | "ALVÁSIDŐ" ({h}ó {m}p, sub "bed – wake"), "MÉLYALVÁS" (sub "a legpihentetőbb szakasz" / "mint általában" / "{±n} p az átlaghoz", orb level deep/120 clamped 0–1), "ELALVÁS" (bedtime, sub "ekkor aludtál el"); a tile with a missing number is left out. Builder for the hero; not used in the room. | `TileInputs`, `Brief.day.sleep` | missing | ios/Boop/Nap/MaiTiles.swift:52-72 | `maiTiles(.alvas, inputs)` with no night returns [] |
| ALV-161 | "Boop mondja" links | Brief lines with link `sleep` are bold, dotted-underlined; tap opens the sleep sheet. | `Brief.brief [text, link]` | - | ios/Boop/Nap/MaiPath.swift:286-311; ios/BoopKit/Sources/BoopCore/Morning/Brief.swift:15-16 | Tap phrase: sheet opens |
| ALV-162 | Ma timeline station taps | Station ids sleep, wake, bedtime, wind… open the Alvás room. | → area Alvás room | - | ios/Boop/Nap/MaPhases.swift:120-131 | Tap "Lefekvés" station: room opens |
| ALV-163 | Day-curve pins | Wake-up pin "{wakeup} · {h} alvás" or "Ekkor keltél."; bedtime pin "{target}-kor ágyban — ennyi alvás hozza a holnapi formádat." (moon glyph, label "alvás"). | `DayMoments` | - | ios/BoopKit/Sources/BoopCore/Morning/DayMoments.swift:72-98 | - |
| ALV-164 | Day plan / close goals | Plan row "Lefekvés" (sub "7 és fél óra alvásért") and close goal "Lefekvés {target}" (met unknown). | `DayPlan` | no target → absent | ios/BoopKit/Sources/BoopCore/Morning/DayPlan.swift:97-120 | - |
| ALV-165 | Close page line | Evening close shows "{HH:mm}-kor szólok a lefekvés miatt" (bedtime ring time, 30 min lead) when a target exists. | `BedtimeTime.trigger` | no target → none | ios/Boop/Ritmus/EsteFlow.swift:150-153 | Target 23:00 → "22:30-kor szólok a lefekvés miatt" |
| ALV-166 | Expert voice | The "miért?" page of a session-move proposal has an "Alvás" voice (`tonightTip`) and the fact "alvás az éjjel" when the sleep score exists. | `Brief.tonightTip` | - | ios/BoopKit/Sources/BoopCore/Morning/Proposals.swift:69-75 | - |
| ALV-167 | Boop chat chip | Server chip with key "sleep": moon glyph, headline "Alvás {value}". | server chip | - | ios/Boop/BoopChat/BoopTabView.swift:15-27 | - |
| ALV-168 | Home ring orb | Alvás orb: number = `maiCopy.miniValue` (score, "–" if none), level = score/100 (min 0.08, 0.12 without); tap opens the room. | `Brief.metrics[alvas]` | no score | ios/Boop/Kezdolap/Area.swift:96-124,13-40; ios/Boop/Kezdolap/KezdolapView.swift:329-345 | Ring orb shows score |
| ALV-169 | Wall area colour | Wall cards of area "alvas" use the Alvás colour world; no sleep wall candidate exists (only an observation card). | `WallSources.alvas` | - | ios/Boop/Nap/MaWall.swift:314; ios/BoopKit/Sources/BoopCore/Morning/WallSources.swift:13,74-90 | - |
| ALV-170 | Widget bedtime station | The widget's "bedtime" station maps to the Alvás sky. | `WidgetSnapshotBuilder` | - | ios/BoopKit/Sources/BoopCore/Morning/WidgetSnapshotBuilder.swift:35-41 | - |
| ALV-171 | Sleep in experiments (Évad) | Évad's experiment logic names sleep as a metric; owned by the Évad area, only linked here. | `EvadExperimentLogic` | - | ios/BoopKit/Sources/BoopCore/Evad/EvadExperimentLogic.swift:1 | see Unclear |

## Other areas served by `AreaRoom.swift` (not in the six areas, no detail)
| ID | Element | Behaviour and rules | Data · endpoint | States | Source | Parity check |
|---|---|---|---|---|---|---|
| ALV-190 | Pulzus / Energia tabs | Not in the six areas here: covered by CHK (Energia). | - | - | ios/Boop/Nap/AreaRoom.swift:31-33 | - |
| ALV-191 | Forma (tabs Ma, Mi hat rá) | Not in the six areas. | - | - | ios/Boop/Nap/AreaRoom.swift:39-40 | - |
| ALV-192 | Pénz (Ma, Pénzem, Költés, Gyakorlás) | Not in the six areas (planned-text tabs). | - | - | ios/Boop/Nap/AreaRoom.swift:45-46 | - |
| ALV-193 | Levél, Súly, Évad, Sport, Étel, Edzés tab sets | Not in the six areas (declared in `areaTabs`, served by their own rooms in `NapView`). | - | - | ios/Boop/Nap/AreaRoom.swift:34-54 | - |

## Links to other areas
| ID | From | To | What is passed |
|---|---|---|---|
| ALV-L01 | Alvás bottom-bar "Boop" item and every ask row | Boop chat | `openDestination(.chat)`, no payload |
| ALV-L02 | Door "Pulzus" | Energia room | `ctx.drill(.pulzus)` |
| ALV-L03 | "+" capture door "Alvás" | SleepLogSheet | `QuickLog.sleep` |
| ALV-L04 | Toast action "Beállítások" | iOS Settings | `UIApplication.openSettingsURLString` |
| ALV-L05 | Emlékeztetők toggles | BedtimeReminder refresh | settings change → `BedtimeRefreshKey` |
| ALV-L06 | Forma "MI HAT RÁ MA" row | Alvás room | `ctx.drill(.alvas)` |
| ALV-L07 | Ma timeline station / "Boop mondja" link `boop://sleep` | Alvás room / SleepSheet | station id / `Brief.Link.sleep` |
| ALV-L08 | Close page (Este) | bedtime line | `bedtimeTarget` from the brief |

## File map
| File | Covered by |
|---|---|
| ios/Boop/Nap/AreaRoom.swift | ALV-001…070, 190-193 |
| ios/Boop/Nap/AreaData.swift | ALV-040, 050 (drill days, week label, texts) |
| ios/Boop/Nap/DetailSheet.swift | ALV-080…090 |
| ios/Boop/Nap/PulseSheet.swift | not Alvás: Energia's heart sheet (see CHK) |
| ios/Boop/Nap/SleepSheet.swift | ALV-080…089 |
| ios/Boop/Nap/BedtimeReminder.swift | ALV-120…129 |
| ios/Boop/Nap/MaiTiles.swift | ALV-160 |
| ios/Boop/Nap/MaiPath.swift | ALV-061…069, 161 |
| ios/Boop/Nap/MaiMode.swift | ALV-066, 121, 124 |
| ios/Boop/Nap/MaiView.swift | ALV-004, 029, 111, 122 |
| ios/Boop/Nap/NapView.swift | ALV-021, 081, 148, 152 |
| ios/Boop/Nap/MaPhases.swift | ALV-162 |
| ios/Boop/Nap/LensActionRow.swift | ALV-005, 129 |
| ios/Boop/Capture/QuickSheets.swift | ALV-101…109 (the other sheets in the file are not Alvás) |
| ios/Boop/Capture/WhenRow.swift | ALV-106 |
| ios/Boop/Capture/CaptureSheet.swift | ALV-100 |
| ios/Boop/Shell/ShellView.swift | ALV-L03 |
| ios/Boop/Emlekeztetok/EmlekeztetokPage.swift | ALV-130…132 |
| ios/Boop/Ritmus/RitmusEnvironment.swift | ALV-109 |
| ios/Boop/Ritmus/EsteFlow.swift | ALV-165 |
| ios/Boop/Connect/PermissionsStep.swift, BackfillStep.swift, HealthLink.swift | ALV-148, 150, 151 |
| ios/Boop/RootView.swift | ALV-148 (sync triggers) |
| ios/Boop/Kezdolap/Area.swift, KezdolapView.swift | ALV-168 |
| ios/Boop/BoopApp.swift | ALV-126 |
| ios/Boop/BoopChat/BoopTabView.swift | ALV-167 |
| ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift | ALV-141…145 |
| ios/BoopKit/Sources/BoopCore/Health/HealthKitReader.swift, HealthReader.swift | ALV-140 |
| ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift | ALV-144, 146, 147 |
| ios/BoopKit/Sources/BoopCore/Health/HealthBackground.swift | ALV-148 |
| ios/BoopKit/Sources/BoopCore/Morning/{Brief,PathBuilder,Lens,DayPlan,DayMoments,Proposals,WallSources,WidgetSnapshotBuilder,OrbScore}.swift | ALV-003, 061-066, 129, 163, 164, 166, 169, 170 |
| ios/BoopKit/Sources/BoopCore/Ritmus/{RitmusPayloads,RitmusClient,Outbox,SnapshotBuilder}.swift | ALV-104, 109, 110, 149 |
| ios/BoopKit/Sources/BoopCore/When/When.swift | ALV-106, 107 |
| ios/BoopKit/Sources/BoopCore/Reminders/BoopReminderSettings.swift | ALV-125, 130, 131 |
| ios/BoopKit/Sources/BoopDesign/Napkelte/{Area,AreaBlocks,Charts,Frames,When,Train,DayPath}.swift | shared kit pieces used by ALV-007, 025, 040, 087, 088, 106 |
| ios/Boop/Nap/{DayCapacity,DaySheet,MaWall,NapRoom,ObservationStack,ProposalDesk,SessionMove,WallNotifier,MaRitmus}.swift | no sleep behaviour beyond what is listed (day sheet, wall, capacity belong to other areas) |

## Unclear
- Sleep log endpoint: the client doc comment says `POST /api/sleep/logs`, but the OpenAPI operation `logSleep` sits at `POST /api/biometrics/sleep` in `api/openapi.yml`. Rows use the OpenAPI path; the Swift code only names the operation.
- ALV-031: `MaiView` renders a ring-opened room without a NavigationStack (`if let initialRoom, let onHome { drill(initialRoom, ctx) }`), while the door calls `openRoom` which only appends to `path`. Whether the "Pulzus" door does anything visible in a ring-opened Alvás room could not be settled from code alone.
- ALV-171: Évad's experiment layer mentions sleep metrics; not opened in detail (Évad is another area).
- PulseSheet (Energia's heart sheet) lives in the Nap folder; it belongs to the Energia scope (CHK), not here.
- Server side of the manual night (`SleepNightMerge`: a Health-measured night keeps its data and only the rating is taken) and the server rules for `totalMin`, `deepSleepWeek`, the Alvás score and `bedtimeTarget` are not in the iOS snapshot.
