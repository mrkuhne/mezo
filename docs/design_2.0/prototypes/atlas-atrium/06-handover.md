# ATLAS · Atrium — handover

## A. Working implementation

- **Concept:** *Atrium — a sunlit room for your data* (`01-creative-direction.md`).
- **Branch:** `spike/atlas-atrium` (pushed to origin; **not merged**, nothing released).
- **Baseline:** `origin/main ebdd02570` — the same commit the parallel experiments started from.
- **Issue:** `mezo-r36n9.428`.
- **What is in the app:** the Atrium shell (five tabs, one-row header, shared week strip and day, Atrium bar with the
  collapsing „Kérdezd Atlastól" state), the five main pages' new faces, and the whole Világos kit repainted in the
  Atrium palette so the deeper pages sit in the same room. Everything is behind `AtriumLook` / `VKSkin`, read once at
  launch: `-atrium NO` shows the baseline app unchanged.

### Run it

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install booted build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -appearance light -vtab ma
```

Launch arguments (DEBUG): `-preview shell` (local preview data, no network), `-appearance light|dark`,
`-vtab ma|etel|naplo|edzes|test`, `-atrium NO` (baseline for comparison), `-atriumDay 2` (shared day N days back), `-atriumScroll 560` (page scrolled: bar folded), `-atriumCalendar YES`, `-atriumDemo YES` (the recording autopilot),
plus the baseline's own review flags (`-previewScore …`, `-previewLayer chat`, `-previewRoom alvas|suly|sport|etel`,
`-holdLoading YES` for skeletons, `-previewOffline YES`).

## B. Visual presentation

Screenshots and recordings: `docs/design_2.0/prototypes/atlas-atrium/shots/` (light and dark sheets of the five
pages, the bar states, sub-pages, the transitions). See §Verification.

## C. Design documentation

`01-creative-direction.md` (concept, philosophy, reading of the reference, tokens, architecture, page table) ·
`02-design-system.md` (tokens, components, motion system) · `05-assets.md` (asset manifest, generation costs) ·
`04-function-map.md` (before → after).

## D. Functional audit

`04-function-map.md` and §Verification below.

## Verification

_(filled after the verification round)_

## E. Self-critique and score

_(filled after the verification round)_
