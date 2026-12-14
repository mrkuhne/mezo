# ATLAS · Atrium — handover

## Round 3 (2026-12-14) — clear glass, generated objects, text diet

Owner, after round 2's Ma: the direction is right, but (1) take over the text philosophy — drop words that say nothing,
let gauges, bars and colour tell a value's direction, icons instead of worded buttons, function and VoiceOver names
kept; (2) the reference's glass is glossy and see-through, ours was solid — „használjunk fal.ai creditet”.

- **Glass:** `VKCrystal` now stands on Apple's own clear glass (`glassEffect(.clear)`), which bends the photo behind
  it, over a thin frost (material at 0.40) that softens it — `.regular` alone turned the tiles white and solid — plus a faint milky film, a top-left glint, one diagonal reflection streak, an inner edge glow, a bright
  bevel and a light thickness edge that is masked so it never shows through the clear face.
- **Generated objects:** 3D weather icons on the Ma form tile (sun ≥ 70, sun behind cloud ≥ 45, cloud below, moon while
  there is no value — the band of the existing regeneration score, no new number) and a crystal orb for Atlas.
- **Text diet (five main pages):** Ma — the form tile's score names became glyphs (flame, leaf, moon), the sleep and
  habit tiles are named by glyphs, „+N további” → „+N”, the player shows the headline only (full text behind an icon),
  „Beszéljük meg” and „Atlas a tegnapodról” are round icon buttons. Étel — the day's sentence left the page (read by
  VoiceOver on the score ring), the unlock hint is a lock chip „+N kcal”, the energy line is glyph + number, the score
  ring got its own block (it overlapped the macros). Edzés — start / continue / result are a round play or medal button.
  Napló — „pillanat kész” removed. Test — „Súly” removed (the kg unit says it), „minden normál” is a seal.
- **Not done in round 3:** Napló / Edzés / Test heroes still use round-1 compositions (now on the new glass); the
  baseline cards under the heroes (for example Heti tanulás with its red target picture) keep their own look; dark
  mode is the dimmed day photo; no new recording; `xcodebuild test` not rerun on round-3 code.

### Round 3/d (2026-12-14, owner: „de hát ez clearly nem olyan”)

- Honest diagnosis: the boxes read as milky paper cards with a white base, not glass. The reference's glass shows a
  bright highlight and a darker, faintly green refraction line at the rim, and no white base.
- Fix: a **rendered slab of thick glass** (fal, flux-pro ultra on a mid-grey ground, 0.06 USD; the second render had
  screws and was dropped, 0.06 USD) cut out with a difference matte against the grey (`atrium-r3c-glass-rim-full.png`),
  desaturated by half, shipped as `at-glass-rim` (@3x, 180 pt) and stretched by its middle (nine-slice, 24 pt caps)
  over every glass block of at least 56 pt; the white thickness block under the face was removed. Spend now 0.60 of 1.00 USD.
- Still different from the picture: the picture floats its tiles in 3D perspective (a render, not a usable screen);
  the Napló hero text sits on the photo; baseline cards such as Heti tanulás keep their own surface.

### Round 3/c (2026-12-14, owner: contrast 62 with the slider kept; boxes still not glassy enough; replace the remaining pictures)

- Contrast default **0.62**, slider kept. Glass clearer at the same contrast: frost 0.12 + 0.30·c (was 0.40 + 0.38·c),
  milky film halved, a second reflection streak, a brighter thickness edge.
- The icon tile moved into the kit (`VKArtTile`, `VKPicture`; the app's `ATArt` is an alias): `VKGlossIcon`,
  `VKMacroIcon`, the Ma painted cards (Rutin, Szokások), Napló's four moments, Szakértők, the Étel score faces and the
  Ma day carousel now draw the reference's tiles for every mapped picture (food, training and general icons).
- Not rerun: `xcodebuild test`; dark mode not rechecked.

### Round 3/b (2026-12-14, owner: too little contrast between photo and cards; lame custom icons; the four icons beside the calendar say little)

- **Contrast slider** (demo control, shown while the `atriumContrastSlider` default is on; value `atriumContrast`, 0–1,
  default 0.5, `-atriumContrast N` for one launch): every glass block grows frost, milky film, glint, reflection, edge
  glow, bevel, shadow and thickness with it; the room photo gets a warm multiply shade and loses its white veil.
- **Icons in the reference's style:** `ATIconTile` (raised rounded square, sage with a white line glyph or ivory with a
  sage glyph, gloss, lit rim, thickness). `ATArt` replaces the painted 3D pictures on the Atrium pages (Heti tanulás,
  check-in, Edzés, Test, Étel doors, Napló) by subject; baseline keeps the pictures.
- **The four doors beside the calendar** now act: check-in (opens today's check-in), heti tanulás (the week's learning
  page), étel rögzítése (the meal composer), szokások (the habits room) — they no longer repeat the bottom bar.
- Not rerun: `xcodebuild test`; dark mode and the other pages only glanced at.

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

One round on the finished build (`b12be6559`, iPhone 17 Pro Max simulator, iOS 27.2, local preview data), then only
what a fix touched.

