# ATLAS · Porcelán — design experiment (mezo-r36n9.438)

A full visual re-imagining of the iPhone app as **ATLAS**, from the mint–peach soft-3D reference: „your body's data as
cared-for objects on a calm porcelain table". Simulator prototype only — **not merged to main, not released**.

- **Branch:** `spike/atlas-porcelan` · **base commit:** `ebdd02570` (origin/main, 2026-12-13)
- **Worktree:** `.claude/worktrees/loving-fermat-e2dbed`
- **Simulator used:** „Atlas · Porcelán" (iPhone 17 Pro Max, iOS 27.2)

## Documents

| File | What |
|---|---|
| `01-kreativ-irany.md` | Creative direction: reference reading, concept, grammar, tokens, type, motion, page roles |
| `02-oldal-brief.md` | The implementation brief every page followed (frame, header rule, shared day, grammar, artwork names) |
| `03-ia-terkep.md` | Information architecture before → after, every move, preserved routes |
| `04-rendszer-es-audit.md` | Design system, motion system, component list, functional audit, test results, known limits, self-critique and score |
| `audit/*.md` | Per-page parity audits of the shipping pages (every control, field, state, route, trap) |
| `assets/MANIFEST.md` | Generated artwork: prompt, model, params, size, cost, fallback; ledger in `assets/manifest/` |
| `screens/` | Simulator screenshots (light + dark) and screen recordings |

## Run it

```bash
cd ios
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination 'platform=iOS Simulator,name=Atlas · Porcelán' -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install "Atlas · Porcelán" build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch "Atlas · Porcelán" io.mrkuhne.boop -preview shell -boop.appearance light
```

Launch arguments (DEBUG, preview data only — no account, no network):

| Argument | Effect |
|---|---|
| `-preview shell` | Signs in a fake user with invented data (required) |
| `-boop.appearance light` / `dark` | Light or dark |
| `-ptab ma\|etel\|naplo\|edzes\|test` | Opens on that main page |
| `-pcFolded YES` | Starts with the bottom bar folded („Kérdezd Atlastól") |
| `-pcDay 2026-12-10` | Starts on a past day (all pages follow) |
| `-previewScore regeneracio\|terheles\|alvas` | Opens a score detail page |
| `-previewRoom suly` | Opens the weight-trend detail |
| `-porcelan NO` | The shipping „Világos" face, for side-by-side comparison |
| `-previewTest off\|empty\|nohealth`, `-etelDay empty`, `-holdLoading YES`, `-previewOffline YES` | Page states (from the shipping preview set) |
| `-pcStill YES` | DEBUG: state changes without animation (for screenshots on an overloaded Mac) |
| `-pcScrollY 0.24` | DEBUG: opens the page scrolled to that fraction of its content (stills of lower sections) |
| `-pcDemo YES` (+ `-pcDemoDelay 12`) | DEBUG: plays the main transitions by itself — bar fold, every tab, a past day and back, a score page and back, the weight page and back — for a screen recording; the delay is the wait before it starts |

Record the demo:

```bash
U=305969B9-3705-4136-BF24-3806BFD1ECD8
xcrun simctl io $U recordVideo --codec h264 --force demo.mp4 &
xcrun simctl launch $U io.mrkuhne.boop -preview shell -boop.appearance light -ptab ma -pcDemo YES -pcDemoDelay 8
# stop the recording with Ctrl-C (or kill -INT) after ~45 s
```
