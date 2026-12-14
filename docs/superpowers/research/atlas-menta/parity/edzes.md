# Parity — Edzés (MentaEdzesFace)

Drop-in for `EdzesFulView(model:actions:)`; the room keeps the one `EdzesStore`, player, Live Activity, covers.

| Function (audit) | Where now |
|---|---|
| Week strip + pickDay | Shared header strip (`MentaDay`); `.onChange(of: day.pickedKey, initial: true)` -> `actions.pickDay(day.key)`. Own strip removed. Week columns in "A heted" also pick via `day.pick(key:)` |
| Calendar button | `MTPage` calendar sheet (marks = week gym/sport marks from the model). `actions.calendar` is NOT called (room's `VKCalendarSheet` not shown; its wider marks/movement days are lost, see gaps) |
| Hero / today card, 10 kinds | `MTHero` with object by kind (dumbbell, stopwatch, kettlebell, medal, mat, sneakers, clipboard, hourglass, calendar); loading = `MTSkeletonSlab`; unreachable = `MTProblem(.offline)` |
| start / resume / result | primary `MTPill` Indítom / Folytatom / Megnézem az eredményt |
| Facts, focus, badge, progress | chips, hero text, eyebrow, `MTBar` |
| otherDay / takeToday / movement | soft/quiet pills in hero; otherDay + movement also in doors |
| openMezo / buildOrStart | Mezociklus block (row + week columns) / empty block with build pill (Rutin wording kept) |
| Egyedi edzés / Egyedi sport | doors rows (`customWorkout`, `customSport`) |
| Load dials (Kardió, Izom) | two metric tiles + "Terhelés a héten" fold with bands (calibrating = "–", "Tanulom") |
| Sport slide, Részletek, Rögzítés | Sport tile (-> openSport), "Sport a héten" rows, `openSport`, `logSport` pill |
| Muscle bars (8 groups) | `MTBar` per muscle with gym/sport share; no body figure; empty text kept |
| openSettings (Mi van a termemben) | doors row |
| ageText | `MTProblem(.notice)` (room currently passes nil) |
| openScore | unused in the old face too |

Redesigned flow: the selected day's card (hero) + doors; no exercise/set lists exist in the model, so no workout preview. Más nap / egyedi edzés start the room's existing sheet/page.

## Checked in Simulator
See shots/edzes (launch args below). Unchecked items are listed at the end of the report in the shots section.

## Gaps
- Room's calendar (with movement-day marks) unreachable; header calendar used. `actions.calendar` unused.
- Fixture mode (`-edzesFul v`) swaps the model inside my face (DEBUG); actions are the room's.

## States checked (launch args, all `-mtab edzes`)
- `-edzesFul active` light/dark top + scrolled (`-mtScrollY 900|1500`), `-edzesFul running`, `-edzesFul rest`, `-edzesFul none` (dark), and the real preview model (no `-edzesFul`, `light-live.png`).
- Not checked: other kinds (done/past/future/potlas/sport/unreachable/loading) — code paths only; calendar sheet; taps (cannot tap). The last two string edits (section line, `.none` lead) were made after the final build and not re-run.

## Text cut (2026-12-14)

| Words removed | What says it now (visual) | Where the words live (VoiceOver) |
|---|---|---|
| „MAI EDZÉS” in the eyebrow (workout day) | the lead „Mai edzés,” alone; eyebrow keeps „3. HÉT · 2. NAP” | the lead |
| chip words „kezdés”, „gyakorlat”, „kb. hossz” | icon + value chips („17:30”, „62 perc”, „6”) | each chip: „17:30 kezdés” etc. |
| „Sávban / Magas / Alacsony” under Kardió, Izom | `MTGauge` against the model's own band (low–high, scale 0–top), colour sky/leaf/peach | the model's `accessibility` text; calibrating keeps the short „Tanulom” chip |
| „a héten” under Sport | done/planned segments (sky = done) | „A héten N a(z) M sportból megvolt” |
| „koppints egy napra a részletekért”, „terem és sport együtt, ezen a héten”, „Kardió és izom a korábbi hetek sávjához mérve”, „N / M alkalom” | dropped (the blocks explain themselves) | — |
| „Sávban · optimális sáv: 300–400” in the load fold | `MTGauge` with the band marked | „Kardió 342, Sávban, optimális sáv … között” |
| per-muscle „terem 100 % · sport 0 %” | `MTSplitBar` (leaf gym / sky sport) inside the load bar, one legend (terem · sport) at the top | the muscle's `accessibility` text |
| „Megvolt / Tervezett” chip on sport rows | `MTStateMark` (check / clock) | mark label |
| door sub-lines (6 rows) | dropped; titles stay | — |

Buttons that became icons: „Másik nap” → `calendar` icon pill (label „Másik nap”); „Sport rögzítése” → `plus` icon pill (label kept for VoiceOver); „Indítom” gained `play.fill` but keeps its one word (primary pill). Kept on purpose: week legend words (colours are not self-evident), „Most: <phase>”, „Aznapi mozgás” and „Mégis a mai napot csinálom” pills, „Részletek” link (kit section head only offers text), all empty/offline texts.
