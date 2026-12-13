# ATLAS Rosé — how to run it

- Branch `spike/atlas-rose`, cut from `origin/main` `ebdd02570` (2026-12-13). Not merged, not released.
- Worktree used while building: `.claude/worktrees/modest-perlman-0d907c`.

## Build and launch in the simulator

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios
xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' \
  -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install booted build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -vtab ma -appearance light
```

`-preview shell` opens the five-place shell on preview data (the simulator app cannot reach the server on the
owner's Mac — the LuLu firewall blocks it).

## Review switches (DEBUG builds only)

| Switch | Effect |
|---|---|
| `-vtab ma\|etel\|naplo\|edzes\|test` | opens that place |
| `-appearance light\|dark\|system` | the look |
| `-dock folded` | starts with the dock folded into the „Kérdezd Atlastól" field |
| `-atlasIntel YES` | the Intelligence programme's reserved places on Ma, with invented sample text |
| `-previewScore terheles\|regeneracio\|alvas` | opens a score's detail page |
| `-holdLoading YES` | keeps the loading state |
| `-previewOffline YES` | the offline state |
| `-maScroll …`, `-naploScroll manual\|auto\|heted`, `-edzesFulScroll loads\|muscles\|bottom`, `-testScroll …` | scrolls the page to a section |
| `-previewTest default\|off\|empty\|nohealth`, `-edzesFul active\|none\|running\|rest\|start\|plan\|custom\|calendar`, `-etelDay empty` | page states |

## Tests

```bash
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation
```
