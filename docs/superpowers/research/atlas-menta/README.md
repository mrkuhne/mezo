# Atlas — Menta (design experiment)

**Concept:** Menta — „menta és barack, érett tárgyak tejüvegen”. Issue `mezo-r36n9.437`, epic `mezo-r36n9`.
**Branch:** `spike/atlas-menta` · **baseline:** `origin/main` `ebdd02570` (the common baseline of the parallel Atlas
experiments) · never merged into `main`, never released.

| Deliverable | Where |
|---|---|
| Creative direction (concept, reference reading, rules, page compositions) | [`01-brief.md`](01-brief.md) |
| Design system (colour, type, space, depth, motion, navigation, components, illustration, data viz, light/dark) | [`02-design-system.md`](02-design-system.md) |
| Information architecture before → after, feature moves | [`03-ia-map.md`](03-ia-map.md) |
| Function parity per page (every function → where it lives now, checked / not checked) | [`parity/`](parity/) |
| Functional audits of the existing app (the parity baseline) | [`audit/`](audit/) |
| Screenshots (every page light + dark, top + scrolled, special states, folded bar, calendar) | [`shots/`](shots/) |
| Screen recordings (real taps in the simulator) | [`video/`](video/) |
| Generated artwork: prompts, manifest, cost ledger, pipeline | [`lab/`](lab/) (images in `ios/Boop/Menta/MentaArt.xcassets`) |
| Self-critique and score | [`04-self-critique.md`](04-self-critique.md) |
| Code | `ios/Boop/Menta/` (kit `Kit/`, frame `MentaShell.swift`, pages `Ma/ Etel/ Naplo/ Edzes/ Test/`) |

## Run it

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop -configuration Debug \
  -destination 'platform=iOS Simulator,name=<your simulator>' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install <udid> build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch --terminate-running-process <udid> io.mrkuhne.boop -preview shell -mtab ma -boop.appearance light
```

`-preview shell` runs the whole app on invented data (no account, no network). Useful arguments:

| Argument | Effect |
|---|---|
| `-mtab ma\|etel\|naplo\|edzes\|test` | which main page opens |
| `-boop.appearance light\|dark` | look |
| `-mtScrollY 900` | scrolls the shown page after launch |
| `-mtCalendar YES` | opens the shared calendar |
| `-previewScore terheles\|regeneracio\|alvas` | opens a score page (Ma's Menta detail page) |
| `-previewLayer chat` | opens the Atlas chat |
| `-mentaKit YES` | the Ma tab shows the component catalogue instead of the page |
| `-look eredeti` | the original (baseline) app shell, for side-by-side comparison |

Each page's own preview flags (states, fixtures, its redesigned flow) are listed in its `parity/<page>.md`.
Without `-preview shell` the app runs against the real account and server like the shipped app (the Menta frame is the
default on this branch).

## The redesigned detail pages and flows

| Page | Redesigned detail / flow | How to open it |
|---|---|---|
| Ma | **Score page** (Terhelés / Regeneráció / Alvás): ring hero, value tiles, „Miből jött össze" ledger, trends | tap a score tile · `-previewScore regeneracio` |
| Étel | **Napi energia**: the day's energy ledger, macros against the goal, the meals it is made of | tap the macro slab · `-mtab etel -etelOpen ledger` |
| Napló | **Egy sor a napról**: the journal sheet | „Írok egy sort" · `-mtab naplo -mtJournal YES` |
| Test | **Súly rögzítése**: the weight sheet (price tag, steppers, day choice) | Súly fold → Mérés · `-mtab test -mtWeight YES` |
| All five | **Shared day + calendar**: one selected day for every page, the week strip, the calendar sheet, „vissza mára" | header · `-mtCalendar YES` |
| All five | **Folding bar**: tabs fold into the active tab's icon, „Kérdezd Atlastól" field with mic and „+" | scroll (the scrolled shots and `video/` show it; the old `-mtFold` argument is overridden by the first scroll reading) |

Edzés has no redesigned detail page of its own: its model has no exercise list to preview, and the player, block
builder and year plan keep their current look (see `parity/edzes.md`).
