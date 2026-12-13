# ATLAS · Pára — design experiment (spike, not for main)

> One of the parallel ATLAS look experiments (owner brief 2026-12-13, „ATLAS — Independent Design Exploration &
> Implementation" + addendum §18–27). Tracker: `mezo-r36n9.431`. **Not merged to main, not released, not installed
> on the phone.** Everything here lives on branch `spike/atlas-para`.

| | |
|---|---|
| Branch | `spike/atlas-para` (worktree `.claude/worktrees/laughing-maxwell-fd613c`) |
| Baseline | `ebdd02570` (= `origin/main` when the experiment started) |
| Concept | **Pára** — the world seen through misted glass |
| Image budget | owner: „Legfeljebb 1 dollár" → spent **0.120 USD** (12 images, 10 in use) |
| Simulator | „Atlas · Pára" (iPhone 17 Pro Max, iOS 27.2) |

Sections: [1 Concept](#1-concept) · [2 Reference reading](#2-how-the-references-were-read) ·
[3 Information architecture](#3-information-architecture) · [4 Design system](#4-design-system) ·
[5 Motion](#5-motion) · [6 Artwork](#6-artwork-and-costs) · [7 Launch guide](#7-launch-guide) ·
[8 Function map](#8-function-map-before--after) · [9 Verification](#9-verification) ·
[10 Trade-offs and self-critique](#10-trade-offs-and-self-critique)

---

## 1. Concept

**Pára** (Hungarian: mist, condensation on glass). Every page is a window: behind it a quiet landscape in fog,
in front of it the frosted glass the numbers are written on. The mist is one family with five tones — one per
main page — so the user always knows where they are from the light alone, before reading anything.

Three rules carry the whole system:

1. **One porcelain tile per screen.** Every page has exactly one solid white tile: *what to do now* (log a meal,
   start the workout, fill the open check-in, talk to Atlas). Everything else is glass. The eye lands on the
   white first, every time, on every page.
2. **The dial is the instrument.** The signature element from the reference — a semicircular tick dial with a
   knob — is the app's one way of showing *a value on its scale*: the health monitor, the day's food score, the
   three daily scores, the week's load. Small half‑dials on tiles, the full dial on the score page; the dial grows
   from the small one (zoom transition).
3. **White means selected, teal means go.** No colour for decoration. Colour lives in the mist and in a few
   semantic marks (better / worse, the three score hues, the macros). The one accent (teal) is reserved for the
   primary verb and Atlas.

Philosophy against the brief's six principles:

| Principle | How Pára answers it |
|---|---|
| Coherence | one tile shape (squircle with an optional „bite" for the ↗ open button), one dial, one header, one bar, five tones of one mist |
| Guided attention | porcelain = action, glass = information, thin glass = the page's headline value |
| Value first | each page opens on its answer (Ma: the three scores; Étel: the day's points; Test: n/m normal; Edzés: today's session), detail below |
| Intuitive | every tile is one target; ↗ marks „opens a page"; rows that expand do so in place |
| Distinctive | the generated mist + frost + porcelain combination is not a stock iOS look and not the existing Világos/Napkelte look |
| Restraint | thin type (Outfit light/regular), no gradients on cards, no 3D icons, no emoji |

## 2. How the references were read

| Reference | What was taken | What was deliberately not taken |
|---|---|---|
| Frosted health dashboard (blue‑grey) | the soft photo behind glass; big interlocking squircle tiles; the tick dial with a white knob; **one solid white tile next to glass tiles**; the track with a triangle marker; thin light numerals; the round ↗ in a tile's corner | the exact layout, its metrics (Vagal Tone, SCR, stress) — none of them exist in the app's data, so none were invented |
| „volo" rainy street | misty dusk light as the night variant; white thin type over fog; the teal pill as the one primary verb; small rounded glass chips | people, city and street imagery (owner: landscape and light, no people) |

## 3. Information architecture

Five equal main pages, in the addendum's order: **Ma · Étel · Napló · Edzés · Test**, plus the Atlas entry and
the global „+" in the bar.

| Page | Question it answers | Glance (top) | Explore (middle) | Deep dive (bottom / one tap) |
|---|---|---|---|---|
| **Ma** | what do I need to know today | the three scores as half‑dials (each opens its score page) | Atlas's message (porcelain, „Beszéljük meg"); „A mai napod": Étel wide tile + Mozgás + Egészség | weekly/habit/Rutin/expert cards (kept), the day's timeline |
| **Étel** | how do I eat and how does it fit my life | the day's score dial | porcelain „Mit ettél?" + search; the day's meals; goals; macros | quality and glucose; energy; glucose curve; weekly menu / shopping list; quality factors; hour grid |
| **Napló** | how am I, what happened | the day's four check‑ins (porcelain, with „Most kitöltöm") | the day's averages, four tiles at once (was a carousel) | entries (journal), manual logging, automatic data |
| **Edzés** | what/how do I train and progress | today's session (porcelain: start / continue / result) | the block and free training; the week's load | sport, muscles |
| **Test** | what does my body's data say | the health monitor dial (n/m normal) | porcelain „Rögzítés" (or connect / the profile nudge); sleep + weight pair; body data and goals | every metric as a row that expands in place into its trend chart |

**Shared header** (owner lesson relayed 2026‑12‑13: *„A headed legyen nagyon rövid egy sor kb app név naptár ikon
és beállítások és egybol jöjjön alatta a tartalom vagy nap választó"*): one row — ATLAS · the page's own
controls · „Ma" chip when another day is shown · calendar · settings. No page title and no date line, also not on
scroll; the week strip or the content starts right under it. VoiceOver still hears the page name and the day.
Sub‑pages use the compact form: back · ATLAS · controls.

**Shared day.** Picking a day on Ma, Étel, Napló, Edzés or Test moves the other four to the same day (future days
are disabled on the pages that only look back).

**Bottom bar.** Seven targets: five tabs, the Atlas entry, the „+". Scrolling down folds the tabs into the active
tab's icon, the Atlas entry stretches into a „Kérdezd Atlastól" field, mic and „+" stay; scrolling up (or a tap
on the folded icon) opens it again. Changes on direction only, never per frame; Reduce Motion → cross‑fade.

## 4. Design system

Code: `ios/BoopKit/Sources/BoopDesign/Para/` (`PR*`). App‑side compositions: `ios/Boop/Para/` (`Para*`).

| Token family | Values |
|---|---|
| Tones | `PRTone` ma · etel · naplo · edzes · test — each a day tint, a night tint, an accent and an accent‑ink, and its own backdrop (`para-<tone>-nap|ej`) |
| Ink | `PR.ink` (white 96 %), `ink2` 72 %, `ink3` 52 %, `faint` 18 %; on porcelain `onPorcelain` #121A22, `onPorcelain2/3` |
| Semantic | teal (go / Atlas), better, worse, warn; score hues terhelés / regeneráció / alvás; macros protein / carbs / fat |
| Type | Outfit: display 76 light, number 44, number‑small 28, title 30, headline 18 medium, body 15.5, label 13.5, caption 11.5 medium — all relative to Dynamic Type styles |
| Space | gap 6 (between tiles), margin 10 (screen edge), pad 20 (inside a tile), touch 44 |
| Radius | tile 38, small tile 26, pills full |
| Surfaces | `glass` (frost of the backdrop + tint + hairline), `thin` (lighter, for the headline value), `porcelain` (solid white, the one action), `pane` (legacy skin for un‑redesigned pages) |
| Elevation | none on glass; one soft shadow on porcelain and on the selected day pill |
| Light / dark | the same system: „Világos" = day mist, „Sötét" = night mist; type stays white on glass in both, porcelain stays white in both |

Components: `PRTile` (with optional ↗ bite), `PRPill` (primary / secondary / quiet), `PRChip`, `PRRoundButton`,
`PRValue`, `PRTileTitle`, `PRSectionTitle`, `PRDial` (+ target band), `PRMiniDial`, `ParaLoadGauge` (half‑dial),
`PRTrack` (with triangle marker), `PRMistChart` (with own‑band), `PRBars`, `PRWeekStrip`, `PRPage`, `PRSubPage`,
`PRBar`; states `PRSkeleton`, `PRSkeletonTile`, `PREmpty`, `PRProblem`, `PRFold`.

Un‑redesigned pages keep working in a **legacy skin**: the old glass card becomes a `pane` surface and the old
dark ground becomes the mist, so a deep page opened from a Pára page does not jump to another app's look.

## 5. Motion

| Token | Use | Value |
|---|---|---|
| `micro` | press, chip, toggle | spring 0.16 s, no bounce |
| `component` | tile expand, bar fold, day pill | spring 0.30 s, bounce 0.14 |
| `navigation` | page push, tab change, scroll‑to | spring 0.40 s, bounce 0.06 |
| `settle` | a dial or gauge reaching its value | spring 0.75 s, bounce 0.16 |
| `still` | Reduce Motion replacement | ease‑out 0.14 s cross‑fade |
| `stagger` | tiles arriving (`prArrive(i)`) | 40 ms per tile, at most 280 ms |

Shared‑element transitions: a Ma score dial → its score page; the Test sleep / weight / body tiles → their pages;
the Étel wide tile on Ma → the Étel place (zoom). All interruptible (system navigation zoom); with Reduce Motion
they fall back to a fade and dials appear at their value.

## 6. Artwork and costs

Ten generated backdrops (`ios/Boop/Para/Para.xcassets`), five tones × day/night, landscape and light only, no
people, no text. Runner `creative-lab/scripts/fal.mjs` with a hard cap of 1.00 USD; manifest
`creative-lab/manifest/assets.json`, ledger `creative-lab/manifest/ledger.json`, prompts
`creative-lab/prompts/`, contact sheets `creative-lab/contact-sheets/`.

| Round | Images | Model | Cost |
|---|---|---|---|
| para‑0 | 2 (model comparison on Ma day) | klein vs. 3.1 fast | 0.024 USD |
| para‑1 | 10 (5 tones × day/night) | klein | 0.090 USD |
| — | (1 extra comparison) | | 0.006 USD |
| **Total** | **12** | | **0.120 USD** |

No human figure is drawn anywhere, so no male / female / neutral variants were needed. No illustration claims
medical precision (the muscle map stays the existing drawn mark, not generated art).

## 7. Launch guide

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop \
  -destination "platform=iOS Simulator,name=Atlas · Pára" -skipPackagePluginValidation -derivedDataPath build/app
xcrun simctl install "Atlas · Pára" build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch "Atlas · Pára" io.mrkuhne.boop -preview shell -vtab ma -appearance dark
```

`-vtab ma|etel|naplo|edzes|test`, `-appearance light|dark` (day / night mist), `-barFolded YES`,
`-previewScore terheles|regeneracio|alvas`, `-holdLoading YES` (loading states), `-previewTest off|empty|nohealth`,
`-paraDay yyyy-MM-dd` (open every place on that day), `-paraTour YES` (the hands‑free walk used for the recording).
The preview runs on the app's preview data; nothing touches the server.

## 8. Function map (before → after)

See [`audit/function-map.md`](audit/function-map.md).

## 9. Verification

See [`audit/verification.md`](audit/verification.md). Pictures and the recording: [`shots/`](shots/) —
five pages by night and by day, states, largest text, the bar fold, one past day across the places, and
`tour.mp4` (the whole hands‑free walk).

## 10. Trade-offs and self-critique

See [`audit/self-critique.md`](audit/self-critique.md).
