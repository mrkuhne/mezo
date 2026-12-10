# Boop — közös gyakorlatkereső (design)

- **Issue:** mezo-r36n9.372 (epic mezo-r36n9) · **Date:** 2026-12-10 · **Status:** draft, waiting for owner OK
- **Scope:** iPhone app only (`ios/`). No backend or API change.
- **Builds on:** the reasoned swap (mezo-r36n9.66 slice 1, spec `2026-11-17-boop-gyakorlatvalasztas-design.md`),
  the Egyedi edzés builder (mezo-r36n9.352), the block builder day editor.

## 1. Intent — why

The owner picks exercises in three places: assembling an **Egyedi edzés**, **swapping** an exercise mid-workout,
and building a **mezociklus day**. In his words today's finder is *"nem átlátható rendesen, nem követhető, nem szép,
nincs gyakorlatokról info"*. He wants one finder that is clear to scan, always shows where he is (what is filtered,
what is picked), looks like the rest of Boop, and tells him about each exercise before he chooses. The two things he
values most per exercise: **the technique video** and **his last weight**.

Today there are really two finders: the player's `SwapSheet` and the planner's `DayEditAddSheet` /
`DayEditSwapSheet` (the latter two serve both the mezociklus day and Egyedi edzés). They match differently, look
different and offer almost no filters.

## 2. Goals

1. **One finder component** used in all three places, in three modes:
   - **add (multi)** — Egyedi edzés and mezociklus day: tick several exercises, confirm with "N hozzáadása".
   - **replace-plan (single)** — swap a row in the plan ("mezociklus végéig" / in the custom day).
   - **replace-now (single)** — swap during a workout (player).
2. **Clear structure**, the same everywhere (owner-confirmed sketch):
   ```
   [ Keresés…                          ]
   [Mell] [Hát] [Váll] [Kar] [Láb] [Has] …      ← muscle groups, one tap
   [Ami a termemben van]  [Csináltam már]       ← toggles
   ─────────────────────────────────────
   AJÁNLOM            (server suggestions, ≤5, one-sentence reason — where the server gives them)
   LEGUTÓBB CSINÁLTAD (recently done exercises matching the filters)
   MIND · grouped by muscle group with headers and counts
   ```
   - Active filters are always visible, highlighted, clearable with one tap, with the result count.
   - In replace modes the outgoing exercise stays pinned on top, and the list opens pre-filtered to its muscle group.
   - In replace-now the two reason chips ("ehhez nincs eszközöm", "nem esik jól") and their undo stay.
3. **Rich row** (in the list): bigger image · name · main muscle · equipment · **last top set**
   ("legutóbb 80 kg × 8") or "még nem csináltad".
4. **Exercise detail** (tap the row body; selection is a separate tap target): technique **video** (or start/end
   image pair when there is no video), worked muscles, equipment, difficulty/fatigue, the owner's history with this
   exercise (recent top sets, best set), and a big primary action — "Ezt választom" (single modes) or
   "Kijelölöm" / "Kijelölés törlése" (add mode).
5. **One matching rule** everywhere: case- and accent-insensitive, Hungarian ("hatlab" finds "hátláb").
6. Napkelte / VK look, consistent with the current Edzés sheets.

## 3. Non-goals

- **No new server ranking.** The phone ranks nothing; suggestions, reasons and labels stay the server's
  (house rule, spec 2026-11-17 §6.2).
- **No Boop suggestions in Egyedi edzés** in this work (the server returns none for a custom day without a block).
  Filed as a separate follow-up issue (approach 2, deferred by the owner).
- No catalogue editing, no new exercises, no movement-pattern field (the catalogue has none).
- No change to how a swap or an add is saved (`EdzesStore.swapExercise`, `BlockBuilderModel` add/replace).
- No iPad / Watch work.

## 4. Anti-goals (failure even if it "works")

