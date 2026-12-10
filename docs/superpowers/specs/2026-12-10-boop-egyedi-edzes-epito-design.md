# Boop Edzés — Egyedi edzés on the block builder's day editor (mezo-r36n9.352)

**Owner request (2026-12-10):** „az egyedi edzés összerakása oldalt … pimpeljük fel, ugyanolyan legyen mint az edzés
összerakója a mezo buildernek és legyen benne speciális technika minden”. Decisions in this session:
- Techniques follow the builder's rules („Mint az építőben”): same picker, unavailable ones dimmed with the reason.
- Direction approved: full page reusing the builder's day card, plus the server applying the technique on a custom run.
- Spike approved after one change: „felül az összesítő ne legyen kártya hanem hero legyen kis háttérrel mint a
  főoldalakon” → the summary sits on the page's hero panel. Spike: branch `spike/boop-egyedi-edzes-epito`
  (`-previewEgyedi YES`), screenshots `docs/superpowers/spikes/2026-12-10-egyedi-edzes/oldal-hero.png`, `technika.png`.

## Why
Today the editor (`EdzesFulCustomEditor`) is a plain `List`: name, exercise names, fixed 3 × 8–12, no technique. The
block builder's day editor is the app's richest exercise editor. One editor for both keeps them from drifting apart.

## What the owner gets
- Tapping „Összeállítom” or the pencil on a saved workout opens a **full page** (not a sheet):
  - **Hero** (VKHeroPanel, `.terheles`, scrolls with the page): back · „Egyedi edzés” · the name as an editable large
    title with a pencil · one line („A mezociklustól függetlenül, bármikor…”) · the four facts (kb. perc · gyakorlat ·
    technika · sorozat) · the per-muscle set bars. No card around the summary, no „aznap sport is” pill.
  - **Rows** exactly as the builder's day card: ≡ drag handle, name + sub-muscle, gear (settings), ⋯ (Csere,
    Beállítások, Törlés + undo), the sorozat stepper, ismétlés and tartalék cells, the technique/challenge chip, the
    over-cap warnings, „Gyakorlat hozzáadása”.
  - **Technique picker**: the builder's `TechniquePicker`, with the rule-based „Boop ajánlása” when the evaluation gives
    one; no weekly-AI note (there is no week behind a custom workout).
  - **Bottom**: „Mentés” (disabled until there is a name and at least one exercise and something changed). Leaving with
    unsaved changes asks („Elveted a változtatásokat?”). A saved workout also offers „Edzés törlése” (⋯ button in the
    hero's top-right, confirmation dialog).
  - **Empty new workout**: the hero without facts and the line „Adj hozzá gyakorlatokat — a sorozatot, az ismétlést
    és a technikát gyakorlatonként állítod.” instead of the builder's „Pihenőnap…”.
- **In the player** the chosen technique / challenge is applied on a custom workout exactly as on a mezociklus day.

## Non-goals
Day pager, tabs (Izmok · Mezociklus), heti keret bar, coverage hints, weekly-proposal alignment, „Igazítsd a sávba”,
AI notes, any change to the Egyedi edzés list page itself or to the builder's own behaviour.

## Approaches
1. **Reuse the builder (chosen):** a new `BlockBuilderModel.Source.custom(id:)` that wraps the custom workout as a
   one-day draft (like `.template` does), and a `CustomChrome` on `BlockBuilderPage` (like `WizardChrome`). One editor,
   no drift; cost: touches the builder, so the builder's tests must stay green.
2. Copy the day-card views into the EdzesFul folder: no builder risk, but two copies that diverge at the next change.
3. Restyle the current `List`: cheapest, but nowhere near „ugyanolyan”.

## Server
`WorkoutService` turns techniques on only for a day of the active, techniques-enabled run. A day with
`origin = "custom"` must carry its technique / challenge too. Safety overlays still win (comeback, readiness lighten,
a pick the catalog no longer allows), and so does the run's deload week, which already lightens a custom day's sets (changed in review: full-strength techniques on deload-week sets would contradict the deload).
Writes already validate (`techniqueGuard.validateRows` in `replaceCustomExercises`) and persist the trio.

## Left to the builder
Exact wording of accessibility labels; how the name reaches the save (a model property is fine); the evaluation call
reuses `/evaluate` with a one-day request (weeks 1, no priorities).
