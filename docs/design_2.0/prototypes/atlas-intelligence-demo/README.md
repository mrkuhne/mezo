# Atlas Intelligence — showcase app (simulator)

Throwaway showcase (`mezo-r36n9.448`, owner requests 2026-12-13 and 2026-12-30) of every capability of the Atlas
Intelligence program (`mezo-r36n9.420`, branch `feat/atlas-intelligence`, **never merged**) and of the final-review fixes,
each in several states. Since 2026-12-30 it is drawn in the app's only look, **Atlas · Porcelán** (always dark glass), from
the shared kit (`ios/BoopKit` → `BoopDesign/Porcelan`, read-only through a local package reference), and every capability
carries the verdict of the audit `AUDIT-2026-12-30.md` (is it still valid against today's app). Where today's app already
covers part of a capability, the screen shows it the way it would fit now: the dashboard on today's Ma page, the twin as
part of „Mit tud rólam Atlas”, experiments on the Szakértők → Kísérletek page, the look-back led by month and year.

It has **no server and no account**: every number and text is invented example data, nothing is saved. It is not the
product: the real app does not show these features.

## Build and run

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd docs/design_2.0/prototypes/atlas-intelligence-demo
./copy-clay.sh        # once: copies the app's clay icons and figures into AtlasDemo/Clay.xcassets (gitignored)
xcodebuild -project AtlasDemo.xcodeproj -scheme AtlasDemo -destination 'generic/platform=iOS Simulator' \
  -skipPackagePluginValidation -derivedDataPath /tmp/atlas-demo-dd build
xcrun simctl install booted /tmp/atlas-demo-dd/Build/Products/Debug-iphonesimulator/AtlasDemo.app
xcrun simctl launch booted io.mrkuhne.atlas.demo
```

Launch flags: `-demo <screen>` opens a screen (`living`, `dashboard`, `blocks`, `twin`, `discovery`, `experiment`,
`agent`, `safety`, `vision`, `review`, `interaction`), `-demoState <state>` picks its state, `-demoAudit YES` opens the
audit sheet of the screen, `-pcScrollY <0…1>` opens the page scrolled (the kit's own flag), `-demoSex F` shows the
female figures.

## Structure

- `AtlasDemo/AtlasDemoApp.swift` — entry, navigation, launch flags.
- `AtlasDemo/DemoKit.swift` — the frame: the Porcelán page of the capability's area with back button, title and the
  audit verdict pill (opens the audit sheet), the state chips, the dashed „Bemutató” note (what the state shows;
  „Javítva” when it proves a final-review fix), and shared pieces (card head, tags, certainty, offline line,
  switched-off data, error, loading).
- `AtlasDemo/HubView.swift` — the hub and the capability list (`DemoScreen`: title, area, figure, verdict, the audit's
  plain-language finding and what must change before it could ship), the fix list with links into the state that shows
  each fix.
- `AtlasDemo/Screen*.swift` — one file per capability, each a private state enum and its screen.
- `copy-clay.sh` — copies the pictures from `ios/Boop/Assets.xcassets/Porcelan` (actool does not follow symlinked sets).

Content follows `docs/atlas-intelligence/ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` §3 on the program branch.
