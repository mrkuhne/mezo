# Boop — egységes oldalváltás (mezo-r36n9.358)

Spec and plan in one (small visible change, one owner OK). Spike: branch `spike/boop-atmenet`, `-previewAtmenet YES`
(owner OK 2026-12-10: „Igen, mehet a terv”, option 2 „Kinyílás kártyából”).

## What the owner gets

Every page in Boop opens and closes the same way, like a built-in iPhone app:

- **A page opened from a card or tile zooms out of that card**, and closes back into it (pull down, pinch, or swipe).
- **A page opened from a row or button slides in from the right**, the page behind shifts aside (system push).
- **Every page can be swiped back**: from the left edge, or from anywhere on the content (iOS 26).
- Unchanged: short forms and pickers stay bottom **sheets**; flows that take over the screen stay **full-screen
  covers** (Rutin wizard, workout briefing/player/ceremony/result, camera, check-in moments, weekly review, Tudás
  review deck, Connect flow, capture). Reduce Motion: no zoom — the system's own reduced push.

## Codebase terrain

- Shell `ios/Boop/Shell/VilagosShell.swift`: native `TabView` (4 tabs + „+”), and five **layers** in a `ZStack` over
  it — room, score, chat, Testadatok, A heted — each `.transition(.move(edge: .trailing).combined(with: .opacity))`,
  no swipe back. Layers were chosen so the shell's own sheets/covers stay free to present (`boop-ios.md` §9); pushes
  do not consume a presentation, so this still holds.
- 54 `fullScreenCover`s: ~30 are really pages (inventory below), the rest are flows/camera.
- Ad-hoc zoom in two places (`PlanZoom` in `Edzes/EdzesRoom.swift`, `EdzesTerv/PlanPreview.swift`,
  `EdzesTerv/WeekReviewDeck.swift`, `Edzes/Mezociklus/MezoCurrentCard.swift`).
- Deployment target iOS 26: `navigationTransition(.zoom)`, `matchedTransitionSource`, content swipe-back available.
- Spike finding: our pages hide the system bar; the system edge swipe needs the pop recogniser's delegate reset
  (`AtSwipeBack` probe) — verified working with hidden bars, edge and mid-screen.

## Design

1. **Kit** — new `ios/BoopKit/Sources/BoopDesign/Vilagos/VKTransition.swift`:
   - `\.vkZoom` environment namespace (one per navigation stack), `.vkZoomSource(_ id:)` (card side, clipped to
     `VK.cardRadius`), `.vkZoomPage(_ id:)` (page side; Reduce Motion → plain push).
   - `.vkPage()` — every pushed page: hides the navigation bar and the tab bar (+ the „Kérdezd Boopot” accessory),
     installs the swipe-back probe. Pages keep drawing their own back button; its action becomes `dismiss()`/pop.
2. **Shell** — each tab gets its own `NavigationStack(path:)` of `ShellPlace`; `open(place)` pushes onto the
   current tab (or selects the tab first, as today), `.tab(t)` pops to root. The five layers become
   `navigationDestination(for: ShellPlace.self)`. Router destinations (`shellPlace(for:)`, notifications, „+”) keep
   working through `open`. The room's raised floating „+” moves into the room page's overlay.
3. **Zoom sources** — Ma cards that open a room, a score page, A heted or Testadatok; meal/recipe/pantry cards in
   Kaja/Étel; the Mezociklus block cards; Évad and Pénz tiles. IDs are the destination value, unique per stack.
   The existing `PlanZoom` sites move onto the kit (same look).
4. **Covers → pushes** (`fullScreenCover(item:)` → `navigationDestination(item:)` at page level, `.vkPage()` on
   the page): `Kaja/KajaPage` (meal, recipe, pantry), `Etel/EtelMa` (meal), `Etel/EtelRoom` (Hét subpages,
   recipe), `Etel/EtelList` (sub), `Kapacitas/AtrendezesPage` (Minden hatása), `Nap/NapView` (Átrendezés),
   `Edzes/EdzesRoom` (`$page`, éves terv), `Edzes/EdzesBlokk` (muscle weeks), `Edzes/Mezociklus/{MezoKit,
   MezoDetailPage,MezoHomePage}` (detail, report, builder), `EdzesTerv/PlanPreview` (block load, pages),
   `Evad/EvadRoom` (subs), `Penz/PenzRoom` (pages), `Tudas/TudasPage` (screen), `Ma/MaPage` (Rutin page).
5. **Covers that stay but host pages** get their own `NavigationStack` so their children push:
   `Evad/Review/WeeklyReviewFlow` (menu, Minden hatása), `Nap/DaySheet` (Átrendezés, it is a sheet).
6. Sheets: untouched.

Rejected: a hand-made slide + drag layer in the `ZStack` (re-implements what the system gives, never feels quite
native); zoom on rows (the owner's choice: zoom only from cards).

## Steps (each a commit on `feat/boop-atmenet`)

1. Kit `VKTransition.swift` + `-previewKit` entry; build.
2. Shell: per-tab stacks, the five layers as destinations, tab bar/accessory hidden on pushed pages, floating „+”.
   Simulator check of every route (Ma cards, Napló, Test rows, „Kérdezd Boopot”, a notification route).
3. Ma zoom sources + Rutin page push.
4. Étel / Kaja conversions + zoom sources.
5. Edzés / Mezociklus / PlanPreview conversions, `PlanZoom` onto the kit.
6. Évad, Pénz, Tudás, Kapacitás, Nap conversions; the two hosting covers get stacks.
7. Docs, gates, final review (most capable model), merge, install on the phone, walk-through.

## Risks

- `navigationDestination` in a view that is not inside a stack silently does nothing → every converted host is
  checked for call sites outside a stack (sheets, previews); those keep a stack of their own.
- Tab bar / accessory visibility on pushed pages — verified in step 2 before anything else moves.
- Two destinations of the same type in one stack → each host uses its own item type.

## Kész, ha…

- [ ] Every page opened from a card zooms out of it and back; every row/button page pushes; every pushed page swipes
      back from the edge and mid-screen — walked on the simulator for each converted host (list above).
- [ ] Sheets and the flows listed as „stay” are unchanged; the workout player still opens over the Edzés tab from a
      notification; the „+” opens capture from every page.
- [ ] Parity: every control and data field of each touched screen still present; no back button lost; no behaviour
      change outside this spec.
- [ ] Reduce Motion: no zoom, plain push. Largest Dynamic Type: back buttons reachable. VoiceOver: zoom-source cards
      keep their labels and the button trait; the back action is announced.
- [ ] Smooth: no dropped frames visible on the heaviest touched screen (Étel Ma, Mezociklus) during open/close.
- [ ] Smallest iPhone width checked on Ma → room and a meal page.
- [ ] Gates: `xcodebuild test` BoopKit and Boop green; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`
      0 errors / 0 stale.
- [ ] Docs: `docs/features/boop-ios.md` (navigation section + §9 presentations rule updated), handbook page, release
      row, decision row (#: one transition everywhere).
- [ ] Shipped: merged to main, installed on the phone and walked through.

## Amire most adsz engedélyt

- Merge to main and install on the phone when the checklist is green.
- Editing `ios/Boop/Ma/**` and `ios/Boop/Shell/VilagosShell.swift`, claimed by mezo-r36n9.342 — that work merged
  and reported „Series complete” on 2026-12-10; its claim is stale.
- No server change, no deploy, no production data change.
