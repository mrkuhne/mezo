# Boop — görgetésre összecsukódó alsó sáv (mezo-r36n9.288.18)

Owner request 2026-12-08 (Bevel pattern). Spike approved by the owner in the simulator („tökéletes. mehet”,
2026-12-08), which is also the go for this plan.

## Decision: the native tab bar, not a custom one

iOS 26/27 ships exactly this pattern: `TabView` + `.tabBarMinimizeBehavior(.onScrollDown)` folds the bar to the
selected tab's icon, moves the `.tabViewBottomAccessory` inline next to it, and keeps a separated tab on the
trailing edge. The phone runs iOS 27.2.1, whose `TabRole.prominent` gives the „+" its own circle (iOS 26 falls back
to `.search`). Why native:

- the morph is Apple's own spring, scroll detection is the system's (threshold, hysteresis, direction), no jank;
- it works on every tab's scroll view with **no hook in any page** (Edzés, Kaja and the other sessions' files stay
  untouched);
- Reduce Motion, VoiceOver and Dynamic Type of the bar are handled by the system.

Costs: the bar's glass is the system's Liquid Glass (§12's card rim / halo values are for cards, not this bar); the
„+" is a tab whose selection is intercepted (the binding never selects it, it opens capture). Tapping the folded
tab icon expands the bar and does not scroll to the top (system behaviour).

## Steps

1. Shell: native `TabView` with the four tabs + prominent „+", `AskBoopAccessory` (full row expanded, compact inline),
   `BarFloor` under the bar (the old fade + green → amber glow). Remove the now-dead `visited` set and the kit's
   `VKBottomChrome`.
2. Check: reduce motion, VoiceOver labels, largest Dynamic Type, smallest iPhone width, overlays (rooms, score pages,
   chat) still cover the bar, the Napló journal keyboard.
3. Gates, docs, handbook, release row, merge, install, one Notion sync.

## Kész, ha…

- [ ] Scrolling down on Ma, Napló, Edzés and Test folds the bar into icon · Kérdezd Boopot · „+"; scrolling up or a
      tap on the icon expands it (simulator screenshots).
- [ ] „+" opens the capture sheet and the tab does not change; Kérdezd Boopot opens the chat in both states.
- [ ] Reduce Motion on: the bar still folds/unfolds without the stretch (system crossfade).
- [ ] VoiceOver labels: the four tab titles, „Rögzítés", „Kérdezd Boopot" in both states.
- [ ] Largest Dynamic Type: the folded row does not break (text clamps, one line).
- [ ] Smallest iPhone width: both states fit.
- [ ] Rooms, score pages and the chat still cover the bar; no emoji, no "Mezo" in a visible string.
- [ ] `xcodebuild test` BoopKit + Boop (known date-fixture failures mezo-r36n9.290/.291 excepted).
- [ ] `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- [ ] `docs/features/boop-ios.md`, handbook page, `_jegyek.json`, `_kiadasok.json`.
- [ ] Merged to main, pushed, installed on the phone, Notion synced.

## Amire most adsz engedélyt

- local `--no-ff` merge to main and push;
- install on the phone (`ios/scripts/install-on-phone.sh`).

No server change, no production data change.
