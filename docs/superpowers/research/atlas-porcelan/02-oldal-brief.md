# ATLAS · Porcelán — brief for building a main page (implementers)

Branch `spike/atlas-porcelan`, worktree `/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/loving-fermat-e2dbed`
(always `cd` there with the absolute path; never touch the primary checkout). Experiment `mezo-r36n9.438`: a full visual
re-imagining of the iPhone app as **ATLAS**, Porcelán concept. Feature parity is mandatory; only the look changes.

## Read first (in this order)

1. `docs/superpowers/research/atlas-porcelan/01-kreativ-irany.md` — the creative direction (grammar, colours, type,
   motion, page roles). Follow it; it is the single source of the look.
2. Your page's audit `docs/superpowers/research/atlas-porcelan/audit/<page>.md` — every control, data field, state,
   route and trap of the shipping page. Everything listed there must still exist and work.
3. The kit (public, do not edit): `ios/BoopKit/Sources/BoopDesign/Porcelan/{PCTokens,PCSurfaces,PCChrome,PCData}.swift`.
4. The worked example: `ios/Boop/Porcelan/Ma/PMaPage.swift` + `PMaParts.swift` (the Ma page in Porcelán: same stores
   and presentations as the shipping `MaPage`, new face).

## The frame every main page uses (owner decision 2026-12-13 — mandatory)

```swift
PCPage(tab: .etel, lean: nil) {                       // pinned one-row header, ground, scroll, bar folding
    PCHeader(isToday: shownIsToday, onCalendar: { calendarOpen = true }, onSettings: openAccount,
             onToday: { pickDay(nil) })              // @Environment(\.openAccount) private var openAccount
} content: {
    PCWeekStrip(days: weekDays, hue: .food, onPick: { pickDay($0) }, onShift: { … })   // right under the header
        .padding(.bottom, -8)
    // … hero on the plinth, then shelves …
}
```

- **The header is ONE short row**: the ATLAS wordmark, (a past day adds a small „Ma" chip), the calendar button, the
  settings button. **No page title, no date line, no subtitle — not even on scroll** (owner's words: „A header legyen
  nagyon rövid egy sor kb app név naptár ikon és beállítások és egyből jöjjön alatta a tartalom vagy nap választó").
  Never put „Étel", „Napló" etc. as a big title anywhere at the top of the page.
- The week strip (`PCWeekStrip`, fed with `VKWeekDay`s) comes right under the header when the page has days. Build
  the `VKWeekDay` list from the page's own week data so the page keeps its own marks (rings, ticks, dots).
- **One selected day app-wide:** `@Environment(PCChromeState.self) private var chrome: PCChromeState?`. `chrome.day`
  is `nil` for today, else the start of a past day. When the page's own day changes (strip, calendar, „Ma" chip) call
  `chrome?.pick(date)` (nil or a `Date`); when `chrome.day` changes (another page picked a day) move the page to that
  day with `.onChange(of: chrome?.day)` — and on appear (`.task(id: chrome?.day)`), so a page opened later starts on
  the shared day. Where the page cannot show a past day (rules in the audit), keep its rule, and say so in the report.
  Helpers in `ios/Boop/Porcelan/PorcelanShell.swift`: `pcDate("yyyy-MM-dd") -> Date?`, `pcDateLine(Date)`,
  `pcWeek(selected:today:mark:dot:) -> [VKWeekDay]` (Monday-first, Hungarian letters).
- The bottom navigation, the Atlas entry and the „+" belong to the shell — do not add a floating „+" or a bottom bar.
  Leave ~132 pt at the bottom (PCPage already does).

## Grammar (short)

- **Raised = tappable** (`PCRaised`, `PCTile` in a `Button` with `PCPress()`), **pressed-in = read-only**
  (`PCPressed`, `PCWell`), flat = text. One **hero** per page, on the plinth (`PCObject` or a big `PCDial`).
- **Teal (`PC.action`) only for action and selection.** Data colours: `PCHue.recovery/.load/.sleep/.food/.protein/
  .carbs/.fat/.neutral`. Warm = load/energy/need, cool = rest/done.
- Groups = `PCGroupHead("Cím", line:, door:, onDoor:)` + content; rows = `PCShelfRow`; Atlas speaking = `PCAtlasNote`
  (never a „Boop" or „Mezo" string — the companion is **Atlas**, the app **ATLAS**). Carousels = `PCCarousel` under a
  bare group head, **never inside a card**, with dots. No emoji ever. No invented numbers: nil → „–".
- Type: `PCFont.*` (Outfit for numbers/display via `PCFont.number/display`, SF rounded for text). Spacing `PC.margin`
  20, `PC.gap`, `PC.groupGap` 28, tile radius `PC.tileRadius` 28.
- Motion: `PCMotion.micro/component/navigate/settle`; every animation has a Reduce Motion path
  (`@Environment(\.accessibilityReduceMotion)` → `PCMotion.fade` or none). Skeleton → content cross-fades.
- Accessibility: every control ≥ 44 pt, a Hungarian `accessibilityLabel` on icon-only controls, Dynamic Type up to
  the accessibility sizes (switch HStacks to VStacks with `typeSize.isAccessibilitySize`), VoiceOver reads values.
- Light and dark come from the same tokens (`PC.*` are dynamic pairs) — do not hard-code colours.

## Artwork names (being generated now; until they exist `PCObject` draws its SF Symbol fallback)

`PCObject("pc-obj-etel", fallback: "fork.knife", hue: .food)` · `pc-obj-water` (glass of water, fallback `drop.fill`) ·
`pc-obj-naplo` (journal, `book.closed.fill`) · `pc-obj-sleep` (moon pillow, `moon.zzz.fill`) · `pc-obj-edzes`
(kettlebell, `dumbbell.fill`) · `pc-obj-test` (scale, `scalemass.fill`) · `pc-body-female` / `pc-body-male` /
`pc-body-neutral` (a calm soft-3D figure; fallback `figure.stand`). The body figure is chosen **only** from the
profile's sex field (`"F"` → female, `"M"` → male, anything else → neutral), never from a name or photo. Artwork is
illustration only — never a measured muscle map or a medical source.

## How to work

- Put new files under `ios/Boop/Porcelan/<Page>/` with a `P<Page>` prefix (types private to the file where possible).
  The Xcode project uses synchronized folders: new Swift files need no project edit. **Never edit**
  `ios/Boop.xcodeproj/**`, `ios/BoopKit/Package.swift`, the Porcelán kit, `PorcelanShell.swift`, `PMa*`, or another
  page's folder. If you need a small kit-like view, make it private in your own file.
- Keep the shipping page's root (stores, sheets, covers, navigation destinations, tasks) and swap only the face —
  the audit names the drop-in point. A shipping file may get **only** the minimal swap: `if PorcelanLook.on { PNew(…) }
  else { Old(…) }` plus the day sync; the old face must still work with `-porcelan NO`.
- **Do not run `xcodebuild`** (the machine is overloaded and one build at a time is run by the lead). Instead verify
  every API you call by grepping its declaration (`grep -rn "func name\|var name\|init(" ios/…`) before using it, and
  keep Swift 6 strict concurrency in mind (`@MainActor` views, `Sendable` closures). The lead builds and sends you any
  compiler errors.
- No git commits (the lead commits). No network, no simulator, no Notion, no bd writes.
- Report back (≤ 25 lines): files created/changed, the old→new mapping of every control and data field (or the
  sections that moved), what happens to past days, anything you could not keep, and any API you were unsure of.
