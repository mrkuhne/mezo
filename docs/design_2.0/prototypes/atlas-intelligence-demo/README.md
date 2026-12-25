# Atlas Intelligence — showcase app (simulator)

Throwaway showcase (`mezo-r36n9.448`, owner request 2026-12-13) of every capability of the Atlas Intelligence program
(`mezo-r36n9.420`, branch `feat/atlas-intelligence`) and of the final-review fixes, each in several states. It is drawn
with the app's shared design kit (`ios/BoopKit` → `BoopDesign`, the current look, read-only through a local package
reference), so it follows whatever look the kit has when it is built. It has **no server and no account**: every number
and text is invented example data, nothing is saved. It is not the product: the real app does not show these features
yet (client integration is `mezo-r36n9.422`).

## Build and run

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd docs/design_2.0/prototypes/atlas-intelligence-demo
xcodebuild -project AtlasDemo.xcodeproj -scheme AtlasDemo -destination 'generic/platform=iOS Simulator' \
  -skipPackagePluginValidation -derivedDataPath /tmp/atlas-demo-dd build
xcrun simctl install booted /tmp/atlas-demo-dd/Build/Products/Debug-iphonesimulator/AtlasDemo.app
xcrun simctl launch booted io.mrkuhne.atlas.demo
```

Launch flags: `-demo <screen>` opens a screen (`living`, `dashboard`, `blocks`, `twin`, `discovery`, `experiment`,
`agent`, `safety`, `vision`, `review`, `interaction`), `-demoState <state>` picks its state, `-demoScroll <anchor>`
scrolls (`content` = past the hero and the explanation box), `-boop.appearance light` opens the light look.

## Structure

- `AtlasDemo/AtlasDemoApp.swift` — entry, navigation, launch flags.
- `AtlasDemo/DemoKit.swift` — the demo frame: page with the kit's hero, the state chips („Állapot”), the dashed
  „Bemutató” note (what the state shows; „Javítva” when it proves a final-review fix), certainty chip, offline line,
  switched-off data card, error and loading looks.
- `AtlasDemo/DemoBlocks.swift` — the typed answer blocks (contract `AtlasBlock`) and chat pieces.
- `AtlasDemo/HubView.swift` — the hub: every screen, the fix list with links into the state that shows each fix, and the
  dark/light switch.
- `AtlasDemo/Screen*.swift` — one file per capability, each a private state enum and its screen.

Content follows `docs/atlas-intelligence/ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` §3 and the synthetic fixtures under
`api/fixtures/atlas/`.