- A swap mid-workout that becomes slower or needs more taps than today (single tap on a suggestion still swaps).
- A filter that silently hides exercises (every active filter visible; an empty result says which filter to drop).
- Temporary "Ami a termemben van" toggle overwriting the saved gym profile.
- Two diverging copies again (player vs planner).
- Laggy typing or scrolling on the full catalogue.

## 5. Constraints

- Data already available, no API change:
  - catalogue `GET /api/train/exercises` (`CatalogExercise`: name, muscle, type, stim, fatigue, `videoURL`,
    `imageStartURL`/`imageEndURL`, `gear`) — the planner currently uses a second type, `WireCatalogItem`
    (`PlanWire.swift:72`) for the same list (adds `allowedTechniques`, stability, `lengthenedFriendly`, …).
  - history `GET /api/train/exercise-records` (`TrainClient.records()`, `ExerciseRecord`: `catalogId`,
    `recentTopSets`, `bestSet`, `sessionCount`) — gives "last top set" for every row and the "Csináltam már" filter.
  - server suggestions: `getExerciseSubstitutes` (player) and `BlockBuilderModel.suggest(mode:)` (planner).
  - gym profile `GymProfile` (`offKinds`, `missing`, `lacks`) held by `EdzesStore`.
- Exclusion rules stay as today: player excludes today's exercises **by name**; planner excludes the day's rows by
  id or name.
- Cached content shows instantly, fresh data loads behind it; no heavy work at app launch (playbook §9).
- Dynamic Type at the largest sizes, VoiceOver labels, reduced motion, smallest iPhone width; no emoji, never
  "Mezo" visible.
- Player allows one sheet at a time (opening *Mi van a termemben* replaces the swap sheet — keep that behaviour).

## 6. Approaches considered

| # | Approach | Trade-off | Decision |
|---|---|---|---|
| 1 | **One shared finder on the phone**, from existing data (catalogue + records + existing suggestions) | Fastest, no backend risk; Egyedi edzés still has no Boop suggestions (Legutóbb + filters help instead) | **Picked by the owner** (2026-12-10, "1-es, mehet") |
| 2 | As 1 + server learns to suggest for chosen muscles without a block (Egyedi edzés) | ~1 day more, backend change + deploy | Deferred → follow-up issue |
| 3 | Polish the two existing sheets separately | Keeps the duplication; they drift again; every change costs twice | Rejected |

## 7. Decided with the owner

- Two-level info: rich row in the list + detail on tap (owner: "jó így").
- Video and last weight are the most important info (owner).
- Multi-select in add mode with an "N hozzáadása" confirm; single select in both replace modes (owner).
- List structure per §2.2 (sketch shown, owner continued without objection; the simulator spike is the visual gate).
- Approach 1 (owner).

## 8. Design for the builder

### 8.1 Data layer (BoopCore, pure + tested)

- A **finder item** abstraction over both catalogue types (protocol or adapter struct): id, name, muscle (+ group via
  `SubMuscles`), type, gear, image/video URLs, fatigue, plus the original row so callers get back what they pass in
  today (`CatalogExercise` for the player, `WireCatalogItem` + prescription for the planner). The planner's
  catalogue lacks `videoURL`/`imageEndURL`; join them from the player catalogue by id when present (builder's call
  how: one shared cached catalogue is preferred).
- **History index** from `ExerciseRecord`: by `catalogId`, falling back to lower-cased name; exposes last top set
  (first of `recentTopSets`), best set, session count.
- **Filter state**: query, muscle groups (multi), "Ami a termemben van" (default **on** where today's code already
  dims kit-less rows; per-search, never saved), "Csináltam már".
- **One pure function** `finderSections(items, history, filters, mode, excluded, suggestions) → [Section]`:
  folded-key match (precomputed once per item: name + muscle words, `.caseInsensitive + .diacriticInsensitive`,
  `hu` locale), sections Ajánlom / Legutóbb csináltad (by last date, cap ~8) / Mind grouped by muscle group (alpha
  inside). Replaces `swapList` and `DayEditFullList`'s inline filter. Unit tests cover accent folding, exclusions,
  each filter, empty results, grouping, ordering.
