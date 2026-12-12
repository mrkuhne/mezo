# Boop — one head, one motion, one loading look, one button, one sheet (round 1)

**Issue:** `mezo-r36n9.405` · **Spike:** branch `spike/boop-egyseges` (throwaway) · **Status:** waiting for the owner's OK

## Intent

Owner, 2026-12-12: the pages should have uniform UI elements, design, animations, loading skeletons and motion.
An audit found one colour family but no shared rule for five things. Round 1 gives each **one kit piece** and moves
every reachable page onto it. The order follows the audit (the owner said „csináld” when asked what bothers him most).

**Success:** going from page to page, the back button, title, transition, loading look, button feel and sheets never
change. A swipe back always goes exactly one step.

**Non-goals:** the Étel composer, recipe, meal and pantry pages (round 2); hidden areas (Pénz, Levél, Évad, Kapacitás,
Emlékeztetők); `ios/Rpg`; widgets, Watch; new features; unifying all ~100 animation curves, empty/error states and
pull-to-refresh (filed as follow-ups).
**Anti-goals:** a lost control or data field; a painted scene, area hue or drawn icon flattened for uniformity; a skeleton
over content the phone already has.

## Approaches

| | What | Trade-off |
|---|---|---|
| **A. Kit pieces + migrate every reachable page** (chosen) | five pieces in `BoopDesign/Vilagos`, old copies deleted | touches many files; the only one that stays uniform |
| B. Fix only the worst pages | smaller change | the copies stay, the next page picks one at random |
| C. Apple's own bar, buttons and sheets | least code of our own | drops the approved look (§12–13 of the Világos spec) |

Chosen by the session: the owner handed over the how.

## The five standards

1. **Page head** — `VKPageHead(title, line:)` + `.vkPageBar(onBack:trailing:)`. 44 pt glass back button top-left, the title
   beside it (`title2` bold), one quiet line under it, at most one 44 pt button on the right. The buttons are pinned; the
   title scrolls away. Dial pages (Alvás, Sport, Súly, scores) use the same head, the dial follows. The four tabs keep the
   approved calendar head; **Edzés now says „Edzés”**, with the day moved into the line („Ma · december 12., szombat”).
   Ma keeps its date-only head. `onBack` is optional. The line must be a true fact of the page, never filler.
2. **Motion** — decision #232 without exceptions: card → zoom, row/button → push, swipe back = one step. The in-place
   layers become pushed pages: Kaja search / goals / score / factor, Testadatok → Heti tanulás, Edzés custom workout and
   day movement. A page opened *from* a sub-page registers its destination on that sub-page (the spike showed that on the
   root it replaces the sub-page, so back skipped the search). Step changes inside wizards and covers stay.
   `VKMotion.press / change / reveal` are the only curves new or touched code uses.
3. **Loading** — `VKSkeleton`, `VKSkeletonCard`, `VKBone`. Only for a first load with nothing saved; saved content shows
   at once and refreshes behind it. Shaped like the final page, real title and back button visible. Appears after 200 ms,
   one slow light passes over all cards together, cross-fades into the content. Reduce Motion: still. VoiceOver: one
   label. While loading, nothing may claim „Nincs mai adat”. Small spinners remain only inside a button or a row the
   user has just triggered.
   **Ma gets a saved copy:** `MorningStore` keeps the last brief in `ServerCache` like the other stores; same day only,
   cleared on sign-out, and the note „Nem frissült” stays as today.
4. **Button** — `VKButton` gains `busy` and `.destructive`, a `VKPressStyle` (sinks to 0.96, dims, light tick;
   Reduce Motion: dims only), the full capsule as tap area. 54 pt. It replaces `VKWButton`, `MezoButton`,
   `NaploPillButton`, `EdzesFulBigButton`; the tinted start button keeps its hue as a variant. Small pills (44 pt) and chips
   keep their size and get the press feel. Haptics: press = light, choice = selection, saved = success, failed = error;
   never on scrolling or page changes.
5. **Sheet** — `vkSheetStyle` (ground, radius 34, grabber, `.vkScheme()`) on every reachable sheet. Exceptions: the Étel
   composer ground (round 2) and drawers with their own height, which keep the height.

## What the spike proved (simulator, sample data)

- Head on Kaja, Alvás, Sport, score, Testadatok, Heti tanulás, Edzés; skeleton on Ma, Kaja, Testadatok; dark, plus light
  on Ma, Kaja and score.
- Ma → Kaja → goals → swipe → Kaja → swipe → Ma; Kaja → search → recipe → swipe → search → swipe → Kaja.
- **Not proved:** haptics and the press feel (need the phone), Reduce Motion, large type, the smallest iPhone, sheets,
  the Edzés layers, an interrupted swipe. A Kaja page opened by the debug launch argument did not swipe back; opened
  from its card it did. Check the other card-less openings (the „+”, notifications, links) in the build.

## Prior art

- Apple HIG, [Loading](https://developer.apple.com/design/human-interface-guidelines/loading): show something at once,
  placeholders replaced by content. Adopted. The 200 ms wait is our own number; Apple gives none.
- Developer Forums [818848](https://developer.apple.com/forums/thread/818848),
  [807715](https://developer.apple.com/forums/thread/807715), [810944](https://developer.apple.com/forums/thread/810944):
  hidden bars lose swipe-back, and an interrupted zoom can flicker. We keep our bar with the existing `VKSwipeBack`
  guard; the interrupted swipe goes on the phone checklist.
- [Nil Coalescing on glass sheets](https://nilcoalescing.com/blog/PresentingLiquidGlassSheetsInSwiftUI): leave the sheet
  background to the system. Rejected: it would change the approved sheet look.

## Codebase terrain

- Kit: `VKSheet.swift` (`VKButton` 98 uses, `vkSheetStyle` 9 uses against 86 `.sheet(`), `VKTransition.swift`
  (`vkPage`, `VKSwipeBack`), `Components.swift` (`PressStyle`). Rpg does not consume this kit.
- Copies to remove: `KVBackButton` (`KajaPage.swift`), `TDPageHead` / `TDSkeletonCard` (`TDShared.swift`), `KVSubHead`,
  `VKTopButtons`, `SportLoading`, `SportSkeleton`, the redacted cards in Napló and Napi mozgás, `RoomSwipeBack` where
  `vkPage` already covers it.
- In-place layers: `KajaPage.swift`, `TestadatokPage.swift`, `EdzesRoom.swift` (`fulLayer`; a day switch inside the
  movement page must change the value in place, not push again).
- Traps: a `navigationDestination` outside a stack does nothing; a toast on the host is hidden under a pushed page;
  the floating „+” exists only on room pages; `.vkScheme()` must stay on every sheet; no test pins these pieces today.
- Parallel work: `mezo-r36n9.380` owns `Szokasok/**`, `mezo-r36n9.342` listed the Ma / EdzesFul / Test pages, and
  `mezo-r36n9.230` the older corner buttons. Agree before building.

## Left to the builder

Exact skeleton shapes per page, file split, the migration order, names of the variants.
