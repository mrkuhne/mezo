# Boop Étel — colour and life: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, **inline** (recommended), one step per
> al-session (`Étel n/10 · …`). Each al-session reads „Read by every step" and its own step only. Steps use checkboxes.

**Goal:** bring the two accepted Étel spike rounds into the app, carry the approved spec to the Étel pages the spike
did not show, and close the checks it left open.

**Architecture:** an environment value (`NKRoomLook`) lets one room change the shared kit's paint; its defaults are
today's look and only Étel sets it. Étel's colours, drawings and marks live in `ios/Boop/Etel/`. Photos get a per-user
disk store, ETag revalidation and off-main downsampling. No server, API or data change.

**Tech stack:** SwiftUI, BoopKit (`BoopDesign`, `BoopCore`), swift-openapi `ClientMiddleware`, ImageIO, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-29-boop-etel-szin-design.md` (§3.4–3.6 = accepted look). **Spike record:**
`docs/superpowers/specs/assets/etel-szin/spike-atadas.md`, Sessions 6–7. **Spike code:** `8595ca6d8`, merge base
`87bdb225d`. **Ticket:** `mezo-r36n9.229`. **Status:** approved by the owner
(2026-11-30, bd notes 23 and 26; decisions #194 and #195). Step 1 was started before the `.227` merge on the owner's decision; steps 2–10 wait for it.

---

# Read by every step

## Global constraints
- **Gate:** nothing starts before `mezo-r36n9.227` is on `origin/main` (§`.227`). No step is safe earlier. Step 2 hardly
  overlaps in files, but it changes `EtelRoom` loading, which `.227`'s remaining tap checks exercise.
- Étel only: `ios/Boop/Etel/**`, plus the shared changes listed in step 1 and the photo plumbing in step 2.
  `Hue.fuel` and the green sky's colours do not change (the spike did not change them either).
- Accepted values are exact: the **first** value of every `EtelLook.pick`, and every other number in the spike's
  `EtelLook.swift` and spec §3.5–3.6. A value may move only to fix a measured failure; record old/new value and ratio.
- Static card fills: no blur or material on a card. No red as judgement, no white cards, no emoji, no "Mezo" in a
  visible string. Colour is never the only signal. #119 (no-card layout) stays retired; #142: no carousel in a card.
- Every control, data field, order and tap target stays. Only the changes accepted in spec §3.4–3.6 alter what a row
  shows. The recipe evaluation keeps its graphics and layout.
- Small text ≥ 4.5:1, large text and meaningful marks ≥ 3:1, on the real background.
- Only invented data in fixtures, pictures and notes.

## Review focus
1. A meal has its own photo, but it is still loading or its load failed → the drawing, never the recipe's photo, so the
   picture does not change from one dish to another (step 2).
2. A meal of two recipes, or a recipe plus another food → its drawing, not the first recipe's photo (step 2).
3. A photo is replaced, deleted or belongs to the account that just signed out → the old picture is never shown or
   stored for the next account (step 2).
4. A day has kcal but 0 / 0 / 0 g macros → a plain green bar, not an empty or one-colour bar (step 7).
5. The composer opens from the global „+", or the weekly menu from the Sunday review → the same green look without the
   Étel room around it (steps 7 and 8).

## Starting point: carry over reviewed pieces, never the branch
- **Choice:** take the accepted pieces hunk by hunk onto a fresh branch, review them, remove the spike parts and put
  tests around the logic. Rebuilding from pictures would lose exact values and the many small-phone and large-text
  fixes. That would force another visual round, which the owner does not want.
- **Never merge or cherry-pick** the spike branches or `claude/boop-etel-szin-terv-be9cb7`: their history holds the
  throwaway code. Read a piece with `git diff 87bdb225d 8595ca6d8 -- <file>`. Copy a whole file only if it is new.
- **Overlap:** the 56 commits on `origin/main` after the merge base (tip `a0ec3e6c2` when checked) share **one** code file with the spike, `Connect/PreviewTransport.swift`
  (other rooms' previews). They also changed `RecipeDetail`, `RecipeScoreCard` and `RecipeScoreLogic` (`.231`), which the
  spike did not touch but step 8 does. Keep main's side. Check again at the start of steps 1 and 10:
  `git diff --name-only 87bdb225d origin/main -- ios | sort`.
- **Must not ship:** `EtelMinta.swift` and every call to it; `-etelSzin`, `EtelLook.pick`, `EtelLook.calm` and the lively
  values; `-etelMinta`, `-etelKartyak`, `-etelAllapot`, `-etelNehez`, `-etelKihagyva`, `-etelHet`, `-etelHetMa`, `hetToday`
  (back to `store.ymd`), the spike's `-etelSheet` additions (`menu`, `list`, `kamra-fish`), its `PreviewTransport` block,
  `ios/tools/sheet.swift`, "SPIKE" comments, and the `-previewScroll` support added to `NKAreaSubPage` (it puts a
  `scrollPosition` on every room's sub-pages). Already dropped: the bowl icon, loose rows, `-etelTetelKcal`, `EtelMacroStrip`.
  Ship `ios/tools/genfood.py`, the source of the drawings. Use only drawings referenced by code.
- **Check pictures:** reapply the spike's sample-data hunks as an **uncommitted** patch, shot with the sample photos in
  `assets/etel-szin/minta/`. Remove it before each commit. Gate, must print nothing:
  `git grep -nE 'EtelMinta|etelSzin|etelMinta|etelKartyak|etelAllapot|etelNehez|etelKihagyva|etelHet(Ma)?"|hetToday|kamra-fish|SPIKE \(mezo-r36n9.229|EtelLook\.pick' -- ios`.

## Branch and session rules
- **One integration branch, `feat/boop-etel-szin`, one merge to main in step 10.** This departs from the playbook's
  „merge each step" on purpose: any session can install main on the phone, and the owner would get a half-coloured Étel.
- Step 1 cuts it from `origin/main` after the gate. Every later session starts from `origin/feat/boop-etel-szin` on its
  own local branch, merges `origin/main` first, and ends with `git push origin HEAD:feat/boop-etel-szin`. A worktree may
  still hold the previous branch, so do not check that branch out by name.
- Steps run one after another. Each ends with: its tests green, the gate above, `git diff --check`, a commit with
  `(mezo-r36n9.229)`, a push, ticked boxes here, a bd note and the záró blokk. Each step but 10 ends as a handoff: no
  merge, no Notion, no closing. No session is archived: that can also archive the idle fő session.
- **Simulator:** each session creates and deletes its own (boop skill §3); never the shared one. Build, test and preview
  commands: `ios/README.md`. Unit suite: `-only-testing:BoopTests/<Suite>` (Boop) or `-only-testing:<Target>/<Suite>` (BoopKit).

## `mezo-r36n9.227`: what to check again after its merge
State when read (`origin/claude/meal-page-ship-3ed61b`, `2b1508913`): not merged, its step 4/4 partly done.
- **Files both touch:** with the spike, `EtelMa.swift` (only its DEBUG `-etelSheet meal` hook) and `PreviewTransport.swift`.
  With step 8, also `MealDetailPage`, `MealCard`, `RecipeScoreCard`, `RecipeDetail`,
  `RecipeDimensionDetail` → `ScoreDimensionDetail`, and the new `ScoreBlocks` and `GlucoseViews`.
- **Then:** keep its hook, tap-to-open, delete and undo. Check again every caller of `EtelScoreRing`, `EtelPill` and
  `EtelMacroTiles`, plus `ScoreTilesCard`, the glucose card and both drawers on the new card colour. Its pages' look is
  accepted separately, so layout and graphics stay. Its note says a hard line and about 300 pt of empty space remain
  under the meal page. `landFades` may soften the line; check it. The empty space is not part of this plan.
- **`DimensionGrid` (`MealCard.swift`):** on `.227`'s branch only `PantryItemDetail` still uses it. Its names are white
  55 %, measured at 3.07–3.23. Step 8 fixes them, plus any text that fails in `ScoreBlocks`. Re-check the callers first.

## Two more tickets to coordinate with (found while planning)
- **`mezo-r36n9.230` (top buttons)** reserves `BoopDesign/Napkelte/{Area,Drill,Frames,Glass,FloatingPlus,NKSectionCard}.swift`
  „if fixed", and step 1 needs `Area`, `Frames` and `Glass`. When read, no fix existed and its instrumentation was
  uncommitted. Before step 1 the fő session gets a yes from `.230` that it is not editing them, writes step 1's files
  into `.229`'s „Owns:" and tells `.230`. If a fix is under way, step 1 waits for its merge. Never take its logging code.
- **The phone:** `.230`'s diagnostic build is on the phone and that ticket holds the install slot. Our install would
  remove it. Step 10 installs only after `.230` has released the slot by its own cleanup steps.

## Data: no server or API change
- **Meal picture:** the day response already carries each item's `recipeId` and the meal's `hasPhoto`; the recipe list
  carries `hasImage`; the recipe photo endpoint exists. Ma has no recipe list yet, so the app makes **one more existing
  request** plus only the photos it needs. The spike downloaded every recipe photo when Ma opened; that does not ship.
- **Hét bars:** `FuelDayRollup.consumed` already carries kcal, p, c and f for each day, and `hetWeek` already fills
  `proteinG`, `carbsG` and `fatG`. Limit: the API sends 0, not „unknown", for a missing macro, so only 0 / 0 / 0 can
  mean „no macro data"; a partly filled day is split by what it has.
- **Photos:** the server already answers with ETags on both image paths (`PhotoEtagConfiguration`). The generated
  client cannot express 304, so a client middleware handles it. The contract stays as it is.
- **Not in scope:** Étel has no saved copy of its day, shelf and recipe **lists** today, so a cold start without
  net still has no list. This plan keeps in-memory content on screen and shows stored **photos** at once. Saved lists
  would change what the app does, so they go to the rest of `mezo-r36n9.61`, which stays open.

---

# Steps

| n/10 | Step | What the owner gets | Depends on |
|---|---|---|---|
| 1 | Shared kit with today's defaults | nothing visible; proof that the other rooms are unchanged | `.227` merged, `.230` agreed |
| 2 | Photo store and pictures | photos from the phone's own copy; less waiting and memory | 1 |
| 3 | Étel colours, drawings, common pieces | the foundation, switched on in the Étel room | 1 |
| 4 | Ma | the accepted Ma | 2, 3 |
| 5 | Receptek | the accepted Receptek | 2, 3 |
| 6 | Kamra and the pantry drawer | the accepted Kamra and drawer | 3 |
| 7 | Hét and the weekly menu | the accepted Hét and menu; the list card and the shopping list in the same look | 2, 3 |
| 8 | The Étel pages the spike did not show | recipe, meal, capture, settings and list pages in the same look | 4–7 |
| 9 | Full check and fixes | readable, smooth and complete, with evidence | 8 |
| 10 | Review, docs, ship | on the phone, walked through, report and Notion | 9 and `.230`'s slot |

## Step 1/10: Shared kit with today's defaults

**Files:** create `ios/BoopKit/Sources/BoopDesign/Napkelte/RoomLook.swift`; modify `Area`, `AreaBlocks`, `Etel`, `Frames`,
`Glass`, `Landscape` in the same folder; test `ios/BoopKit/Tests/BoopDesignTests/RoomLookTests.swift`. Bring the docs
below. **Depends on:** the gate and `.230`. **Produces:** `NKCardPaint(fill:edge:)`, `NKRoomLook`, `EnvironmentValues.nkRoomLook`.

Every new shared parameter (a room that sets nothing must look as it does today):

| Parameter | Default = today | Read by |
|---|---|---|
| `card: NKCardPaint?` | nil = white 7 % fill, 16 → 3 % edge | `nkGlass`, `NKAskRow` (7 %, edge 12 %) |
| `ground: [Color]?` | nil = `NK.deepGround(sky)`; sheets `NK.ground` | `NKGround`, `NKSheetFrame` |
| `accent: Color?` | nil = the hue's glow | `NKBare` tick and glyph |
| `hot: Color?` | nil = the hue's glow | `NKStatRow` |
| `soft: Double?` | nil = each element's own opacity | `NKMono`, `NKBare`, `NKStatRow`, `NKHighlight` |
| `naturalPhotos` | false = saturation 0.8, brightness −0.06 | `nkPhotoTone`; `NKPhotoSky` always keeps its toning |
| `landOpacity` | 0.28 | `MirroredLand` |
| `landFades` | false = today's mask (clear → black 90 %) | `MirroredLand` |
| `headInk: Color?` | nil = white (the name 85 %) | heads of `NKAreaPage`, `NKAreaSubPage` |
| `headShade: Color?` | nil = no shade, no patch behind the orb's number | `NKAreaPage`, `NKAreaSubPage`, `NKSheetFrame` |
| `proseScales` | false = fixed size | `NKHueText` |
| `NKCardPhoto(scrim:)` | true = today's scrim | `NKCardPhoto` |

- [x] Check both gates, cut the branch, and bring in from `origin/claude/boop-etel-szin-terv-be9cb7`, by path, this plan,
      the spec and, from `assets/etel-szin/`: `spike-atadas.md`, `CREDITS.md`, `receptfotok-rollback.sql`, `minta/`,
      `elotte-*`, `kor1-vegso-*`, `kor2-vegso-*`, `kor1-parban-*`, `kor1-kartyak-elotte-utana.jpg`,
      `kor1-pontszam-ket-valtozat.jpg`. The other pictures stay on the pushed spike branch; add a line to
      `spike-atadas.md` saying so. The shared sources wait for step 10.
- [x] **Base pictures, before any kit change:** a session-owned simulator, Reduce Motion on, a fixed status bar
      (`simctl status_bar override`), sample data. Shoot the home ring, Sport, every non-Étel room of the README's
      `-previewHome` list, one more scroll step in each room, the kit page, one `NKSheetFrame` sheet, one
      `NKAreaSubPage` and one `NKFlowFrame` page outside Étel. Shoot each twice; the difference is the noise level.
- [x] Write `RoomLookTests.defaultsAreTodaysLook` (every row of the table) and
      `softNeverGoesBelowTheElementsOwn`: soft nil, own 0.6 → 0.6, also with Increase Contrast; soft 0.9, own 0.6 → 0.9;
      soft 0.8, own 0.95 → 0.95; soft 0.9 with Increase Contrast → 1. Run: they fail (type missing).
- [x] Carry over the kit hunks, without the `NKAreaSubPage` scroll support. One fix: `NKHighlight` reads
      `look.soft ?? 0` and misses Increase Contrast. Give `NKRoomLook` an internal
      `softOpacity(_ own: Double, _ contrast: ColorSchemeContrast) -> Double`; `soft(_:_:)` and `NKHighlight` both use it.
- [x] Run `RoomLookTests`, then all of BoopKit: green. Shoot the same pictures again: no difference above the noise.
      Look at any difference and fix it; „probably animation" is not evidence. Put the list of pictures in the bd note.
- [x] Commit `feat(boop): a room may wear its own look, defaults unchanged (mezo-r36n9.229)`; push.

## Step 2/10: Photo store and pictures

**Files:** create `ios/BoopKit/Sources/BoopCore/Etel/FoodPhotoStore.swift` (store, middleware, thumbnail); modify
`BoopCore/{APIClient,Session}.swift`, `BoopCore/Etel/FoodClient.swift`, `ios/Boop/RootView.swift` (next to
`ServerCache(directory:)`), `ios/Boop/Etel/EtelRoom.swift`; test
`BoopCoreTests/FoodPhotoStoreTests.swift`, `BoopTests/EtelPictureTests.swift`. **Depends on:** 1.

**Produces:**
```swift
public enum FoodPhotoKey: Hashable, Sendable { case meal(UUID), recipe(UUID) }
public struct StoredFoodPhoto: Equatable, Sendable { public let data: Data; public let etag: String? }
public actor FoodPhotoStore {
    public init(limitBytes: Int = 60 * 1024 * 1024)
    public func use(directory: URL?)                 // nil = signed out, nothing is stored
    public var current: URL? { get }
    public func photo(_ key: FoodPhotoKey, in directory: URL) -> StoredFoodPhoto?
    public func save(_ photo: StoredFoodPhoto, for key: FoodPhotoKey, in directory: URL)  // ignored unless directory == current
    public func remove(_ key: FoodPhotoKey, in directory: URL)
}
public func foodThumbnail(_ data: Data, maxPixel: Int) -> CGImage?   // ImageIO, orientation applied, never enlarges
// FoodClient: public func storedPhoto(_ key: FoodPhotoKey) async -> Data?
// EtelStore: func picture(of: BoopCore.Meal) -> UIImage?; func picture(of: EvadMenuMeal) -> UIImage?
//            func large(_ key: FoodPhotoKey) -> UIImage?; func loadLarge(_ key: FoodPhotoKey, food: FoodClient) async
//            func loadMealRecipePictures(food: FoodClient) async; func loadMenuPictures(_ ids: Set<UUID>, food: FoodClient) async
```
- `photos` and `recipeImages` keep their names and types but hold **row-size** pictures (long edge ≤ 420 px). `large` holds
  at most 6 pictures (≤ 1400 px), newest kept, all dropped on a memory warning. Carousels and page heads use `large` and
  show the row picture until it arrives. Decoding happens off the main actor; stored first, then revalidated.
- The middleware matches only `/api/meal/{id}/photo` and `/api/recipe/{id}/image`. It reads `current` **once before**
  the request. GET: send `If-None-Match` when an ETag is stored; 304 → answer 200 with the stored bytes and the
  stored content type (sniff JPEG or PNG); 200 → save; 404 → remove. A successful write to that path removes the key.
  A 401, a server error or an offline error passes through unchanged.
- [x] Failing tests, `FoodPhotoStoreTests` (stub transport): `secondReadSendsTheEtagAnd304ServesTheStoredBytes`,
      `aReplacedPhotoServesTheNewBytes`, `a404RemovesTheStoredPhoto`, `aSuccessfulUploadOrDeleteRemovesTheKey`,
      `aLateAnswerIsNotSavedAfterTheAccountChanges`, `offlineKeepsTheStoredPhoto`, `otherRequestsAreUntouched`,
      `theOldestFilesGoFirstOverTheLimit`, `aBrokenFileCountsAsMissing`, `aThumbnailKeepsItsOrientationAndIsNeverEnlarged`.
- [x] Failing tests, `EtelPictureTests`: `ownPhotoWins`; `oneRecipeMealWearsItsRecipePhoto` (also two items of the same
      recipe); `twoRecipesOrAnExtraFoodGetNoRecipePhoto`; `aMealWithAnUnloadedOwnPhotoGetsNoRecipePhoto` (`hasPhoto` true,
      no image → nil); `maLoadsOnlyTheRecipePhotosItNeeds` (three recipes with photos, one used → 1 image request);
      `maLoadsNoRecipesWithoutAOneRecipeMeal` (0 list requests); `theMenuLoadsOnlyItsOwnPhotos`.
- [x] Implement. Ma's recipe read runs after the day is on screen, so it never delays or fails the day. It asks for the
      list only if a photo-less meal is exactly one recipe. **It must not set `recipesLoaded`**, or Receptek would think
      that its own load (sensitivity, photos) is done; keep its result separately and reuse it.
- [x] Run both suites, all of BoopKit, `EtelStoreTests` and `EtelStoreDeleteTests`: green. Commit; push.

## Step 3/10: Étel colours, drawings, common pieces

**Files:** create `ios/Boop/Etel/EtelLook.swift` and `ios/Boop/Etel/EtelArt.xcassets/**` (21 drawings), `ios/tools/genfood.py`;
modify `EtelFaces.swift`, `EtelRoom.swift`, `EtelSettingsKit.swift`, `PendingMeals.swift`; test `BoopTests/EtelLookTests.swift`.
Split the file if it helps (`EtelLook` values, `EtelArt` drawings, `EtelMarks` marks). **Depends on:** 1 (2 is already on the branch).

**Produces** (names as in the spike): `EtelLook.room`, `.lit`, `.soft`; `.etelSoft`; `EtelTone` + `.etelTone(_:quiet:lit:)`;
`EtelGroup.of(_:)`, `EtelGroupTile`; `etelNovaTone(_:)`; `etelMacroShares(_:_:_:)`, `EtelMacroLegend`, `EtelLevelBar`,
`EtelMacroLine`; `EtelGround`; `etelFoodArt(_:slot:)`, `EtelDish`, `EtelArtTile`; `EtelPoints`, `EtelScoreIcon`;
`EtelPill.dot = nil`. The new `EtelMacroTiles(coloured:)` (default false) goes away in step 8. `picture(of:)` comes from step 2.

- [x] Failing tests: `everyArtNameHasADrawing` (every name that `etelFoodArt` and `EtelGroup` can return resolves in the bundle);
      `allSixteenGroupsAndEgyebDiffer` (17 different art names); `aSnackBeforeNoonIsTheMorningTone` (11 → morning, 12 →
      afternoon, no hour → afternoon); `theDishNounWins` („Csirkés tészta salátával" → `teszta`, „Túrós zabkása
      áfonyával" → `kasa`); `macroSharesUse449` (10/10/10 → 4/17, 4/17, 9/17); `noMacrosGiveNoShares` (0/0/0 and any nil → nil).
      Also `everyCardFillReadsAtLeast45`: the `.etelSoft` white on each end colour of every tone and group, quiet too.
      It covers only the fills, so it does not replace measuring on screenshots.
- [x] Carry over with the calm values written out directly; remove `pick`, `calm` and the DEBUG hook. Set
      `EtelLook.room` on `EtelRoom`, and `EtelGround` as the background of its five sheet groups, as in the spike.
      Review the spike's regex text change in `EtelFaces` and `PendingMeals` line by line.
- [x] `EtelLookTests`, `EtelMaTests`, `EtelSettingsTests` green, the app builds. Commit; push.

## Step 4/10: Ma

**Files:** `EtelMa.swift`; tests in `EtelMaTests.swift`. **Accepted:** spec §3.4–3.5, `kor1-vegso-ma.jpg`,
`kor1-vegso-kicsi-nagybetu.jpg`. **Depends on:** 2, 3.

- [x] First list every control, field, VoiceOver label, swipe and long-press in main's `EtelMa` as a bd note (parity list).
- [x] Failing test for the pure rule `maRowShowsKcal(mealsInCard: Int) -> Bool`: 1 → false, 2 → true.
- [x] Carry over: meal tones (quiet for skipped and ahead, lit for now), hero and drinks, the tidier rows (68 pt picture,
      equal macro columns without pills, a line under the head), kcal and budget on one line where they fit, kcal only
      in the head, each meal's kcal beside its time when a card has several meals, the score icon (30 pt) and number
      (23 pt). Keep `.227`'s hook and taps. The row's VoiceOver label still says kcal and „N pont".
- [ ] Compare with the pictures: Pro Max at default size and SE at default, xxxL and AX5, including the open, skipped,
      drinks, water and supplement rows, hero page 2, and waiting and failed captures. Try row tap, swipe and
      long-press. Tick the parity list. `EtelMaTests`, `EtelDrinkRowsTests` green. Commit; push.
      *(2026-12-02, bd note 54: done except the long-press menu, not seen with the simulator tool, and the waiting and
      failed capture cards, which the preview data does not show. Picture 60 pt, not 68: the spike record and the
      accepted picture.)*

## Step 5/10: Receptek

**Files:** `EtelReceptek.swift`; tests in `RecipeDetailPageTests.swift` or a new `EtelReceptekTests.swift`.
**Accepted:** `kor1-vegso-receptek.jpg` and the SE pictures. **Depends on:** 2, 3.

- [x] Parity list. Test `slotLabelsMapToTheirMealTone` for `etelSlotTone(label:)`, with a fallback to `.base`.
- [x] Carry over: carousel photo 164 pt and carousel height 250 (the row stays `NKCarousel` outside any card, #142), row
      picture 84 pt, the category bar in meal tones, the entry tiles, readable carousel facts, names that do not break
      mid-word. Carousel cards use `large`, rows the row picture; a recipe without a photo gets its drawing.
- [x] Same picture sizes as step 4, including search, the menu filter, badges and states. Parity ticked. Commit; push.
      *(2026-12-02, bd note 56. Carousel cards ask for the large picture themselves (loadLarge had no caller yet).)*

## Step 6/10: Kamra and the pantry drawer

**Files:** `EtelKamra.swift`, `PantryItemDetail.swift`; tests in `EtelKamraTests.swift`.
**Accepted:** spec §3.6, `kor2-vegso-kamra-het.jpg`, `kor2-vegso-menu-fiok.jpg`, the SE pictures. **Depends on:** 3.

- [x] Parity list. Keep the existing Kamra tests green; add `theNovaMixKeepsItsWords`: every `shelfNovaMix` part has a label.
- [x] Carry over: group drawings on rows, chips and the drawer; the blue-violet NOVA scale with words; macro dots; add
      buttons 2 × 2 from xxLarge; numbers one per line from xxLarge; rows stacked at accessibility sizes; the drawer's
      tinted top card and coloured macro tiles; its evaluation sentence under the ring at accessibility sizes.
- [ ] Pictures as in step 4, plus search results, catalogue rows, all 17 groups, an estimated item and the states.
      Look again at the shrinking text on the add buttons at AX5 (not seen since its fix). Commit; push.
      *(2026-12-02, bd note 57: open — all 17 groups side by side, catalogue search rows and the drawer's evaluation at AX5
      were not seen; the rest was. Kept for step 9.)*

## Step 7/10: Hét and the weekly menu

**Files:** `EtelHet.swift` (not `HetDaySheet`; that is step 8), `EtelMenu.swift`, `EtelList.swift`, `EtelRoom.swift` (picture
wiring); tests in `EtelHetTests.swift`, `EtelMenuTests.swift`. **Accepted:** spec §3.6, `kor2-vegso-*`. **Depends on:** 2, 3.

- [x] Parity list. Failing tests for `enum HetBarStyle { case empty, gentle, plain, split }` and
      `hetBarStyle(_ d: HetDay) -> HetBarStyle`: nothing logged → `empty`; gentle with kcal → `gentle`, even with
      macros; 1 800 kcal with 0/0/0 → `plain`; with macros → `split`, today too. In `EtelMenuTests`: a snack
      labelled „Tízórai" → morning tone.
- [x] Carry over the bars (from zero; from the bottom protein, carbs, fat; legend; today's white frame; target number only
      above the chart), coral protein bars, coloured day cards, averages, menu and list cards, menu rows. A day still
      ahead is never openable: no tap and no button trait, as main's `.disabled(d.future)`, but its text stays readable.
      Prove the VoiceOver side in step 9.
- [x] The menu page sets `EtelLook.room` itself. From Étel it loads its photos with `loadMenuPictures`; from the Sunday
      review (no `EtelStore`) it keeps drawings. Menu card rows on Hét keep drawings, as accepted. The swap drawer gets
      the green ground. The shopping list (main list body) gets the carried-over text strengths.
- [ ] Pictures as in step 4, plus past weeks, page 2, over-target and gentle days, past menu days, the list card, the
      swap drawer, the menu from the Sunday review, and the menu approved, seeding and missing (`-evadMenu`).
      Look again at the wrapped menu card head (not seen since its fix). Tests green. Commit; push.
      *(2026-12-02, bd note 58: open — Pro Max default seen for Hét, the menu page and the swap drawer; SE and large
      sizes, past weeks, gentle days, past menu days, the menu from the Sunday review, approved / seeding / missing and
      the wrapped head were not seen. Kept for step 9.)*

## Step 8/10: The Étel pages the spike did not show

**These are in the approved spec (§5) and no accepted picture shows them; the owner's plan OK covers them.** Step 1
already reaches most of them: `NKSheetFrame` and `NKAreaSubPage` read the look, so the work is checking each one and
finishing what does not inherit it. **Depends on:** 4–7.

**Inventory. Open every row, take a picture and tick it in the bd note:**

| Kind | Pages (files in `ios/Boop/Etel/`) |
|---|---|
| Sub-pages | recipe (`RecipeDetail`); meal and drink (`MealDetailPage`); shopping list, past lists, usual items (`EtelList`) |
| `NKSheetFrame` drawers | composer, all stages and entrances, and its unavailable page (`Composer`); „Ezt főztem" (`CookedCapture`); recipe import and its review (`RecipeImport`, `RecipeReviewBody`, `ReviewOtherPicker`); `RecipeWorkshop`; `PantryAdd`, its unavailable page and „Pontosítom"; `SkipSheet` (skip and gentle mode); `HetDaySheet`; `SupplementGroups` |
| Settings (calm, accents only) | `DietSettings`, `RhythmSettings`, `SensitivitySettings`, the frame in `EtelSettingsKit` |
| Own dark ground today | `DimensionSheet`, `ScoreDimensionDetail`, the glucose drawer (`GlucoseViews`), the composer opened from the meal page, the food form in `RecipeReviewBody`, `EtelSettingsKit`'s presentation, `ServingConfirm` and the non-camera parts of `BarcodeScanner` |
| Already seen, look again | weekly menu, pantry item |

- [x] Compare the table with `grep -rnE 'NKSheetFrame\(|NKAreaSubPage\(|presentationBackground|\.sheet\(|fullScreenCover' ios/Boop/Etel`; add anything missing.
- [x] Replace the near-black ends with `EtelGround`. Camera views and dark button text stay as they are.
- [x] `EtelMacroTiles` shows the macro colours everywhere in Étel; delete the `coloured` parameter. The same
      for the remaining macro marks on these pages (always `EtelPalette.dayMacro`, always with a label).
- [x] **Evaluation** on the recipe, meal and pantry pages: graphics, colours and layout stay; the cards and drawers around
      them get the Étel fill and ground, and failing small text gets `.etelSoft`. `DimensionGrid` names: first record a
      reading, then `.etelSoft`, then ≥ 4.5 on both phones. At AX5 a name must not be cut („Ajánlá sok").
- [x] **Meal page:** its head uses `store.large(…)` with `store.picture(of:)` while loading: own photo, else the single
      recipe's photo, else today's painted sky (no drawing in the head). A head photo is sky, so it keeps its toning and
      shade. The recipe head uses `large`.
- [x] `MealComposerSheet` sets `EtelLook.room` itself, so „+" (`Shell/ShellView.swift`) opens the same composer, without a
      dark edge. Change only its background there if a picture proves it is needed. Water and the supplement drawer from
      „+" live in `Capture/`, outside Étel, and stay as they are.
- [ ] Every inventory row: Pro Max and SE at default size, SE at xxxL and AX5, contrast measured, parity against main.
      Fix only layout breaks and readability within the accepted look. Anything else the owner would see and has not
      approved (this plan's OK included) goes to the fő session as **one** question. Run `RecipeDetailPageTests`,
      `MealDetailPageTests`, `ScoreBlocksTests`, `RecipeImportReviewTests`, `RecipeReviewTests`, `MealComposerTests`,
      `EtelSettingsTests`: green. Commit; push.
      *(2026-12-02, bd note 63: open — Pro Max default seen for 14 rows; SE and large sizes, the recipe page with data,
      the composer from „+", barcode/serving, list pages and DimensionGrid at AX5 not seen. Kept for step 9.)*

## Step 9/10: Full check and fixes

**Files:** only fixes in files steps 1–8 touched. Write the evidence to
`docs/superpowers/specs/assets/etel-szin/epites-ellenorzes.md` (item, how, build, result). **Depends on:** 8.
If checks outgrow one session, hand off as `9/10+`.

- [ ] Go through checklist sections A–E below; note „pass" only with evidence. The „tool" is the word-contrast tool plus
      the pixel tool in the shared notes folder (`etel-proba-6-eszkozok`, `…-7-…`); if it is gone, measure pixels.
- [ ] Test a real network cut (not only the preview flag): stored photos and in-memory content stay on screen.
      LuLu blocks live calls on the simulator, so prove this with the stub tests and on the phone in step 10.
- [ ] Instruments (Animation Hitches and Allocations), Release build on the Mac's simulator: scroll Ma and Receptek with
      30 photos of 1600 px, top to bottom three times, on main and on the branch, same device and data. No new hitch
      source, no photo decoding on the main thread, peak memory not above main's. A simulator is a comparison, not proof
      for the phone; repeat on the phone in step 10.
- [x] Repeat step 1's other-room pictures against a fresh build of current main. Run both full suites (BoopKit, Boop) on
      a clean, session-owned simulator and the spike-remnant gate. Commit; push.
      *(2026-12-02, bd note 65 and `epites-ellenorzes.md`: the A–E round is partly done, its open items are listed there;
      the network cut and Instruments were not done. These three boxes stay open.)*

## Step 10/10: Review, docs, ship

**Depends on:** 9; the phone install also on `.230`'s slot.

- [ ] Merge `origin/main`; check the overlap and the `.227` list again. **Final fresh-context review** on the most capable
      model: give it the branch diff, spec, plan and pictures, not our conclusions. Critical and Important: failing test
      first where logic allows, else a before/after picture. Minors → tickets under `mezo-r36n9`. Re-run touched suites,
      and both full suites after any fix or a merge that touched `ios/`.
- [ ] **Docs:** `docs/features/boop-ios.md` (Étel room, photos, kit look §3 and §7, tests §8, decisions and traps §9, key
      files §10); the note that the rest of Étel follows #140 there and in `EtelPalette.swift`; the index row in
      `docs/features/README.md`; a dated milestone entry in `docs/milestones/roadmap.md`; the Étel exception to
      „colour only in the sky and the orbs" in the boop skill (§2 and the §6 block), `CLAUDE.md`'s Napkelte line and
      playbook §9. Old specs are never edited. `ios/README.md` only for flags that ship. No backend feature doc changes.
- [ ] **Handbook** `docs/boop-handbook/06-etel/`: `00-attekintes`, `01-etel-szoba-ma`, `02-etkezes-rogzitese`,
      `03-etkezes-ertekelese`, `05-receptek`, `06-kamra`, and any other page whose description the new look makes untrue;
      the weekly menu and shopping list wherever they are described. `_funkciok.json`: no change, no server function moves.
- [ ] **Decisions, rows by hand onto main's files (never copy a whole file over main's):** `14-decisions.md` and
      `_dontesek.json` already have (on our branch) the B direction and the stock photos, as #144 and #145 (both were lost in an earlier merge with main, whose own #144 and #145 are the per-day records; re-added by hand on 2026-12-02 as #187 and #188). `_dontesek.json`
      keys carry no numbers. **Missing from both:** (1) calm strength; (2) the tidier meal card, one-line kcal and budget,
      kcal only in the head, each meal's kcal beside its time in a several-meal card, large score; (3) the orb with a
      spark as the score icon; (4) round 1 accepted; (5) round 2 accepted: Kamra group colours and drawings, separate
      NOVA scale, Hét bars from zero split by macros, coloured menu and pantry drawer; (6) the owner's answers to this
      plan. Related ones may share a row, but every choice must be there.
- [ ] *(Done by hand 2026-12-02: the highest number on main was #186, so ours are #187–#195 — direction B, stock photos, calm,
      tidier card, spark orb, round 1, round 2, plan OK, run-it-through; #144 and #145 had been lost in a merge.)*
- [ ] **Renumber ours at merge:** main uses #144–#146 and `.227`'s branch already uses **#147**, so do not write numbers
      in advance. Take the highest number then on main and give ours the next ones in date order. Leave main's and
      `.227`'s rows alone. Update spec header and §3.1–3.2, `14-decisions.md`, this plan, and `_dontesek.json` or other
      new text if they quote a number. Check: `git diff origin/main --name-only | xargs grep -nE '#14[4-9]|#15[0-9]'`
      and read each hit; `grep -oE '^\| [0-9]+ ' 14-decisions.md | sort | uniq -d` (in its folder) prints nothing new
      compared with main. bd notes are history: add one note with old → new numbers.
- [ ] `_jegyek.json`: update the `.229` row (by hand onto main's file). Keep `mezo-r36n9.61` open; note there that the
      Étel photo part is done and what remains. Run `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs`
      (0 errors, 0 stale).
- [ ] Red-main check, `git fetch`, then a local `--no-ff` merge on a detached `origin/main`. Regenerate the codemap
      after it, run the touched suites, `git push origin HEAD:main`, fast-forward the primary checkout (boop skill §3).
      No PR, no server deploy. Delete `feat/boop-etel-szin`. Then look at main's CI once; red outranks everything.
- [ ] Add `_kiadasok.json` (key = the merge commit's short sha), commit, push.
- [ ] **Phone:** confirm `.230` released the slot, say so before installing, then `ios/scripts/install-on-phone.sh` from
      current main. Walk section F below with the owner's unlocked phone. No pictures of personal data in the repo. If
      the slot is busy, label the ticket `allapot:elesitesre-var`, keep it open and report honestly.
- [ ] Tick the ticket's acceptance list with evidence, close it when **every** item passes, run
      `node scripts/check-beads-backup.mjs --fix` and `bd export -o .beads/issues.jsonl` (the script misses changes that
      are only in notes or acceptance; the repo is public, so read the diff by issue first), commit, `git pull --rebase && bd dolt push && git push`. Notion **once** through
      `boop-notion-sync`: `check` exits 0, commit and push `_notion-state.json`, `unlock`. Hungarian report and záró
      blokk. Clean up this series' own simulators, also „Boop · etel-szin" 982EC1A7 from the first audit if it exists.

---

# *Kész, ha…* (also in the ticket's acceptance field)

Nothing here has passed yet, including what the spike looked at: its pictures were made from throwaway code.

**A. What the owner sees**
- [ ] A1 Ma, Receptek, Kamra, Hét, weekly menu and pantry drawer match the accepted `kor1-vegso-*` and `kor2-vegso-*` pictures; values exact. *Evidence: side-by-side pictures, a list of value changes (empty or with a measured reason).*
- [ ] A2 Every row of step 8's inventory: green to the end, tinted cards, macro colours; settings calm; evaluation graphics unchanged. *Pictures per row.*
- [ ] A3 Meal picture order (own → single recipe → drawing), also while loading, on Ma and the meal page (there: own → single recipe → painted sky). *`EtelPictureTests`, pictures.*
- [ ] A4 States: empty, loading, error, offline, gentle mode on the four tabs and wherever else they exist; over budget on Ma and over target on Hét; also menu, waiting and failed captures. Pro Max and SE at default size, and SE at xxxL and AX5. *Pictures.*
- [ ] A5 Everything the spike did not look at: hero page 2 on Ma and Hét; list card; swap drawer; menu from the Sunday review; past menu days; search, catalogue rows, all 17 groups; `EtelScoreRing` everywhere; full pages to their end; the small fixes not seen again (Kamra add buttons at AX5, menu card head, menu height, sub-page shade, settings text, dimmed pills). *Pictures.*
- [ ] A6 SE and Pro Max at default, xxxL and AX5: nothing cut, no overlap, no word broken in the middle; „Szokásos" fits its tile. The shared tab bar's own cut labels („Receptek", „Kamra") are the known exception and a follow-up. *Pictures.*
- [ ] A7 No emoji, no "Mezo" in visible strings, no red judgement, no carousel in a card, no new no-card layout. *Grep and review.*

**B. Accessibility**
- [ ] B1 Contrast on real screenshots: small text ≥ 4.5, large text and marks ≥ 3, on Pro Max and SE at default, xxxL and AX5, in every state; `DimensionGrid` names ≥ 4.5 (were 3.07–3.23). Known exception: the shared tab bar. *Table from both tools.*
- [ ] B2 VoiceOver on every touched control: label, value, trait, order; Ma rows say kcal and „N pont"; Hét bars say their macros; a day still ahead is not a button; pictures are hidden; nothing is read twice. *Accessibility audit and a spoken walk; note per page.*
- [ ] B3 Reduce Motion: nothing new moves, nothing breaks. *Recording or pictures.*
- [ ] B4 Reduce Transparency: cards and grounds opaque, text readable over bars. *Pictures, measured.*
- [ ] B5 Increase Contrast: secondary text full white, stronger card edges; `headInk` and `headShade` readable. *Pictures, measured.*
- [ ] B6 Colour-blind check (protan, deutan, tritan, greyscale): macros, meal tones, 17 groups and NOVA can be told apart by label and lightness. *Filtered pictures.*

**C. Performance**
- [ ] C1 Instruments on Ma and Receptek with 30 large photos, against main: no new hitch source, no photo decoding on the main thread, peak memory not above main's; smooth on the phone. *Trace summary, not personal data.*
- [ ] C2 Photos are downsampled, stored per account, shown at once and revalidated with ETags; replaced, deleted and other-account photos are never shown. *`FoodPhotoStoreTests`.*
- [ ] C3 Ma loads only the recipe photos it needs, after the day is visible; no new work at app launch. *`EtelPictureTests` request counts.*
- [ ] C4 In-memory content stays on screen during a reload and after a failed one, with the net really cut. *Tests and phone.* (Saved lists: out of scope, §Data.)

**D. Parity and other rooms**
- [ ] D1 Every control, field, tap, swipe, long-press and VoiceOver action of each touched page, against main's list (after `.227`). Only spec §3.4–3.6 changes differ. *Ticked parity lists.*
- [ ] D2 Every shared parameter defaults to today's look, and no other room changed. *`RoomLookTests`, before/after pictures, empty difference beyond noise.*
- [ ] D3 After the `.227` merge its meal page, glucose card and drawers work as accepted: tap, open, edit, delete, undo. *Its tests and pictures.*
- [ ] D4 No server, API, database or scoring change; no spike remnant. *Empty `git diff origin/main -- backend api`, clean gate grep.*

**E. Gates and review**
- [ ] E1 BoopKit and Boop `xcodebuild test` green on a clean, session-owned simulator. *Counts from the final commit.* Backend ITs and `ArchitectureTest` do not apply, because D4 is empty.
- [ ] E2 `gen-codemap` run after the merge; `lint-docs` 0 errors and 0 stale. *Output.*
- [ ] E3 Final fresh-context review on the most capable model: Critical and Important fixed, minors filed. *Review result, ticket ids.*
- [ ] E4 Docs, index row, milestone entry, handbook pages, the Étel exception in the rules, decision rows complete, numbers unique and every reference updated. *Diff and duplicate check.*

**F. Shipped**
- [ ] F1 `.230` released the phone; `--no-ff` merge pushed; main's CI looked at; no server deploy needed. *Sha, CI run.*
- [ ] F2 Installed from main and walked through: all four tabs, every kind of page in step 8, capture from „+", scrolling, real offline use. *Walk notes without personal data.*
- [ ] F3 **All 30 uploaded recipe photos looked at in the app:** right dish, crop, natural colour, text readable, on cards, rows and pages. *Count n/30, problems listed. Replacing a photo in production needs its own owner OK.*
- [ ] F4 `_jegyek`, `_dontesek`, `_kiadasok`, tracker backup, one Notion sync (`check` exits 0), unlocked; Hungarian report; záró blokk. *Output.*

---

# Follow-ups: code read on `origin/main` (`a0ec3e6c2`), nothing created or fixed

| Follow-up | What the code does | Recommendation |
|---|---|---|
| Tab bar: unselected labels about 2.4–4.5; cut labels at AX5 | shared `NKAreaBar`, unselected items white 65 %; every area uses it | **Own ticket, own short spike.** It changes every room. |
| „Még üres a recepttárad" after a failed or offline first load | a failed load sets `recipesLoaded` with an empty list; `etelTabVerdict` gets only the list, never `recipesProblem` | **One separate small ticket for the three titles:** failed first load is not „empty". |
| „Még üres a kamrád", same case | same pattern with `shelfLoaded`, `shelf` and `shelfProblem` | same ticket |
| „−120 kalória van még hátra" over budget | `etelVerdict` prints the negative number; `EtelMaTests.overBudgetIsANegativeNumberAndNeverAReproach` pins it, so it is a chosen text, not a slip | same ticket, but the new wording needs the owner's choice |

Why separate: the spec says no function changes, and the parity check (D1) stays clean that way. The owner may still
choose to have the titles built here. They would then be an extra step after step 8 with failing tests first, and A4
and D1 would change. The tab bar does not go in: it changes all rooms.

# What the owner would notice beyond the accepted pictures (covered by the plan OK)
1. The Étel pages in step 8, in the same look. Evaluation graphics stay, but their cards and drawers turn green and
   faint words get lighter. The recipe page and composer also get coloured macro tiles.
2. The meal page's head shows the recipe's photo when the meal is exactly one recipe and has no photo of its own.
3. A drawing may show for a moment until a photo arrives. The menu opened from the Sunday review shows drawings.
4. Stronger text and card edges with Increase Contrast; small layout or tone fixes where a check fails.
5. The composer opened from „+" is green too; water and supplements from „+" stay as today.

# Plan check
Spec §3.1–3.2 → 3, 10 · §3.3–3.5 → 3–5 · §3.6 → 6, 7 · §5 tones, macros, cards → 3–8 · page ends, drawers → 1, 3, 7, 8 ·
photos, meal picture → 1, 2, 4, 8 · drawings → 3 · tabs, menu → 5–7 · sub-pages → 8 · text → 3–9 · §6 → 2, 9, 10 ·
§7 → 1 and the gates. Spike files: kit → 1; `EtelLook`, art, faces, settings text, pending → 3; room → 2, 3, 7; Ma → 4;
Receptek → 5; Kamra, item → 6; Hét, menu, list → 7; `genfood.py` → 3; `EtelMinta`, `PreviewTransport`, `sheet.swift` → not shipped.