- Records are fetched once and cached the same way as the catalogue; failure → rows show no history line, nothing
  breaks.

### 8.2 UI (Boop app)

- `ExerciseFinder` view (new folder, e.g. `ios/Boop/Edzes/Kereso/`), presented inside the existing sheet frames
  (`VKSheetFrame(tone: .terheles, …)`), configured by mode + callbacks. Replaces the bodies of `SwapSheet`,
  `DayEditAddSheet`, `DayEditSwapSheet` (their call sites in `WorkoutPlayer.swift:1194` and
  `BlockBuilderPage.swift:160-166` keep working; the sheets become thin wrappers or are replaced).
- **Search field + chip rows** stay pinned at the top while the list scrolls. Native `.searchable` vs a custom field
  is the builder's call inside a sheet (see Prior art: an iOS 26 suggestion-tap dismissal bug; tokens suit one-shot
  filters less than visible chips). Chips must be one-thumb reachable.
- **Muscle-group chips** replace the planner's "Izmok ▾" dropdown panel at group level. The current sub-muscle pills
  and the "kevés" marker of `DayEditMusclePanel` must not be lost in mezociklus add mode: builder's call whether a
  second tap on a group chip opens the sub-muscles, or the "kevés" groups get a marker on the chip. With no muscle
  picked, mezociklus add still asks the server for the week's under-band groups (today's behaviour).
