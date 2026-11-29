# Étel colour spike — handoff 1 (mezo-r36n9.229, 2026-11-29)

Branch `claude/spike-boop-etel-szin-90bb8f` (cut from the approved spec, `b58e2285f`). Throwaway: never merge it.

## Where it stands
- **No Swift file is changed yet.** No spike screenshot exists, and the owner has seen nothing and decided nothing here.
- The unmodified app built for the simulator (`BUILD SUCCEEDED`). It was not launched; "before" = `elotte-1/2.jpg`.
- Done: 14 drawings, 6 sample photos, a contact-sheet helper, and the code reading summed up below.

## What is on the branch
- `ios/tools/genfood.py` → `ios/Boop/Etel/EtelArt.xcassets/food-<name>` (SVG; run it again after an edit). Names: kasa,
  palacsinta, salata, csirke, hal, tojas, teszta, kenyer, tejtermek, gyumolcs, leves, magvak, ital, tanyer (fallback).
  Style = the app glyphs' grammar (64-unit grid, two-stop gradients, white highlight, ground shadow). Looked at only in
  Quick Look at about 40 px, on white: every drawing rendered. **Not** compiled into the app, **not** seen on a dark card.
  White parts (egg, plate, yoghurt) need a coloured tile. `qlmanage` draws an SVG at its own 64 px: make a copy with
  a larger `width`/`height` to look closer.
- `minta/*.jpg`: 800 px wide, no taller than 600 (cropped from the 960 px Wikimedia Commons versions). Each was looked
  at. Sources and licences are the matching `CREDITS.md` rows: lazac (salmon and zucchini), avokado (avocado and egg
  toast), chia (chia jars), palacsinta (`CKipn7XSyEU`), curry (yellow curry), csirke (chicken breast, broccoli).
- `ios/tools/sheet.swift`: `xcrun swiftc -O ios/tools/sheet.swift -o <scratch>/sheet`, then
  `sheet out.jpg <rowHeight> <columns> files…`. This machine has no ImageMagick, and `python3 -I` has no PIL.

## Intended approach (not built, not tested; change it if it looks wrong)
1. **Strength switch:** DEBUG launch flag `-etelSzin nyugodt|elenk`, the same design with two sets of values.
2. **Kit:** one environment value in `BoopDesign` (for example `NKRoomLook`) whose default is today's look, set only on
   the Étel room. Readers: `nkGlass` (fill + edge; used inside `NKSectionCard` and `NKPagedHero`), `nkPhotoTone`
   (natural colour; `NKPhotoSky` must keep its toning), `NKMono` and `NKBare` (secondary text), `NKCurve` if its colours
   change, and in `Area.swift` `NKAreaPage`: `NKGround`, `MirroredLand`. `NKAreaSubPage` follows in round 2.
   `NKAskRow` has its own white 7 % fill, and `NKCardPhoto`'s scrim uses `NK.deepGround`.
3. **Card base:** a tint laid over the green may turn warm tones brown, so try opaque deep bases per tone. Nothing is
   measured yet: calculate contrast, then check it on real screenshots. Many texts are white at 45–60 %.
4. **Tones:** the plan calls both tízórai and uzsonna `snack`; split them by the window's time (a loose meal by
   `loggedAt`). Recipe category `snack` has no time: coral was the idea. Macros: `EtelPalette.dayMacro`.
5. **Meal picture order:** own photo (`store.photos`) → the recipe's photo when the meal is exactly one recipe
   (`MealItem.recipeId` → `store.recipeImages`) → drawing. A recipe logged ingredient by ingredient has the `recipeId`
   on each line, so "exactly one" = every item has the same non-nil id. `loadRecipes` fills `recipeImages`; check that
   it also runs when Ma opens first. Drawing choice: name keywords, then slot, was the idea.
6. **Receptek:** `pickCard` photo area 112 → about 150 pt (raise the carousel height with it), `recipeRow` thumb 58 pt →
   larger. `EtelMixBar` is also used by Kamra: colours should come in as a parameter.

## Preview data (`ios/Boop/Connect/PreviewTransport.swift`)
- `getMealPhoto` and `getRecipeImage` return the same drawn `pixel` for every id. Idea: a DEBUG flag with a host folder
  (`-etelPhotoDir <absolute path to minta>`), so no photo enters the bundle. Whether the simulator app can read that
  folder is untested. The test photos must match the preview dish names (the library has four recipes, two with
  `hasImage`).
- The seed meal has its own photo and its items have no `recipeId`. Add a DEBUG day (for example `-etelDay vegyes`) with
  one own-photo meal, one single-recipe meal without its own photo and one meal with neither; keep the current states.
- `-previewDrinks YES` adds drinks; `-previewRecipes empty` gives an empty library. `-etelDay error` covers only the day
  and the plan. In the parts read, no flag for a loading state or a failed recipe list was seen: look, or add a DEBUG one.

## Build
From `ios/`, with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`:
`xcodebuild build -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -skipMacroValidation -derivedDataPath build/app`
Send the log to your scratchpad and read only `grep -E "error:|BUILD"`: its lines are huge and filled much of this
session's context. Also skip `AGENTS.md` beyond what you need, and read only the functions you edit.

## Next
Views for Ma + Receptek → two strengths → state, accessibility and contrast checks → the owner's round-1 OK → round 2.
The full task is in this session's brief; the points that must survive are in the spec §5–§8 and the bd notes.
