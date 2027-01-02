# Képjegyzék — every character, icon and object made for Atlas · Porcelán

> The index a rebuild run picks from **before** it draws or generates anything. State of 2026-12-18:
> **183 character pictures, 50 icons, 11 objects, 3 body maps** (247 image sets in `ios/Boop/Assets.xcassets/Porcelan/`).
> Until the *Alap* run lands they exist only on `origin/spike/atlas-karakterkepek`. The long form with where each one
> shows: `docs/superpowers/research/atlas-porcelan/07-karakterkepek.md`; how each was made:
> `docs/superpowers/research/atlas-porcelan/assets/MANIFEST.md`. A run that adds a picture adds its line here.

## 1. How each kind is used

| Kind | Catalog name | In code | Never |
|---|---|---|---|
| **Character scene** | `pc-fig-<scene>` (+ `-pislog`, `-ragyog` motion stills) | `PCSceneCard(hue:scene:…)` for the page's lead card, `PCFigureView` elsewhere; the name comes from `PCFigure.name(scene)`; the picture is drawn by `PCFigureImage`, which adds the blink and the ring glow | `Image("pc-fig-…")` written by hand; a picture chosen by the profile's sex |
| **Icon** | `pc-ico-<key>` | `PCSymbol("<system symbol name>")` wherever a symbol would stand. It shows the clay picture when `PCIconSet.keys` knows the symbol, else the drawn symbol | `Image(systemName:)` in a Porcelán screen for a symbol the set knows |
| **Object** | `pc-obj-<thing>` | `PCObject("pc-obj-…", fallback: "<symbol>", hue:, size:, plinth:)`: the stand-in where a scene has no picture, and the small hero of a tile | a new object where an icon or a scene already says it |
| **Body map** | `pc-body-male` / `-female` / `-neutral` | the Test page's figure; muscles and readings are drawn over it natively | generating a body picture as data |

