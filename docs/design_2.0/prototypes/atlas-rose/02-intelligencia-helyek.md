# ATLAS Rosé — reserved places for the Intelligence programme

> Design experiment `mezo-r36n9.429`. The Atlas Intelligence backend lives on `origin/feat/atlas-intelligence`
> (nothing merged, nothing deployed, no iOS code). This experiment **changes no contract and builds no client for
> it**. It only makes sure the Rosé system has a place, a component and a fallback for each direction, so the
> programme can land later without a second redesign. Where a place is shown in the simulator it is a **mock behind
> the DEBUG launch flag `-atlasIntel YES`**, drawn from fixed preview text, never in a release build and never in a
> real data path.

Rule taken from the contract and kept here: the server sends meaning (a word, an id, a number with its formatted
text); colour, type, layout and motion belong to the design system. Unknown kinds fall back to their own text.

## 1. The ten directions → their place in Rosé

| # | Direction | Where it lives | Rosé component | When the feature is off / empty |
|---|---|---|---|---|
| 1 | Adaptive Dashboard | **Ma** — the section list is already one ordered list (`maSections`); the server order replaces the fixed one. ONE call to action sits in the hero pane under the three gauge medallions. „Miért látom ezt?" opens under it. | Section order: `MaSection` list (unchanged type). CTA: the page's single `RZPillButton(.primary)` in the hero. Reasons: `RZDisclosure("Miért látom ezt?")` with the rationale texts and the personalisation switch beside it. Highlight (≤ 2 modules): the pane's copper rim (`rzPane(tint:)`), never a second colour. | Fixed default order, no CTA row, no disclosure — the hero closes up, no gap. |
| 2 | Living Interface | Whole app — the dawn ground and the dawn scene already change with the page (`RZTone`) and the hour (`RZDawnScene.Hour`). `visualMood` × `motionIntensity` map onto two existing token groups. | Mood → `RZTone.bloom` strength and the scene's hour palette (calm / focused / energised / restorative / alert = five bloom presets). Motion → `RZMotion` (still = no springs and no stagger, gentle = today's values, lively = +bounce on `component` and `nav`). `progress.share` → the thin ring mark (`RZWeekDay.Mark.ring`) on today's cell of the week strip. | Neutral calm / gentle = exactly what ships in this experiment. Reduce Motion always wins over `lively`. |
| 3 | Cinematic Navigation | Every tappable figure (a gauge medallion, a chart point, a workout summary, a discovery) opens its destination with the zoom the app already uses. | `vkZoomSource` / `vkZoomPage` ids stay stable (kept on every re-composed page). The intent choice („Beszéljük meg · Elemezd · Hasonlítsd össze") is a row of `RZChip`s in a small sheet. A quiet „új" cue = `RZTag("új")` on the row or a copper dot on the dock's Atlas medallion. | Plain tap behaviour, plain chat. |
| 4 | Generative UI | **Chat** — a typed block area under Atlas's text; stand-alone „mutasd meg" sheet from Ma / Napló / Test. | Blocks map onto the kit one to one: `metric` → `RZValue` in a well; `metric_group` → a grid of wells; `time_series` / `comparison` / `distribution` → the existing chart views in an `rzPane(lift: .flat)`; `timeline` / `daily_summary` → `RZPillRow`s; `insight` / `recommendation` → text with an `RZTag` for the basis; `choice` → `RZChip`s; `action_preview` / `confirmation` → the existing action card. Uncertainty → `RZTag` in `RZ.watch`. Unknown type → the block's `fallbackText` as plain text. | Text only, as today. |
| 5 | Digital Twin | Not a main page: the „Mit tud rólam Atlas" destination (today Tudás), reachable from the account sheet and from chat. | Category tabs = `RZChip` row with counts; a node = `RZPillRow` (medal by category, status tag); node detail = hero pane + evidence rows; the disclaimer = a quiet line under the title. | The existing Tudás shelves. |
| 6 | Discoveries | **Ma** (highlight or CTA), **Napló** and **A heted** (a row), chat (a block). | Discovery card = `rzPane` with: statement (`RZType.title`), strength word + „N napon alapul" as `RZTag`s, an „együttjárás, nem ok" line, alternatives behind `RZDisclosure`, four verdict `RZChip`s, one `.secondary` „Kísérlet legyen belőle". Exploratory ones carry an `RZTag("felfedező")` in `RZ.watch`. | No card; an empty list is normal. |
| 7 | Agent actions | **Chat** — one plan card with 2–8 steps. | Plan card = `rzPane`: step lines as compact `RZPillRow`s (state medal: pending / done / failed / undone; a „visszavonható" tag; a safety line in `RZ.watch`), ONE `RZPillButton(.primary)` „Mehet az egész", `.quiet` „Most nem"; after the tap per-step states, „Újra" and „Visszavonom". Not confirmable offline (button disabled + reason). | Today's single action cards. |
| 8 | Vision | **Étel** (meal photo → the existing meal flow), **Test** (measurement table / scale screenshot), **Edzés** (movement stills). | Entry = one more door in the page's capture row (Étel „Rögzítés" grid; Test „Súly" tile's secondary action; Edzés hero's quiet action). Review list = `RZPillRow`s with original + normalised value, an include switch, problem tags, ONE primary „Ezeket írd be". Consent sheet before the first movement send. | The entry is hidden (both switches are off by default). |
| 9 | Personal Experiments | **Ma** (CTA `open_experiment`), the experiment page, chat, A heted. | Running experiment = `rzPane` with day count on an `RZGaugeMedal`, the daily yes / no as two `RZChip`s; result card leads with the verdict word (`RZType.hero`) and a data-quality `RZTag`; keep / drop / extend / repeat = `RZChip`s. Safety verdict first; a refused plan has no confirm button at all. | No card. |
| 10 | Intelligent Review | **A heted** and month / year pages; Ma CTA `open_review`. | Scene stack = panes in order: the lead scene is a hero pane, normal scenes `rzPane`, quiet scenes `rzPane(lift: .flat)`; period picker = `RZChip` row at the top of the content (the header is one line, no extra slot); scene tap → direction 3. | The existing weekly review pages. |

## 2. What the main pages reserve today

| Page | Reserved place | State in this experiment |
|---|---|---|
| Ma | server-ordered section list | the list exists (`maSections`), order fixed |
| Ma | ONE primary action in the hero | empty in real use; mock behind `-atlasIntel YES` |
| Ma | „Miért látom ezt?" under the hero | hidden; mock behind `-atlasIntel YES` |
| Ma | discovery card after Atlas's message | hidden; mock behind `-atlasIntel YES` |
| Dock | „új" cue on the Atlas medallion | hidden; mock behind `-atlasIntel YES` |
| Étel | one more capture door (photo import) | room in the „Rögzítés" grid (six doors today, the grid takes more) |
| Napló | discovery / experiment row | after „A napod átlaga", where „A heted" row sits |
| Edzés | movement-analysis entry, post-workout „elemezzük" | quiet action row of the hero |
| Test | measurement import entry | secondary action of the „Súly" tile |
| Chat | block area, plan card | unchanged chat; components listed above |

## 3. Guarantees kept

- No parallel backend logic, no agent duplicate, no contract change, no new network call.
- No invented metric or AI feature in real use: every mock is DEBUG-only, behind one flag, with invented text
  marked as preview content.
- Unknown kinds, absent fields and switched-off features leave no hole: every reserved place collapses.
- Associative wording, visible uncertainty, confirmation before any change, and „nincs adat" instead of zero stay
  the rule for every component above.
