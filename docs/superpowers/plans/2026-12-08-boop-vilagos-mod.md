# Boop — világos mód + párnás kinézet (plan)

Issue `mezo-r36n9.288.27` · branch `feat/boop-vilagos-mod` · spec `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §13
(owner OK on the spike 2026-12-08: light round 2 + the pillow/embossed dial carried into dark).

## Goal

A **Kinézet** switch on the Fiók sheet (Sötét · Világos · Rendszer szerint, default Sötét) that puts **every** Boop
screen, sheet and cover into the §13 light look, and the §13 pillow cards + embossed dial in **both** looks.
iOS only (no backend, no production data).

## Approach

The spike already proved the lever: kit tokens become `Color.vk(dark, light:)` with unchanged names (≈1300 call
sites follow for free), the glass becomes `VKPillow`, and the 44 forced-dark presentations follow `\.vkScheme`.
The remaining work is the ≈2000 literal `.white` / `.black` inks and fills outside the tokens, the older Napkelte
(NK) kit used by the rooms, the room looks (`EtelLook`), and the icons' contact shadow. These are swept area by area,
each checked in the simulator in both looks. The Kinézet card stays hidden (DEBUG launch only) until the sweep is
done, so an intermediate main never offers a half-light app.

## Steps (each a commit; ✱ = merged to main at that point)

1. **Kit foundation.** Keep the spike's kit work, clean it: `VKAppearance` (+ unit tests: default dark, stored raw
   values, scheme mapping), tokens per §13.2, `VKPillow`/`VKPillowPaint` (both looks), `VKDialPlate`/`VKDialGloss`,
   `VKHue.text`, hero pastels, `VKGlassInk`; remove the `-vkDarkClassic` spike switch and the unused dark glass path;
   the rest of `Vilagos/` (VKRitmus, VKSheet, VKFlow, VKArea, VKScale, VKBoop, VKRing, VKWeekStrip, VKMacro, …)
   swept to `VK.fg` / `VK.ink*` / `hue.text`. Contrast tests: ink, ink2, ink3 and every `VKHue.text` ≥ 4.5 : 1 on the
   light ground and the pillow fill; ink2/ink3 kept in dark. `.vkScheme()` everywhere (done in the spike).
2. **Napkelte kit + room looks.** `Napkelte/` tokens, `RoomLook` (`NKRoomLook` light defaults), `Glass`, `AreaBlocks`,
   `Train`, `Ritmus`, `Wall`, `Charts`, `LoadCharts`, `Proposal`, `News`, `Frames`, `Area`, `Drill`, `When` → the same
   tokens; `EtelLook.kaja` / `.room` get light answers; `EtelLookTests` contrast tests run in both looks;
   `NapkelteTokensTests` resolve against an explicit trait. ✱ **merge 1** — the new dark (pillow, embossed dial)
   reaches main; light still hidden.
3. **App sweep, area by area**, each checked in the simulator in both looks (Dynamic Type xxxL on its heaviest page):
   a. Shell, Ma, score pages, Napló, Test, Kezdőlap, Capture („+”), BoopChat, Onboarding, Auth, Splash/Offline.
   b. Kaja + Étel (Composer, recipe review, pantry, barcode, meal moment, glucose, menus, settings).
   c. Edzés, EdzesFul, EdzesTerv (player, briefing, ceremony, block builder, year plan, new block).
   d. Évad, Kapacitás, Ritmus (check-in, este), Sport, Súly, Pénz, Levél, Emlékeztetők, Connect, Penz sheets.
   Rule per literal: ink on glass → `VK.fg`/`VK.ink*`; faint fills/strokes → `VK.fg.opacity(x)`; hue light end as
   text → `hue.text`; white primary capsule → `VK.fg` + `VK.ground` label; real white (gloss, type over a photo or a
   solid colour, icon highlights) stays white. ✱ **merge 2**.
4. **Icons + switch on.** Script: every `kaja-*` / `kaja-ikon-*` / `kaja-edzes-*` / `food-*` imageset gets a light
   appearance variant (contact shadow 50 % → 22 %), `Contents.json` `appearances` luminosity; Kinézet card visible on
   the Fiók sheet; DEBUG `-appearance light|dark|system` launch argument for review; README launch-flag row.
5. **Verification round** (one full round, then only what a fix touched): every screen of the four areas plus every
   sheet/cover in both looks (screenshot sweep), Rendszer szerint following a phone switch, a sheet open while
   switching, smallest iPhone width, Dynamic Type xxxL, VoiceOver on the switch, reduced motion (no sweep, cross-fade
   only), Increase Contrast. Final fresh-context review on the most capable model; fix Critical/Important.
6. **Close.** Gates, docs, handbook, decision + release rows, ✱ **merge 3**, phone install, one Notion sync,
   Hungarian report.

## Kész, ha…

- [ ] Fiók → Kinézet: Sötét / Világos / Rendszer szerint; the choice survives a relaunch; default Sötét; Rendszer
      szerint follows the phone after it switches.
- [ ] In Világos every screen, sheet and cover of Ma, the score pages, Napló, Test, Kaja/Étel, Edzés (player
      included), Évad, Kapacitás, Ritmus, Sport, Súly, Pénz, Levél, Emlékeztetők, Fiók and the „+” panel is light per
      §13 — no dark sheet left, no white-on-white or invisible text (screenshot sweep as evidence).
- [ ] In Sötét the same screens show the pillow cards and the embossed dial (§13.3–13.4), otherwise unchanged.
- [ ] Text contrast WCAG AA (≥ 4.5 : 1 body, ≥ 3 : 1 large) for ink, ink2, ink3 and every hue text in both looks
      (unit tests), and no visible failure in the sweep.
- [ ] 3D icons show the lighter contact shadow in light.
- [ ] Dynamic Type at the largest sizes and VoiceOver labels unchanged; the switch's tiles read their names and
      „kijelölve”; reduced motion = no motion beyond the cross-fade; smooth scroll on Kaja and Ma in both looks.
- [ ] Parity: every control and data field of every touched screen still present; no behaviour change.
- [ ] Never emoji, never „Mezo” in a visible string; no personal health values anywhere.
- [ ] Gates: `xcodebuild test` BoopKit + Boop green; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`
      0 errors / 0 stale.
- [ ] Docs: `docs/features/boop-ios.md` (look §, the setting, the launch flag), feature-index row, milestone entry,
      handbook page (Kinézet), `_dontesek.json`, `_kiadasok.json`, `_jegyek.json`; spec §13 true to what shipped.
- [ ] Shipped: merged to main, installed on the phone, walked through in both looks; Notion `check` exits 0.

## Amire most adsz engedélyt

- **Három beolvasztás a fő ágba** (1: az új sötét kinézet, a kapcsoló még rejtve; 2: minden oldal világos változata;
  3: a kapcsoló bekapcsolva, ikonok, lezárás) — a szokásos helyi beolvasztással.
- **Telepítés a telefonodra** a végén (`install-on-phone.sh`); a telefont fel kell oldanod, ha zárva van.
- **A sötét kinézet is változik**: párnás kártyák és dombornyomott korong a mostani üveg helyett (ezt kérted).
- **Közös fájlok más munkákkal**: ez a munka szinte minden képernyőfájlhoz hozzányúl (csak színek). Két másik munka
  fut most az Étel (gyors ételrögzítés) és az Edzés (mezociklus-tervező) területén; egyeztetek velük, és ha ütközés
  van, mindkét oldal változását megtartom. Nincs szerver-, adat- vagy költségváltozás.
