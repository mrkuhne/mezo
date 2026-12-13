# ATLAS · Horizont — design system and motion

Code: `ios/BoopKit/Sources/BoopDesign/Horizont/` (kit) · `ios/Boop/Horizont/` (page faces, shell). Canon and
reasoning: `01-kreativ-irany.md`. This file is the reference sheet.

## 1. Tokens (`HZTokens.swift`)

| Group | Tokens | Light / dark |
|---|---|---|
| Ground | `ground` F2F0FA / 0A0C1A · `panel` white / 161932 · `well` F5F3FC / 1F2344 | the light ground is lavender-white, not grey; dark is deep navy, not black |
| Night panel | `night` 131630 · `nightDeep` 0D1026 | the same in both modes — the "instrument" panels of the reference stay dark in light mode |
| Ink | `ink` · `ink2` · `ink3` · `hairline` · `track` | each pair tuned per mode (ink2 light 51546F holds 4.5:1 on the lavender ground) |
| Hues | `violet` 7C5CFF · `rose` E9649B · `amber` FFA443 · `blue` 4F86FF · `green` 2FBF8F · `coral` F25C6E | fill colours; text uses the `*Text` pair (darker in light, lighter in dark) |
| Arc | `arc` violet → rose → amber | the signature gradient: active day, primary buttons, headline second word, progress |
| Worlds | `HZWorld.ma/etel/naplo/edzes/test` | per page: painting name, sky gradient, hue, text hue |
| Space | 4 · 8 · 12 · 16 · 24 · 32, page 16, gap 12, dock clearance 120 | |
| Radius | panel 24 · inner 16 · chip 12 | continuous corners |
| Type | `pageTitle`/`display` heavy condensed caps · `title` bold condensed · `label` caption2 bold, tracked caps · `number*` monospaced digits | all system text styles, so Dynamic Type scales every one |
| Motion | `micro` spring .2/.86 · `component` .3/.86 · `navigation` .38/.82 · `reveal` smooth .45 · `number` smooth .35 | springs are interruptible by default |

Light and dark are one system: the night panels and painted heroes keep their own dark ground in both modes,
the lavender ground and white panels swap for navy, and the text hues swap to a contrast-safe partner. Nothing is
inverted.

## 2. Surfaces and components

| Component | File | Use |
|---|---|---|
| `hzPanel(.day / .night)` | Surfaces | the two card kinds: white/navy reading panel, dark instrument panel |
| `HZWorldHero` + `HZPainting` + `HZDrawnSky` | Surfaces | the painted page head; parallax and stretch with the scroll; drawn skyline when no painting exists |
| `HZInsightCard` | Surfaces | quote card with vignette (reference "INSPIRE ME") |
| `HZHexSeal` | Surfaces | hex badge — only for a real achievement (owner rule) |
| `HZRing`, `HZDonut`, `HZBar`, `HZColumns`, `HZCurve`, `HZOrbits`, `HZLegendRow` | Charts | ring gauge, segmented donut, gradient bar, rising columns, trend line, orbit diagram |
| `HZPrimaryButton`, `HZGhostButton`, `HZIconButton`, `HZPromptPill`, `HZPlayButton`, `HZCheck`, `HZChips` | Controls | all ≥ 44 pt, press scale via `HZPressStyle` |
| `HZScheduleRow`, `HZLinkRow`, `HZDisclosure`, `HZSectionHead` | Controls | list rows of the reference schedule |
| `HZHeader`, `HZCompactBar`, `HZWeekStrip`, `HZPageScroll` | Chrome | the shared one-row header (wordmark · page controls · calendar · settings; no page name or date — owner, 2026-12-13; both spoken to VoiceOver), the slim pinned bar on scroll (mark + calendar) |
| `HZDock`, `HZDockFloor` | Chrome | the five-tab nav, its folded form, the Atlas field and „+” |
| `HZGlyph` | Glyphs | own drawn icon family (tabs, header, small marks); SF Symbols only for chevrons, arrows, plus, mic, play |
| `HZShimmer`, `HZSkeletonPanel`, `HZEmptyState`, `HZErrorPanel`, `HZOfflineChip`, `HZPreviewTag` | States | loading, empty, error, offline, and the preview marker for unbuilt intelligence features |

## 3. Motion

| # | Experience | Where | State |
|---|---|---|---|
| 1 | Dock folds into the active tab, the Atlas field opens long | `HZDock` | ✓ spring, interruptible, restores on scroll up or tap |
| 2 | Header shrinks into the compact bar | `HZPageScroll` | ✓ scroll-driven |
| 3 | Hero parallax and pull-stretch | `HZWorldHero` | ✓ off with Reduce Motion |
| 4 | Score ring zooms into its detail page | Ma → score page | ✓ (existing zoom transition reused) |
| 5 | Active day slides in the week strip | `HZWeekStrip` | ✓ matched geometry |
| 6 | Tab press scale, selection haptic, the active background glides between tabs | `HZDock` | ✓ |
| 7 | Rings and bars fill on appear | Charts | ✓ `number` curve; skipped with Reduce Motion |
| 8 | Skeleton shimmer | States | ✓ static with Reduce Motion |
| 9 | Nudge card enters with fade + scale | Test | ✓ |
| 10 | Sheets and covers | existing | inherited |
| 11–20 | Shared-element transitions into every detail page, gesture-driven back, number ticking, hero-to-detail painting continuity | — | not built in this round (see self-critique) |

Reduce Motion: parallax, stretch, shimmer and fill animations stop; state changes become cross-fades.
120 Hz: the scroll-driven pieces use plain geometry reads, no per-frame state writes beyond the shared scroll value.

## 4. Imagery

- **Style:** cinematic sci-fi matte painting; lavender/violet sky to amber/coral horizon; one world per page
  (Kristályváros, Kertkupola, Csillagvizsgáló, Gerinc, Köd); no people's faces, no text, no logos.
- **Fallback:** `HZDrawnSky` draws every world's own skyline in code, so every screen is right with no image.
- **Figures:** male / female / neutral, picked from the profile's sex answer; neutral when there is none.
- Manifest and cost log: `05-asset-manifest.md`.
