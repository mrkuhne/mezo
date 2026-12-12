# Boop egységesítés (round 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline. Steps use checkbox syntax.

**Goal:** one page head, one transition, one loading look, one button and one sheet style on every reachable Boop page.

**Architecture:** the five pieces live in `ios/BoopKit/Sources/BoopDesign/Vilagos`; pages call them and their local copies are
deleted. In-place sliding layers become pushed pages. `MorningStore` shows the day's last brief from `ServerCache` first.

**Tech Stack:** SwiftUI (iOS 26+), BoopKit, Swift Testing / XCTest as the neighbouring tests use.

**Spec:** `docs/superpowers/specs/2026-12-12-boop-egyseges-design.md` · **Spike (look is approved):** `spike/boop-egyseges`

## Amire már engedélyt adtál (2026-12-12: „mehet a terv és végrhajtás”)

Merge to main and push, installing on the phone, files listed by `.342` (its pages are merged; the owner's scenes stay).
Nothing here touches production data, costs money or deploys a backend. The phone must be unlocked for the install.

## Global Constraints

- Head 44 pt glass button, title `title2` bold, one true line; buttons pinned, title scrolls. Ma keeps its date-only head.
- Card → zoom, row/button → push, swipe back = one step. Skeleton waits 200 ms, only with nothing saved.
- Press 0.96 + dim + light tick; Reduce Motion: dim only, skeleton still. Haptics never on scrolling or page changes.
- Button 54 pt, sheet radius 34 / `VK.ground` / grabber / `.vkScheme()`. Colours only from `VK`. No lost control or field.
- Out: Étel composer/recipe/meal/pantry pages, hidden areas, `ios/Rpg`. `Szokasok/**` (`.380`): only head, spinner, transition.

## Review Focus

1. Offline start with yesterday's saved brief → never shown as today (Task 2 test).
2. Sign-in as another account → never the previous account's brief (cache folder is per user; Task 2 check).
3. Back from an item opened on a sub-page → that sub-page, not the root (Task 3 walk: search, score, factor, goals).
4. A toast fired while a sub-page is open → visible on the sub-page (Task 3: each pushed page carries `.vkToast`).
5. Largest text size → the title wraps beside the button and covers nothing (Task 6 walk).

### Task 1: The kit

**Files:** create `Vilagos/VKPage.swift` (head, bar, round button, `VKMotion`, `VKPressStyle`), `Vilagos/VKSkeleton.swift`;
modify `Vilagos/VKSheet.swift`; test `BoopKit/Tests/BoopDesignTests/VKPageTests.swift`.

**Produces:** `VKPageHead(_:line:)`, `.vkPageBar(onBack: (() -> Void)?, trailing:)`, `VKRoundButton(_:label:action:)`,
`VKMotion.press/change/reveal`, `VKPressStyle()`, `VKBone(_:height:radius:)`, `VKSkeleton(_:content:)`,
`VKSkeletonCard(padding:content:)`, `VKSkeletonList(_ label:, heights: [CGFloat])`, `.vkShimmer()`,
`VKShimmerPhase.center(at: TimeInterval) -> Double`, and
`VKButton(_:style:icon:trailing:busy:height:action:)` with `Style { primary, secondary, destructive, hue(VKHue) }`
beside the existing `primary:` initialiser. `vkSheetStyle(_:)` adds `.vkScheme()`.

- [ ] Take the spike's `VKPage.swift`; split out the skeleton; add the button styles.
- [ ] Test: `VKShimmerPhase.center` runs −0.4 → 1.4 over 1.9 s and repeats; `VKBone.radius` is half the height up to 34 pt, else 12.
- [ ] Kit tests green; commit.

### Task 2: Ma shows the saved brief

**Files:** `BoopCore/Morning/MorningClient.swift`, `Boop/RootView.swift`; test `MorningClientTests.swift`.

**Produces:** `MorningStore(client:calendar:cache: ServerCache? = nil, onUnauthorized:)`; endpoint key `"brief"`. The wire
payload is stored (the `Brief` model is not `Codable`), keyed by the requested local day.

- [ ] Failing tests: `savedBriefShowsWhileFreshFails` (cached today + offline → brief set, problem `.offline`);
  `yesterdaysSavedBriefIsNotToday` (cached under yesterday → brief nil); `freshBriefReplacesSaved`; `decidedObservationStaysOut`.
- [ ] Implement: in `load`, only when `brief == nil`, read today's entry (max age 24 h) before the fetch; store after it.
- [ ] Tests green; commit.

### Task 3: Head and transition on every page

**Files:** Kaja, Testadatok, Alvás, Sport, score (from the spike), then `SulyRoom`, `AHetedPage`, `SzakertokPage`,
`MezoHomePage`, `MezoDetailPage`, `NapiMozgasPage`, `EdzesFulWeekPlan`, `EdzesRoom` (`fulLayer`), `RutinHub`,
`SzokasokRoom`, `SzokasHabitPage`, `LancSzerkeszto`, `BoopTabView` (button size only: the chat keeps its own toolbar),
`NapView`; delete `KVBackButton`, `VKTopButtons`, and the page-only wrappers that add nothing.

- [ ] Apply the spike commits without their `spikeLoading` switches; the Alvás / Sport lines state a real fact or are left out.
- [ ] Convert `fulLayer` to `navigationDestination`; a day hop changes the page's value, not the stack.
- [ ] Every pushed sub-page shows the host's toast. Build; commit.

### Task 4: Loading on every page

**Files:** Ma, Napló, Kaja, Testadatok (from the spike), Edzés today card, Sport, Napi mozgás, A heted, Tudás, Rutin hub,
Szokások, the block builder's and plan's full-page spinners, Kaja search and goals.

- [ ] Page-level spinners and redacted blocks → `VKSkeleton` in the page's shape. Keep spinners inside buttons, rows,
  wizard answers and Boop's „gondolkodom” states.
- [ ] Debug launch switch `-holdLoading YES` (documented in `ios/README.md`) holds Ma, Kaja and Testadatok loading.
- [ ] Build; commit.

### Task 5: Buttons and sheets

- [ ] Replace `VKWButton`, `MezoButton`, `NaploPillButton`, `EdzesFulBigButton` with `VKButton`, delete them. `NaploPillButton`
  and the small pills stay content-wide where they were (`.fixedSize()`); the workout player keeps its 56–60 pt heights.
- [ ] `VKChip`, `UjBlokkPillButton`, `VKTile` get `VKPressStyle`; `VKChip` ticks with selection.
- [ ] Reachable sheets on `VK.ground` → `vkSheetStyle`; `NK.ground` sheets reachable from the shell too. Étel grounds stay.
- [ ] Build; commit.

### Task 6: Gates, review, ship

- [ ] `xcodebuild test` BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] Simulator walk: every page of Task 3 and 4, dark and light, largest text, smallest iPhone, Reduce Motion.
- [ ] One fresh-context review on the most capable model; fix; re-check only what changed.
- [ ] Docs: `boop-ios.md`, Világos spec §12.6d pointer, handbook, `_jegyek`, `_dontesek`, `_kiadasok`.
- [ ] Merge `--no-ff` → push → install on the phone → Notion → follow-up issues (round 2 Étel, empty/error states, refresh).

## Kész, ha…

- Every reachable pushed page has the shared head and one-step swipe back; no `.transition(.move(edge: .trailing))` page layer left.
- No page-level spinner or redacted block on reachable non-Étel pages; Ma shows today's saved brief before the network answers.
- The four button copies are gone; buttons sink and tick; reachable sheets share one style.
- Both test suites, codemap and docs lint green; walked in both looks, large text, small phone, Reduce Motion.
- Merged, installed, Notion in step.
