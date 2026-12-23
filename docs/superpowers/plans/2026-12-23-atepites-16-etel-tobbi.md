# Átépítés 16 — Étel · többi (`mezo-r36n9.421.62`)

**Goal:** the food-setting sheets that can still be opened wear Atlas · Porcelán behind `PorcelanLook.on`; nothing they
do changes.

## Scope, from today's code

| Part | State | This run |
|---|---|---|
| `DietSettingsSheet` „Kaja beállítások" | opened from Testadatok | `PDietSheet` |
| `RhythmSheet` „Koffein-stop" / „Napi ritmus" | opened from Testadatok | `PRhythmSheet` |
| Glucose card, drawer, day curve | rebuilt by rows 12 and 14 | — |
| Ticking supplements taken | rebuilt by row 1 (`PSupplementsSheet`) | — |
| `SensitivitySheet`, `SupplementEditSheet`, `SkipSheet` (skip, undo, kímélő), `EtelSettingsList` | no door in either look since 2026-12-07 (`EtelRoom`, spec `2026-12-07-boop-kaja-design.md` §7) | left out; the chat cards do these (`propose_supplement`, food settings, skip meal, kímélő) |

**Entries:** the two rows of the Testadatok food tray are the only ones (`PTestadatokPage.sheetView`). The Étel page, the
drawer, settings, reminders and the chat open neither sheet.

## Parity (34 rows)

**Elöl (30).** *Kaja beállítások:* today's kcal; three macros in grams; their three shares; the status line (live ·
preview · counting); „nincs aktív célod" sentence; preview failed + retry; split does not add up; split name; the
Rutin's g/kg; why it is set in the Rutin; the door to the Rutin's step; the seven presets; three custom shares; the sum
problem; the „fehérje-cél védett" note; three protein tiers; their explanation; water; fibre; save; the save's answer;
close; loading; load error + retry; signed-out. *Koffein-stop:* the time; its explanation; save, answer and close;
meals per day (Rutin off); loading and load error.

**Ajtó mögött (0).**

**Elhagynám (4).**
1. Meals per day on „Koffein-stop" with the Rutin on: read-only there, the Rutin sets it.
2. Its two sentences („A Rutinban módosítod.", „Ennyi ablakra osztom a napot…") in the same case.
3. „A Mai sor" in the caffeine sentence: there is no such row any more.
4. The second „A Rutinban módosítod" button: the split and the protein open the same step, so they are one card.

## Differences he sees

Order carbohydrate, protein, fat (#303) · water in litres, same 100 ml step · the shares as one bar · the caffeine time
on a wheel in a shorter sheet · a split that does not add up says so instead of „Számolom…" over old numbers.

## Added at the look round (owner, 2026-12-23): the wizard's ratio step

He opened it from „Kaja beállítások" and asked for: the list first; the ring with the macros over „Tovább", in sight
while scrolling; no grams on the cards, the coloured bars stay; title „Milyen arányokat szeretnél megcélozni?"; no
„Étel" label and no line under the title. Both looks (`PRVMacroRing`, `RTAranyRing`). The reason for the recommended
style, which stood under the title in the new look, moved into the recommended card, where the old look has it.

## New patterns

`PDietMacroBar` (one bar cut by share, the percent in the piece) and `PFoodScaleGroup` (picture + name over a ruler).

## Kész, ha…

- [x] Every row above reachable, with a still or a test; the four dropped rows OK'd by the owner („Mehet", 2026-12-23)
- [x] Save (closes, says so), close without saving (no question, as today), failed save keeps the draft, load error, preview
      error, no goal, Rutin on and off: seen in the simulator. Offline is the failed-save path; the loading bones are
      checked in the code only (they show for less than half a second)
- [x] Both Testadatok rows open the new sheets with the switch on; switch off: the old sheets, unchanged
- [x] Light, dark, largest text, smallest iPhone; the number keyboard on the ratio step; VoiceOver labels read from the
      accessibility tree (not walked with VoiceOver on a phone). Reduce Motion: the sheets have no motion of their own,
      the ring's is off by code
- [x] `elso-valtozat.md` §3 ticked on both sheets
- [x] App tests on the merged base: 1440 passed in one run without `EsteFlowTests`, whose 24 passed alone (its known ordering
      race, `mezo-r36n9.501`, stopped two full runs); BoopKit tests with one timing miss under load that passed alone twice
      (`LearningPauseTests`); codemap, docs lint; fresh-context review: no blocker, its findings fixed or answered below
- [x] Books updated, merged and pushed; the phone install stays with the coordinator

**After the review:** the three rulers are one adjustable element for VoiceOver (`PFoodScale`); „Koffein-stop" stands over
the time wheel when the sheet is „Napi ritmus"; the protein-level note is today's sentence word for word; the protein
amount of „Egyéni" stays in one line on the smallest iPhone. Kept: the ring stays while he types the fat share (the
number is in full sight on the smallest iPhone), and its card is raised (he saw it so).

## Amire most adsz engedélyt

Merge to main and push; the small edit in Testadatok's file (two sheets and a review hook) and the sample-data hook in
`PreviewTransport.swift`; the ratio step of the Rutin wizard in both looks; the four dropped rows. No picture spend (0 USD), no server or data change, no phone install.
