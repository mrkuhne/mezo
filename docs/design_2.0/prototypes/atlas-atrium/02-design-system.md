# ATLAS · Atrium — design system, motion system, components

> Experiment `mezo-r36n9.428`, branch `spike/atlas-atrium`. Code: `ios/Boop/Atrium/Kit/` (the kit),
> `ios/Boop/Atrium/AtriumShell.swift` (frame), `ios/Boop/Atrium/Pages/` (page faces), and the `VKSkin` switch in
> `ios/BoopKit/Sources/BoopDesign/Vilagos/{VKTokens,VKGlass,VKHero}.swift`. Direction: `01-creative-direction.md`.

## 1. Principles in one screen

1. **A room, not a dashboard.** Every main page stands in the same room: a warm wall, one arched window whose view
   changes with the page (Ma: pool and tree with the day's sun; Étel: a branch and a bowl; Napló: still water and reeds;
   Edzés: steps and a sphere; Test: a plinth with a stone), and a floor that rises over it as you scroll.
2. **Glass only on the protagonists.** At most three thick glass instruments per page (owner: „Üveg csak a
   főszereplőkön"), plus the navigation. Everything below the hero is opaque, quiet floor.
3. **One accent, mineral data colours.** Sage is the only interaction colour; data uses clay · sage · dusk · sand ·
   jade · stone, always with a label and a unit — colour never carries meaning alone.
4. **Numbers in Outfit Light, Atlas's voice in serif.** The sentence that interprets the day is set in the serif voice;
   everything else is a quiet sans.
5. **The header is one row** (owner, 2026-12-13): ATLAS · calendar · settings. The shared week strip sits directly
   under it; no page title, no date line, not even on scroll. The page is named by the bar and spoken to VoiceOver.

## 2. Tokens

| Token | Light | Dark | Use |
|---|---|---|---|
| `AT.wall` | `#F4EFE6` | `#101513` | the room behind the hero |
| `AT.floor` | `#FBF8F2` | `#161C19` | the opaque floor panel |
| `AT.plate` | white 72 % | `#1F2622` | quiet plates and header buttons |
| `AT.well` | `#F0EBE0` | `#252E29` | inset wells |
| `AT.ink / ink2 / ink3` | `#1F2A24` / `#4D5A52` / `#66716A` | `#F2EEE4` 100 / 70 / 50 % | text levels (ink3 ≥ 4.5 : 1 on floor) |
| `AT.sage` | `#6F8466` | `#9DB38F` | the one accent: selection, primary button, active tab |
| `AT.gold` | `#C2A56B` | `#D9BE86` | champagne: the orbit, dial ticks, the wordmark (deep variant) |
| `AT.clay` | `#B9674A` | `#D98C6F` | Terhelés, protein |
| `AT.dusk` | `#6F8CA0` | `#9DB8CB` | Alvás |
| `AT.sand` | `#C9A24F` | `#DDBB72` | energy, carbohydrate |
| `AT.jade` | `#5F9488` | `#8FC0B3` | fat, sport |
| `AT.stone` | `#9A9C93` | `#8C9189` | weight, neutral data |

Dark mode is its own composition, not an inversion: the wall becomes a deep green-black, the window shows dusk with a
moon on the orbit instead of the sun, glass rims lose their white glare, shadows deepen instead of fading.

**Shape.** Slab radius 28, plate radius 22, chip radius 14, floor top radius 38; the arch (`ATArch`) is the only
decorative shape: the window, the selected day, the active tab, the dial ticks, the four moments of Napló.
**Space.** Page margin 20, gap 12, floor sections 30 apart, bar room 112.
**Elevation.** Three levels only: floor (no shadow on content), plate (a 1 pt hairline), slab (glass + bevel rim +
cut-out shadow under the slab, never visible through it).

**Type.** Outfit (numbers: `Font.atNumber`, Light), the system sans (SF Pro) for text, the serif voice
(`Font.atVoice`) for Atlas's sentences and session names, `atLabel` (caption, semibold, tracked) for section labels.
All relative to Dynamic Type text styles; the header and bar cap at xxLarge, the floor grows to the largest sizes.

## 3. Components (kit)

| Component | What it is | File |
|---|---|---|
| `AtriumShell` | five tabs on the system `TabView` (bar hidden), per-tab navigation stacks, the shared day, the calendar sheet, routing kept from `VilagosShell` | `AtriumShell.swift` |
| `AtriumChrome` | the shell's observable state: room, shared day, per-room compact/collapsed, week marks, future-allowed rooms | `Kit/AtriumChrome.swift` |
| `AtriumHeader` · `AtriumWeekStrip` | the one-row header and the shared week strip (arch on the selected day, per-page marks, swipe a week) | `Kit/AtriumHeader.swift` |
| `AtriumBar` | dock (5 tabs) · Atlas · „+"; collapses into active icon · „Kérdezd Atlastól" + mic · „+" | `Kit/AtriumBar.swift` |
| `AtriumScene` | the room painter (wall, light pool, leaf shadows, orbit halves, arch view per room, sun/moon) | `Kit/AtriumScene.swift` |
| `AtriumPage` · `ATFloor` · `ATSection` | page skeleton: hero zone, floor, section label | `Kit/AtriumPage.swift` |
| `atSlab` · `ATOrb` · `ATVoice` | glass slab, Atlas's mark (pearl + champagne orbit), the serif voice block | `Kit/AtriumGlass.swift` |
| `ATArchDial` · `ATRing` · `ATLevel` · `ATArcade` · `ATSpark` · `ATFigure` | instruments | `Kit/AtriumGauges.swift` |
| `ATButton` · `ATChip` · `ATRow(s)` · `ATDisclosure` · `ATCarousel` | controls | `Kit/AtriumControls.swift` |
| `ATBone` · `ATEmpty` · `ATProblem` | skeleton, empty and error states | `Kit/AtriumPage.swift` |
| `VKSkin` | makes every existing Világos component answer in the Atrium palette (deep pages stay in the room) | BoopDesign |

**Iconography.** A small own glyph family on a 24-pt grid for the five places, „+" and the spark (`ATGlyph`), drawn
with the same stroke as the dial ticks; SF Symbols remain for the system-ish controls (calendar, settings, chevrons).
**Illustration.** Native vector only (the room painter); no raster art shipped in this round (see `05-assets.md`).
**Data-viz.** Half-ring dials under an arch of fine ticks, arch-topped columns, thin levels, a spark line; one hue per
instrument, the number in Outfit Light with its unit, the label under it.

## 4. Motion system

| Token | Value | Used for |
|---|---|---|
| `ATMotion.micro` | snappy 0.14 s | presses, toggles, chips |
| `ATMotion.component` | smooth 0.26 s | a value changing, a mark appearing |
| `ATMotion.nav` | spring (response 0.42, damping 0.86) | bar collapse/expand, week selection, header compact |
| `ATMotion.page` | smooth 0.30 s | tab change (window view cross-fades, the arch stays) |
| `ATMotion.reveal` | smooth 0.42 s | dials filling, skeleton → content |
| `ATMotion.stagger(i)` | reveal + 0.05 s × i | first appearance of a group |

Rules: every animation is interruptible (springs, no fixed keyframes); scroll-driven chrome uses hysteresis (header
compacts after 30 pt, returns under 10 pt; bar collapses after 28 pt of downward travel past 70 pt, expands after
36 pt upward or near the top) so it never flickers; Reduce Motion swaps every spatial move for a 0.15–0.2 s fade and
stops the dials from sweeping; decorative layers never animate while scrolling (the room is a static `Canvas`, drawn
asynchronously, only re-drawn on room, size or scheme change); haptics: selection tick on day change and tab change,
light impact on primary actions.

The 20 motion experiences of the brief, where they stand in this round: tab switch (window view cross-fade, arch and
wall fixed — done), bar collapse/expand (done), header compact (done), day pick (arch slides with matched geometry —
done), week swipe (done), dial reveal (done), press feedback (done), skeleton → content (done), push to detail
(the existing zoom transitions from cards — kept), sheet presentation (system — kept), pull to refresh (Ma and Étel —
done), carousel paging (existing — kept); not done in this round: shared-element hero → detail morph, scroll-linked
parallax of the window, the orb's „thinking" state, gesture-driven bar expansion, the capture panel's new motion,
the empty→first-data celebration, cross-page day travel animation, chart scrubbing.
