# Átépítés 7 — Keretem és kredit (plan)

> bd `mezo-r36n9.421.24` · branch `feat/atepites-7-kredit` · skill `/atepites` · no prototype version (a fresh rebuild)

**Goal.** The Keretem sheet, the tier chooser, the credit pack sheet and the unlock sheet in Atlas · Porcelán behind
the „Új kinézet" switch; with the switch off, today's app test for test. Nothing about what is sold, for how much or
how it is bought changes: every price, tier name, limit and legal line comes from the same rules and the same
purchaser as today (`KeretemRules`, `KeretemLabels`, `StorePurchaser`).

**Architecture.** New screens in `ios/Boop/Porcelan/Kredit/` (`PKeretemPage`, `PKeretemNap`, `PSzintValaszto`,
`PCreditPackSheet`, `PCreditUnlockSheet`, `PKreditParts`). The rules the old screens computed privately move, unchanged,
into `ios/Boop/Kredit/KeretemRules.swift`, which both looks call (no forked logic). Two shared doors in
`ios/Boop/Kredit/KreditDoors.swift` pick the look: `KeretemSheet` (every Keretem opener) and `CreditUnlockDoor`
(every unlock sheet). Only the kit's existing parts are used; no kit file changes; no new picture.

## Entries (each lands on the new screen with the switch on)

| # | Where | Door |
|---|---|---|
| E1 | The credit counter in the header of Ma and Napló (Porcelán shell) | `PorcelanShell` → `KeretemSheet` |
| E2 | The old Ma and Napló counter (switch off) | `MaPage`, `NaploPage` → `KeretemSheet` |
| E3 | The chat's „Mélyebben" refused for credit | `BoopTabView` → `CreditUnlockDoor` |
| E4 | Keretem's „+1 este / éjszaka" refused for credit | `PKeretemPage` → `CreditUnlockDoor` |
| E5 | Keretem → tier chooser, pack sheet; unlock → pack sheet | inside the area |

Not entries today: the account sheet has no Keretem row; the food photo's „kevés a kredited" is a line of text with no
door. Neither is added (nothing invented).

## Screens and parity (60 rows, all *megvan* in the first cut)

**Keretem** (`KeretemPage` + `KeretemNap` → `PKeretemPage` + `PKeretemNap`), `PCSheetPage("Keretem", scene: tervez)`:
1 tier and monthly price (a pill in the hero) · 2 close · 3 balance dial against the ceiling with the share (the words
„a plafonból" move into the dial's spoken label) · 4 next grant as the dial's outer arc · 5 „Egyenleg" / „Gyűjtött
kredit" · 6 the balance with the credit mark, spoken „Kredit: x" · 7 Free line · 8 „{nap} +{jóváírás} · plafon {x}" ·
9 „Megújul {nap}" · 10 „Utoljára frissítve" when stale · 11 the 80 % note once per cycle (shared key, Atlas's pearl) ·
12 today's credit and maximum (spoken) · 13 yesterday (spoken) · 14 kímélő line · 15 the five day items with title,
detail, value and state (a clay icon each; done = tick, open = ring, none = faded; spoken as today) · 16 perfect day ·
17 day failed line · 18 the week's seven days with letters (spoken) · 19 the week line · 20 the kímélő note ·
21 meters (same filter, label, value, unit, bar) with a clay icon each · 22 background meters' words ·
23 „+1 este ma · 0,5" / „+1 éjszaka ma · 1,0" (raised, spoken as today) · 24 „Ma este / éjjel lesz egy plusz" ·
25 a refused extra opens the unlock sheet · 26 the price list with clay icons (spoken) · 27 „Szint váltása" (primary) ·
28 the pack button with its price, short at accessibility sizes · 29 the „hamarosan" line · 30 error + „Újra" ·
31 loading bones („Betöltés") · 32 overview + day refresh on open · 33 the hero stacks at accessibility sizes.

**Tier chooser** (`SzintValaszto` → `PSzintValaszto`), `PCSheetPage("Mennyi Atlas kell?", scene: cel)` („Boop" →
„Atlas" in the title and the intro, the only wording change): 34 title + intro · 35 Free / Plus / Pro, Plus first ·
36 „A tiéd" / „7 nap ingyen" · 37 App Store price (server fallback) + „/ hó" · 38 deep-answer bar and line ·
39 the tier's lines with ticks · 40 own tier: gift line or „Megújul" · 41 „Kipróbálom 7 napig" / „Plus-ra váltok" /
„Egy pillanat…", locked while buying · 42 Free's „mondd le az App Store-ban" · 43 renewal terms · 44 Felhasználási
feltételek · 45 Adatkezelés · 46 Vásárlások visszaállítása · 47 the „még nem ért át" line · 48 products load on open.

**Pack** (`CreditPackSheet` → `PCreditPackSheet`): 49 „40 kredit" · 50 „Egyszeri vásárlás…" · 51 balance now and after
(spoken „Egyenleg utána") · 52 „Megveszem · 1 990 Ft" / „Egy pillanat…", closes on success · 53 close.

**Unlock** (`CreditUnlockSheet` → `PCreditUnlockSheet`): 54 „Ez 1,0 kredit" · 55 why · 56 now and after (two spoken
forms) · 57 „hamarosan" line when selling is off · 58 „Kredit vásárlása" → pack sheet, else the action and close ·
59 close · 60 the pack sheet opened from here closes both.

## New pattern (owner picked the tiles, 2026-12-19: „Mehet, csempés”)

**A choice between plans.** Picked: the three tiers as raised tiles in one row (`PCChoiceTiles`, the same part as the
look picker in settings), the chosen one pressed in; what it gives is read in one well under them, and its one action is
the page's primary button. Alternative shown and dropped: today's swipe carousel of three cards (`PCCarousel`).

## Az én döntéseim

No area hue (#274). Scenes: Keretem `tervez` (reading his plan), the chooser `cel` (flag on the summit); the two small
sheets none. Readings in wells, the only raised things are the actions. The 80 % note speaks as Atlas (pearl). The
balance's before / after are two numbers side by side, no arrow (`docs/IZLES.md`). Feature icons from the clay set
(brain, chat, sparkle, sun, calendar, evening sun, moon; the envelope stays drawn).

## Kész, ha…

- [ ] Parity 60 / 60 with stills or tests; nothing new invented.
- [ ] Switch off: today's Keretem, chooser, pack and unlock unchanged (app tests pass; one still).
- [ ] Entries E1–E5 land on the new screens with the switch on.
- [ ] Light and dark, largest accessibility size, smallest iPhone, loading / error / offline (stale) states.
- [ ] VoiceOver: every control labelled, removed words carried by labels, figure hidden.
- [ ] Canon: no area hue, one scene per sheet, `PCSymbol` for every symbol, controls drawn; against `kanon.md`,
      `kepek.md`, `docs/IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `KeretemRulesTests` (new); `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 7 `kész`, `kanon.md` §10 (the plan chooser), `docs/features/boop-ios.md`, roadmap,
      decision in `14-decisions.md`.
- [ ] Merged to main and pushed. Phone install: the coordinator, on the owner's word.

## Amire most adsz engedélyt

Merge to main and push. One-line doors in files of other, finished areas: the Porcelán shell (plus one preview-only
line), the old Ma and Napló pages, the chat's main view (the „Mélyebben" sheet; the 3b session works in that folder and
is told). The old Keretem and tier chooser hand their private rules to `KeretemRules` without any change in behaviour.
No picture, 0 USD (the total stays 9.44 of 10). No server, price or purchase change; no real purchase is made.
