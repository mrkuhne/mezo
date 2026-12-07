# Boop S6 — the deep screens in the new dark look (plan)

- **Issue:** `mezo-r36n9.288.10` (parent `mezo-r36n9.288`) · **Branch:** `feat/boop-mely-kepernyok` (one branch per step,
  each merged on its own)
- **Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §7 S6+, §8, **§11 (the agreed look)**
- **No new visual round:** every screen is rebuilt from the approved S1 kit (`BoopDesign/Vilagos/`, VK*). New kit
  pieces are only compositions of §11 tokens: `VKSheetFrame`, `VKCloseButton`, `VKButton`, `VKChip`, `VKTile`,
  `VKGlyphDisc` (`VKSheet.swift`), `VKRing(sweeps:)` for a ring dragged as an answer.
- **Rings:** owner decision 2026-12-07 (relayed by the programme session): every progress ring becomes one shared
  „dial" (`VKDialRing`, built by the Kaja session). No second ring is built here: the check-in answer uses today's
  `VKRing` and swaps to `VKDialRing` once it is on main (same for any other ring on a deep screen).
- **Owner feedback on the first draft (2026-12-07):** (a) the ground is too dark everywhere — the greyer ground
  `#202125` comes with the Edzés session's kit merge, and every repainted screen uses `VK.ground`, so it follows;
  the screenshots below were taken with that ground. (b) The „+" is **one floating panel** over the „+" button (no sheet, no
  „Rögzítés / Mit rögzítesz?" head, no free-text line — free-text meals start from „Szöveg"), holding only icon buttons
  with their names; the doors' short lines stay as VoiceOver text. Same rule for every grid of choices
  on the deep screens (the quick-log sheets, Este's choices).
- **App only.** No server, contract, `BoopAPI`, project-file or production data change.

## The inventory — reachable from the new shell, still in the old look

Recon 2026-12-07 (every entry point checked). Already new: Ma, Napló, Test, the score pages, the chat (two
leftover glyphs). Not reachable any more (no work): the day sheet, the pulse sheet, the old Napló day sheet, the
reminders page (hidden area guard holds everywhere).

| # | Step (order = how often he meets it) | Screens | Size |
|---|---|---|---|
| 1 | **„+" sheet** | „Mit rögzítesz?" as one card of icon buttons, the toast every quick log ends with, the floating „+" over a room, the chat's two leftover glyphs | M |
| 2 | **Quick-log sheets** | Víz, Kiegészítők, Súly (weight entry), Alvás (manual night), Napló line; the shared „Mikor?" row | M |
| 3 | **Check-in** | the questions (the ring is the answer), the payoff page | L |
| 4 | **Este (day close)** | the evening close, the closed-day card, the refused row | L |
| 5 | **Alvás room + sleep detail** | the room's Ma / Hét / Előzmények, its info sheet, „Az éjszaka részletei" sheet, the bedtime toggle | L |
| 6 | **Súly room** | Ma / Test / Napló, info sheets, „Súly rögzítése" (→ step 2's sheet) | L |
| 7 | **Account sheet** | „A fiókod" + the language section, sign-out | S |
| 8 | **Health connect + empty rooms** | permissions, the 60-day backfill, the room's empty / loading / retry page | M |
| 9 | **First run** | sign-in, onboarding (profile, weight dial, connect, hello), splash, offline screen | L |
| 10 | **Edzés deep screens — after S4 merges** | player, briefing, ceremony, closing note, block builder + its sheets, new block, year plan, technique picker, week review, swap sheet, gym settings, sport log, „Megvolt" sheet | L (scope fixed once S4 is on main) |

Excluded: everything under `Etel/` (the Kaja session owns it), hidden areas (Pénz, Levél, Évad, Energia, Forma,
kapacitás, emlékeztetők, receptek/kamra/menü, orb ring), DEBUG-only previews.

## How each step runs

1. Rebuild the screen's view code on VK pieces; logic, models, routes and texts stay (only wording that names the old
   look changes). Old NK code that only that screen used stays in the kit (no deletion in this programme).
2. Simulator check with the preview switches (`-previewOpen capture|checkin|este|water|…`, `-previewRoom alvas|suly`).
3. Gates → docs → merge (`git fetch && git rebase origin/main`, local `--no-ff`, `git push origin HEAD:main`,
   regenerate `docs/CODEMAP.md`, fast-forward the primary checkout) → ÁLLAPOT in the issue.
4. Step 10 waits for S4's message; meanwhile steps 1–9 go on.

## *Kész, ha…* (every step)

- **Parity:** every control, field, chip, button and data value of the screen is still there and does the same; no
  behaviour change (same saves, same routes, same toasts, same accessibility actions). Checked against the old file.
- **Look:** §11 tokens only (ground, ink levels, card, hue pairs, lit head panel, glass chrome); no painted sky, no
  photo, no serif/Outfit/mono type, no emoji, never „Mezo".
- **States:** empty, loading, error, offline and (where it has one) the already-done state each render in the new look.
- **Accessibility:** Dynamic Type at the largest size does not break the layout (gauges and chrome cap at xxLarge);
  every touched control has a VoiceOver label; touch targets ≥ 44 pt.
- **Smallest width:** checked on the smallest iPhone simulator (no clipping, no horizontal scroll).
- **Reduced motion:** no sweep/slide; fades only.
- **Gates:** `xcodebuild test` BoopKit + Boop green (known red tests on main are named, not hidden);
  `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- **Docs:** `docs/features/boop-ios.md` (look section), the handbook page of the screen, a release row per merge.
- **Shipped:** merged to main; at the end installed on the phone and walked through.

## Amire most adsz engedélyt

- **Merging each step to main** as soon as it is green (ten small merges, no extra question in between).
- **Phone install once, at the end** — only when no other session is installing at that moment; if one is, I wait
  for it and install after. If the phone is locked, that install is the one thing left in the report.
- **Small shared touches:** the shell's toast and the sheet backgrounds in the shell file (no one owns it since S1
  merged), and additive pieces in the shared new kit folder (the Edzés session also adds pieces there — agreed with it,
  it changes the ground to a greyer tone; I build on whatever is on main).
- **Edzés deep screens later in this same work**, once the Edzés tab session has merged (it tells me).
- No server, no production data, no cost.

## Before / after (the first two screens, built on the branch for this report)

![„+" sheet — before / after](assets/2026-12-07-mely-kepernyok/capture-elotte-utana.jpg)
![Check-in — before / after](assets/2026-12-07-mely-kepernyok/checkin-elotte-utana.jpg)