Choosing a scene from data is already written: `TrainScene` (a gym day from its exercises' muscles, a sport from its
kind, with the stand-ins) and `PCCheckinScene` (a check-in question's low / middle / high picture). Use them; do not
write a second chooser.

## 2. Character scenes (102 pictures of Atlas, one for everyone; owner 2026-12-31, `mezo-r36n9.611`)

| Group | Scene keys |
|---|---|
| Main pages | `reggel` `este` `etel` `iras` `test` `piheno` |
| Gym days | `vall` `hat` `mell` `lab` `far` `kar` `torzs` `ugras` `suly` (whole body, also the stand-in) `kesz` `terem` `szunet` `rekord` |
| Sports | `roplabda` `futas` `joga` `tura` `bicikli` `uszas` `foci` `kosar` `tenisz` `trx` `cross` `sport` (stand-in: tying a shoe) |
| Body data, scores | `merleg` `meres` `alvas` `ebredes` `regen` `terheles` `eletmod` `cel` |
| Food | `etkezik` `fozes` `bevasarlas` `kamra` `recept` `foto` `alma` `seta` `viz` `kave` `kiegeszito` |
| Experts (row 4, 2026-12-21) | `kiserlet` (studies a small flask, a notebook at the chest) `joslat` (looks into a crystal ball) `velemeny` (listens, hand at the chin) — the Kísérletek, Jóslatok and Vélemények rólad pages |
| Planning, chat, celebration | `tervez` `naptar` `szokas` `beszelget` `profil` `osszekotes` `kihagy` `nincsnet` `siker` `udvozles` |
| Check-in | `ci-<question>-1/2/3`: low, middle and high third for 15 questions (32 scenes; where a third has no picture the nearest one stands in) |
| Full-screen show pages (`PCShowPage`, `pc-ind-<key>`, 1320 × 2351) | `hajnal` `osszerak` `emlek` `beszel` (Indulás, row 30) · `rutin` the Rutin wizard's opening page, setting stepping stones toward a flag · `ismer` „Már ismerlek egy kicsit", sitting on a pebble beside the pearl orb with a tape, a scale and a flame (row 28, round f28, 2026-12-22) · `konyha` the Rutin wizard's Étel show page, at a porcelain kitchen counter on a meadow, finishing a plate (row 28b, round f28b, 2026-12-23) |

Already placed by the picture round (see `07-karakterkepek.md` §2): sign-in and first run, Ma and its sheets, the
three score pages, Alvás, the quick loggers, check-in and the evening close, Étel and its subpages, Napló and A heted,
Edzés (day card, briefing, rest, summary, mesocycles, new block, custom workout, exercise finder, daily movement),
Sport, Test (Testadatok, Súly, Heti tanulás), Rutin, Szokások, „Így ismerlek", the chat's empty page, Keretem (`tervez`) and the tier chooser (`cel`) (row 7).
**Deliberately no character:** sets during a workout and the exercise video, small number editors, the first page of
the workout's closing, the Rutin's question steps, a meal / recipe / pantry item page (the food photo is the picture),
the experts themselves (each has its own clay face; their three pages do have scenes, row 4), hidden areas.

**Widgets and the live card (row 31, 2026-12-25).** The widget extension cannot read the app's catalog, and a widget
draws nothing when a picture is too large for its memory budget. So `ios/BoopWidgets/Assets.xcassets` holds its own
downscaled copies, made with `sips -Z`: the icons `etel` `edzes` `bed` `moon` `sun` `bell` `pills` `clock` at 132 px and
the scenes `etkezik` `suly` `alvas` `este` `piheno` `reggel` at 420 px (no motion stills: a widget is a still picture). `PWKind`
(`ios/BoopLive/Porcelan/PWidgetParts.swift`) maps a thing to its icon and scene. When a source picture is regenerated,
copy it again; a new kind needs its copy there, no project-file edit (the folder is synchronised).

## 3. Icons (54, matte clay in the character's own colours)

One family: sculpted matte clay, dusty denim blue, cream, sand and a little peach, the same light as the character.
They replaced the two earlier glossy icons (`flame`, `heart`) under the same names.

| Area | Keys (`pc-ico-<key>`) and what they are |
|---|---|
| Bottom bar | `sun` Ma · `etel` cutlery · `naplo` journal · `edzes` dumbbell · `test` bust |
| Day and time | `horizon` morning sun · `sun` midday · `haze` afternoon sun behind a cloud · `moon` · `calendar` · `clock` (also timer, stopwatch, hourglass) |
| Body | `heart` · `pulse` · `scale` · `thermometer` · `tape` (ruler) · `lungs` · `watch` · `bed` |
| Food and drink | `flame` (kcal) · `bolt` (energy) · `leaf` · `drop` (water) · `mug` · `wine` (glass) · `pills` · `basket` (cart) · `jar` (pantry) · `camera` |
| Movement | `run` (running shoe) · `walk` (footprints) · `kettlebell` (strength figure) · `volleyball` · `whistle` (court) · `flag` · `trophy` · `medal` · `target` · `stack` |
| Other | `star` · `sparkle` · `bell` · `gear` · `lock` · `chat` (bubble) · `clipboard` (list, checklist) · `tudas` (open book) · `brain` · `chart` |
| Macros (row 12, 2026-12-19) | `protein` chicken drumstick · `carbs` round loaf · `fat` half avocado — shown by name through `PEtelMacroIcon` (meal rows, macro tiles, search rows), with `flame` for energy; they stand for no system symbol, so `bolt`, `leaf` and `drop` keep their own meaning elsewhere |
| Sending (row 2, 2026-12-19) | `gallery` stack of photo prints (Galéria) · `file` a sheet with a folded corner (a file, `doc.text.fill`) |
| Szakértők (row 4, 2026-12-21) | `szakertok` three busts (the Ma card) · `kiserlet` a flask · `joslat` a crystal ball on a stand · `velemeny` two speech bubbles — the area's doors, shown by name through `PSzkIcon` (no system symbol, so `PCIconSet.keys` is untouched); the experts' own faces stay the existing icons (`PSzk.symbol`) |
| Credit (row 7, 2026-12-19) | no new key: `PKredit.symbol` (`ios/Boop/Porcelan/Kredit/PKreditParts.swift`) gives the credit features and the day's earnable items their existing icons (`brain`, `chat`, `sparkle`, `sun`, `calendar`, `horizon`, `moon`, `clipboard`, `etel`, `edzes`, `star`); the mail item's envelope stays drawn |
| Score tiles (row 14, 2026-12-22) | no new key: `PEOScoreTiles.picture` (`ios/Boop/Porcelan/EtelOldalak/PEOParts.swift`) gives each part of the food score an existing icon: `chart` macros · `kiserlet` processing · `heart` salt and sugar · `jar` fibre · `fat` fat quality · `leaf` plants · `bolt` energy density · `sun` the day · `etel` portion. `heart`, `jar` and `kiserlet` are the nearest fit, not their own picture |
| Habit wizard (row 29b, 2026-12-22) | `fogkefe` toothbrush · `telefon` phone · `okol` raised fist · `tukor` hand mirror · `ruha` folded clothes — the wizard's anchors, ideas and celebrations; they have system symbols in `PCIconSet.keys` |

Which system symbols each key stands for is the table `PCIconSet.keys` in
`ios/BoopKit/Sources/BoopDesign/Porcelan/PCIcons.swift` (it mirrors the `symbols` lists of
`assets/prompts/icons.json`).

**What stays a drawn symbol, on purpose:** every control (arrows and chevrons, ticks, plus, close, pencil, trash,
magnifier, microphone, swap, undo), the percent sign, and any symbol standing smaller than a 15-point letter (the
picture would be a blob; `PCSymbol` falls back by itself). Also outside the set: menus and system sheets
(`Label(systemImage:)`), widgets, the Watch. An unselected tab's picture is fainter, not grey. `-pcIcons NO` shows the
drawn symbols for comparison.

**Emlékeztetők (row 32, 2026-12-27, `mezo-r36n9.421.78`).** No new picture, 0 USD. `alarm.fill` now maps to the clay clock (`PCIconSet.keys`): the clock is an ébresztő, the clay bell an értesítés, the pills a supplement group's reminder, in every row and in the lead card. Scenes: `ebredes` on the page, `naptar` on its sheets (both existed). The „Tudnivalók” rows use bell · calendar · the plain „i”.

## 4. Objects (11)

`pc-obj-reggel` · `pc-obj-tegnap` · `pc-obj-etel` · `pc-obj-naplo` · `pc-obj-edzes` · `pc-obj-sport` · `pc-obj-futas` ·
`pc-obj-ropi` · `pc-obj-sleep` · `pc-obj-water` · `pc-obj-test`. They are the older glazed-porcelain family: today the
stand-in where a scene has no picture and the small hero of a few tiles. Do not add to this family; a new small thing is
an **icon**, a new moment is a **scene**.

## 5. When a run needs a picture, in this order

1. **A scene or icon that exists** (§2, §3). Most subpages are already covered: look in `07-karakterkepek.md` §2 for
   the screen first.
2. **A symbol the set does not know, whose meaning an existing icon has**: add the symbol name to `PCIconSet.keys` and
   to that icon's `symbols` list in `icons.json`. No picture is made, nothing is spent.
3. **A new icon**: a line in `assets/prompts/icons.json` (say what the subject is first, then the shared `_style`
   sentence: a style that starts with „A small icon object …" is drawn as a second object), `scripts/icons.py
   <round> <cap> <key>` writes the batch, `fal.mjs plan` then `run`, `scripts/cut-ico.sh <raw> <key>` cuts it
   (`FILL=1` for a pale area closed in by the object). About 1 cent a picture; put it next to five existing icons at
   tab size and at row size before keeping it.
4. **A new scene**: add it to `assets/scripts/atlas-set.py` (what Atlas does to help, never the activity itself; eyes on
   the user or on what he holds), then `atlas-set.py scenes <tag> <key>` → `fal.mjs plan` / `run` → look at it → add it
   to `manifest/atlas-set.json` → `atlas-set.py motion <tag> pislog <key>` (and `ragyog` where he speaks to the user)
   → `atlas-cut.py <lift binary> <work dir> <key>`, which tones it, cuts it, gives a glow still its coloured halo (`atlas_glow.py`) and writes the catalog entries. 3 cents a
   picture, 6 for a full-screen one; each motion still costs the same again.

Money and the key: SKILL.md §7.4–§7.5. Spent so far on all pictures: the exact sum is `assets/manifest/ledger.json` (`node scripts/fal.mjs ledger`); the Atlas set (round `a1`) had its own 9 USD approval on 2027-01-02.

## 6. Open, the owner has not looked through everything

The icon round changed 127 places and the session saw the main pages and about twenty subpages; an icon may sit oddly
on a rarely opened sheet. A run that meets one shows it in its look round instead of silently swapping it.
