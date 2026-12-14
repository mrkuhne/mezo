# ATLAS · Kavics — design experiment

One of six parallel, independent design experiments of the iPhone app. **Not merged into main; no release.**

| | |
|---|---|
| Branch | `design/atlas-kavics` |
| Baseline | `origin/main` `ebdd02570` |
| Issue | `mezo-r36n9.435` |
| Concept | „Kavics” (pebble): ivory ground, sage as the one acting colour, soft relief, one-line header, numbered sections, inlaid gauges, one matte still life per page |

## Documents

| File | What |
|---|---|
| [00-megbizas.md](00-megbizas.md) | The brief, verbatim, and the owner's answers |
| [01-design-rendszer.md](01-design-rendszer.md) | Reference reading, concept, tokens, type, components, shell, IA per page |
| [02-mozgasrendszer.md](02-mozgasrendszer.md) | Motion tokens, the twenty motion experiences, what does not move |
| [03-kepek-es-koltseg.md](03-kepek-es-koltseg.md) | Artwork direction, asset manifest, pipeline, cost (0.425 USD of 1 USD) |
| [04-funkcio-audit.md](04-funkcio-audit.md) | Function map before → after, detail pages, checked / not checked |
| [05-onkritika.md](05-onkritika.md) | Self-critique, tests, weighted scoring, next steps |
| [kepek/](kepek/) | Screenshots per page (light `vilagos-*`, dark `sotet-*`; before the text diet `elotte-*`), bar states (`sav/`), design gallery (`rendszer/`), recordings (`felvetel/`) |

## Run it

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
git checkout design/atlas-kavics          # or open the worktree that has it
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install booted build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch booted io.mrkuhne.boop -preview shell -appearance light
```

Review flags (DEBUG builds, after the bundle id):

| Flag | Opens |
|---|---|
| `-preview shell` | the app on built-in sample data (no account, no network needed) |
| `-appearance light\|dark` | the look |
| `-vtab ma\|etel\|naplo\|edzes\|test` | that main page |
| `-previewScroll N` | the page scrolled by N points (the bar folds) |
| `-kvDemo YES` | a hands-free tour: each tab, scroll down (bar folds into the Atlas field) and back up — for recordings |
| `-kvGallery YES` | the design system on one page (on the Ma tab) |
| `-previewPhase napkozben` | Napló with the midday check-in open |
| `-previewScore terheles\|regeneracio\|alvas` | Ma's score page |
| `-etelOpen score\|glucose\|goals\|search` | an Étel detail page |
| `-testMetric <id>` | a Test metric page |
| `-edzesFul active\|running\|rest\|none\|start\|plan\|custom\|calendar` | Edzés fixtures |
| `-holdLoading YES` | loading looks where the page supports them |

Recording: `xcrun simctl io booted recordVideo --codec h264 tour.mp4` while the app runs with `-kvDemo YES`.

## Code

- Kit: `ios/Boop/Kavics/Kit/` (`KVTokens`, `KVSurfaces`, `KVControls`, `KVGauges`, `KVIcons`, `KVPage`, `KVBar`,
  `KVCalendar`, `KVGallery`); artwork `ios/Boop/Kavics/KavicsArt.xcassets`.
- Pages: `ios/Boop/Kavics/{Ma,Etel,Naplo,Edzes,Test}/`.
- Shell wiring: `ios/Boop/Shell/VilagosShell.swift` (five tabs, the Kavics bar, shared day), `HiddenAreas.swift`
  (food lands on the Étel tab), `VKChrome.swift` (`VKTab` gains `etel`).
- Call-site swaps: `KajaRoot(asTab:)`, `EdzesRoom` → `KVEdzesPage`, `TestTab` → `KVTestPage`, `NapView` no-brief
  frame, score destination → `KVScorePage`. The old renderers stay in the tree.