- **Row**: image ~56 pt (`NKRemoteThumb`), name, "fő izom · eszköz", history line; dimmed label "nincs hozzá
  eszközöd" / "legutóbb fájt" kept (still pickable). Add mode: a check circle on the trailing edge toggles selection;
  row body opens the detail. Single modes: tapping a suggestion card or row picks (today's speed), a small info
  button opens the detail. (Builder may refine; the spike decides.)
- **Selection bar** (add mode): pinned bottom bar "N hozzáadása" + clear; hidden when nothing is picked. Confirm
  calls the existing add path once per exercise, in pick order, with each suggestion's prescription when it came from
  a suggestion.
- **Detail**: pushed inside the sheet (navigation, back returns to the same scroll position and filters). Video via
  the existing technique player (`ios/Boop/Edzes/TechniqueVideo/`), image pair fallback, "Nincs videó" state.
  History block: last 3–5 top sets with dates, best set; "Még nem csináltad" when empty.
- **States**: loading (cached list first), suggestions failed ("Most nem érem el az ajánlásokat — a teljes listából
  választhatsz."), offline, no results (names the filter to drop + one-tap clear), empty history.
- **Mi van a termemben ›** link stays in replace-now (and may appear in the others; builder's call).
- Accessibility: chips are toggle buttons with selected trait; rows read "név, izom, eszköz, legutóbb …, kijelölve";
  the selection bar announces the count.

### 8.3 Cleanup in the same work

- The stale "Egyedi edzés — hamarosan" item in the legacy `EdzesRoom` menu (`EdzesRoom.swift:1273`): wire it to the
  live builder or remove it if the menu is unreachable.
- Remove the duplicated pieces the finder replaces (`swapList` if fully superseded, the two "Minden gyakorlat"
  blocks, the duplicate server-label mapping).

### 8.4 Calls settled after the builder check (session's calls, owner can override)

1. **Identity.** The planner pool is already UUID-only (`dayEditPool` keeps `asCatalog != nil`), so items key by the
   catalogue UUID. Video / end image / history join by UUID first; a record with nil `catalogId` joins by folded name
   (same fold as search). If two catalogue rows share a folded name, a name-only record attaches to both. An item
   with no join simply has no history line / no video ("Nincs videó") — never hidden.
2. **"Csináltam már"** = the item has a joined record with `sessionCount > 0`. It is a visible, clearable chip, so
   a missed name join can only *omit* a row while the chip is on, never silently.
3. **Legutóbb csináltad** order: date of `recentTopSets.first` (ISO day string, compared as such), newest first;
   records with no dated set follow, by `sessionCount` desc, then name. Cap: 8. Hidden when empty.
4. **One selection per exercise.** Selection is keyed by item id across sections: ticking it in Ajánlom or Mind
   shows it ticked in both. On confirm, an item gets the server suggestion's prescription whenever a suggestion for
   that id is loaded, wherever it was ticked; otherwise no prescription (today's full-list behaviour).
5. **"Ami a termemben van"** (on by default in every mode): on = kit-less rows are left out of Legutóbb / Mind, and a
   line under the list says "N gyakorlat elrejtve — nincs hozzá eszközöd · mutasd", which turns the toggle off for
   this search. Off = they show, dimmed with "nincs hozzá eszközöd", still pickable (today's look). Server
   suggestions are never filtered on the phone. The saved gym profile is never written by the toggle.
6. **Muscle chips and server suggestions.** Mezociklus add: changing the muscle chips (or sub-muscles) re-asks
   `suggest(mode: "add", muscles:)` as the dropdown does today (≈250 ms settle, the stale request cancelled / its
   answer ignored); no chip = the week's under-band groups ("Ajánlom · a hét kevés izmaira"). Egyedi edzés: no
   server call (empty today). Both replace modes: suggestions are for the outgoing exercise and are fetched once;
   chips only filter the local list. The player's swap write path is untouched, so mezo-r36n9.240.5 / .255 are
   neither fixed nor worsened here.
7. **Legacy "hamarosan" item:** the builder greps whether `EdzesRoom` is still presented from a reachable screen;
   reachable → open the live Egyedi edzés flow, unreachable → delete the item.

## 9. Left to the builder

Exact component split and file names; native vs custom search field; adapter vs protocol; how the planner gets
video URLs; animation details; whether `ExercisePickCard`/`ExercisePickRow` are evolved or replaced. Visual details
are settled in the simulator spike (owner OK) before the plan.

## 10. Prior art

Researcher report 2026-12-10 (thin field; search summaries only, no full pages):

- **Adopted:** swap shows the outgoing exercise on top with ranked substitutes, then "more" filtered by muscle /
  equipment (MacroFactor, Moves, Fitbod —
  https://help.macrofactorapp.com/en/articles/299-swap-exercises ,
  https://screensdesign.com/articles/workout-app-exercise-substitution-ux/). Fitbod reports most swaps keep the
  muscle (vendor data, https://fitbod.me/blog/what-fitbod-exercise-swaps-reveal-about-experienced-lifters/) → we
  pre-filter replace modes to the outgoing muscle group.
- **Adopted:** active filters always visible; a temporary equipment filter must not overwrite the saved gym profile
  (screensdesign article above).
- **Adopted:** precomputed folded search key, in-memory filter per keystroke, no debounce
  (https://nilcoalescing.com/blog/UserLevelStringSearchInSwift).
- **Adopted (inference):** multi-select add with a count button — Hevy-style library has search + muscle/equipment
  filters (https://www.hevyapp.com/features/custom-exercises/), multi-add is our improvement.
- **Considered, builder's call:** SwiftUI `.searchable` tokens / scopes / suggestions
  (https://developer.apple.com/documentation/swiftui/suggesting-search-terms ,
  https://developer.apple.com/documentation/swiftui/scoping-a-search-operation); reported iOS 26 bug where tapping a
  search suggestion dismisses search in a NavigationStack (https://origin-devforums.apple.com/forums/thread/824660 —
  verify). iOS 26 bottom search placement (unverified third-party summary,
  https://charleswiltgen.github.io/Axiom/reference/swiftui-search-ref) — progressive enhancement only.
- **Rejected:** a search-role tab (app-level search, wrong for a sheet).

## 11. Codebase terrain

Investigator report 2026-12-10:

- **Player swap** `ios/Boop/Edzes/SwapSheet.swift` (opened at `WorkoutPlayer.swift:1194`): two reason chips,
  ≤5 server cards (`getExerciseSubstitutes`), collapsible "Minden gyakorlat" + `TextField` (≈315-362), filtering
  via `swapList` (`BoopCore/Train/SwapList.swift`, accent-insensitive, name-only, excludes today by name), dimmed
  labels from `GymProfile.lacks`, *Mi van a termemben* link. Shared `ExercisePickCard` / `ExercisePickRow`.
- **Planner** `ios/Boop/EdzesTerv/DayEditSheets.swift`: `DayEditAddSheet` (≈354; `DayEditMusclePanel` ≈547 with
  group checkboxes, sub-muscle pills, "kevés"; suggestions `BlockBuilderModel.suggest(mode: "add")` ≈304;
  `DayEditFullList` ≈289 with `localizedCaseInsensitiveContains` — **not** accent-insensitive; pool `dayEditPool`
  ≈342), `DayEditSwapSheet` (≈656, `mode: "replace"`). Opened at `BlockBuilderPage.swift:160-166` for both the
  mezociklus day and Egyedi edzés (`Source.custom`).
- **Egyedi edzés is live** (mezo-r36n9.352): `EdzesFulFreeCards` → `EdzesFulCustomLayer`
  (`EdzesFulLayers.swift:37`) → `BlockBuilderPage`. A custom day without `suggestBlockId` gets an empty suggestion
  list (`BlockBuilderModel.swift:≈308-312`).
- **Catalogue** two types for one server list: `CatalogExercise` (`TrainModels.swift:504`, UUID id, video) vs
  `WireCatalogItem` (`PlanWire.swift:72`, String id, techniques; `asCatalog` drops non-UUID rows). History:
  `TrainClient.records()` → `ExerciseRecord` (`TrainModels.swift:553`).
- **Patterns:** pure logic in `BoopCore/Train/` with tests in `BoopKit/Tests/BoopCoreTests/` (`SwapListTests`,
  `BlockBuilderCustomTests`); thin views; `VKSheetFrame`; reduced-motion toggles; DEBUG preview flags
  (`-previewEdzesSwap`, `-previewEdzesSwapFail`, `-previewBlokk` + add/swap states, `-previewEgyedi`) with fixtures
  (`PlanPreview.swift`, player preview catalogue) — every new state needs a flag.
- **Traps:** regenerate `docs/CODEMAP.md` after adding files and after every merge; `lint-docs`; player exclusion is
  by name (catalogue ids ≠ workout row ids); open swap bugs under the player — mezo-r36n9.240.5 (late swap answer
  after close) and mezo-r36n9.255 (special last set lost after swap) — must not get worse; unifying search changes
  the planner's matching (deliberate, §2.5).

## 12. Done when (Kész, ha…) — draft for the plan

- The same finder opens in all three places in its mode; spike look matched (owner-approved).
- Search finds "hátláb" from "hatlab" in all three; chips + toggles filter; active filters visible and clearable;
  no-result state names the filter.
- Every row with history shows the last top set; detail shows video (or images / "Nincs videó") and history.
- Add mode: tick several, "N hozzáadása" adds them in order (Egyedi edzés and mezociklus day), each saved as today.
- Replace modes: one tap on a suggestion still swaps; reason chips + undo work in the player; gym toggle never
  changes the saved profile.
- Loading / suggestion-failed / offline / empty states; largest Dynamic Type; VoiceOver; reduced motion; smallest
  width; smooth scroll on the full list.
- Gates: BoopKit + Boop `xcodebuild test` (new finder tests), `gen-codemap`, `lint-docs` 0/0.
- Docs: `docs/features/boop-ios.md`, handbook page, `_jegyek.json`, `_kiadasok.json`; merged, installed on the phone,
  walked through.