| Check | Result | Evidence |
|---|---|---|
| Five main pages, light | all five render in the Atrium room, one-row header, week strip, dock | `shots/01-five-pages-light.jpg` |
| Five main pages, dark | own night composition (moon, dusk wall), not an inversion | `shots/02-five-pages-dark.jpg` |
| Header on scroll | folds into one glass capsule (wordmark · calendar · settings), week strip leaves; solid floor-colour veil keeps it legible over scrolling text | `shots/03-states-light.jpg` #1 |
| Bar on scroll | folds into active icon + long „Kérdezd Atlastól" field + mic + „+"; tap on the icon or scroll up restores it | `03` #1, `04` #5, recording |
| Shared day | calendar sheet (hu, „Vissza a mai napra"); picking a past day moves every page: Napló shows that day's moments, Étel that day's food, the day chip turns sage | `03` #2–#3, `04` #1, #4 |
| Detail page | a score page (Regeneráció) pushed from Ma: header and bar step aside, the baseline page keeps all its data | `03` #4 |
| Loading | skeleton bones in the floor, the room already drawn | `04` #2 |
| Baseline | `-atrium NO` still opens the untouched Világos app | `03` #5 |
| Small iPhone (SE 3rd gen, 375 pt) | all five pages fit: header row, seven day chips, hero slab, dock with five labels | sheet in the session's scratch (not committed); bar tile fix verified there |
| Motion | demo autopilot run recorded at 60+ fps: scroll fold/unfold, tab walk, past day and back, score push/pop, bar restore | `shots/07-demo-flow-light.mp4`, frames `05`/`06` |
| Automated tests | app: **1094 tests in 135 suites passed**; kit: 2090 tests, 8 timing tests in five data/chat suites failed while the machine's load average was ~950 on 18 cores — rerun alone, **57/57 passed**; the branch touches only three colour files of the kit, none of those suites | `xcodebuild test` logs |

**Fixed during the round:** the dock's active tile stayed on „Ma" when the app opened on another tab (matched geometry
without an animation) → one sliding tile; the compact header was hard to read over scrolling text → floor-colour veil;
the slab hairlines stretched the hero → `fixedSize`; the `-atriumDay` flag counted forward.

**Not checked (honest list):** VoiceOver walked by ear (labels are written, not listened to); Dynamic Type at the
accessibility sizes (the header and dock cap at xxLarge by design; floor cards are the baseline components); Reduce
Motion run (code paths exist: shorter ease, no scale); 120 fps on a real ProMotion device (the simulator records
60–67 fps); the phone (no install — not allowed for this experiment); live server data (simulator network is
blocked on this Mac, preview data only); the dark-mode recording (dark stills only).

**Pre-existing, not Atrium:** on the iPhone SE simulator the app's main thread waited on the notification service
(the bedtime-reminder cancel inside the rest-end signal) — the same hang the baseline shows under heavy machine load.

## E. Self-critique and score

**What works.** One coherent place: every page is the same sunlit room with its own object in the arch (tree,
branch, reeds, the training plinth, the figure), so moving between tabs feels like turning in one atrium instead of
opening five apps. The glass is only on the protagonists (the hero slab, the header capsule, the dock), as the
owner chose, so it reads thick and clear instead of everywhere. The header is the owner's one short row. The shared
day is a real improvement: one calendar for the whole app instead of five per-page ones, and the week strip shows
where something was logged. Dark mode is its own scene. No function was removed; the baseline app is one switch away.

**What is weak.**
1. The floor is still the old app re-coloured: under the hero slab the cards are the Világos components in Atrium
   colours, not recomposed. It is coherent, but a careful eye sees two design languages meeting at the slab's edge.
2. Napló counts twice (hero „0/4 pillanat kész" and the old scene card „0 / 4 kész").
3. Étel keeps some of its own bright greens (quality and glucose bars) — the skin does not reach Étel's private colours.
4. Edzés's slab is tall and covers most of the arch; the room is least visible there.
5. Deeper pages (score, rooms, Étel search) are the baseline pages, only re-tinted; the transition into them shows the
   header for a moment before it steps aside.
6. No illustrations were generated (the image key could not be read in this session), so there are no male/female/
   neutral figure variants; all art is drawn in code.
7. Eight of the twenty motion experiences are not built (see `02-design-system.md` §Motion).

**§16 weighted score (own judgement, 1–10):**

| Criterion | Weight | Score | Why |
|---|---|---|---|
| Identity | 15 % | 8 | unmistakable room, arch, sun; recognisably the reference |
| Coherence | 15 % | 6.5 | one room everywhere, but the re-coloured floor cards are a second language |
| Usability | 20 % | 7.5 | one-row header, shared day, collapsing bar with the Atlas field; nothing moved further away |
| Hierarchy | 15 % | 7 | hero slab answers „how am I" first; Napló double count and tall Edzés slab hurt |
| Motion | 10 % | 6.5 | fold/unfold, tile slide, day change, sun position are native; 8 experiences missing |
| Value communication | 15 % | 7 | the three dials and the moment arches tell the day at a glance; deep value still in old cards |
| Technical quality | 10 % | 8 | no logic duplicated, one switch, all tests green, baseline untouched |
| **Weighted** | | **7.2** | |

**If approved, the next round should:** recompose the floor cards in the Atrium language (one shared card family),
remove the Napló double count, give Étel's private colours to the skin, shorten the Edzés slab, build the eight
missing motion experiences, and generate the figure illustrations within the 1 USD budget once the image key is
available.
