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
