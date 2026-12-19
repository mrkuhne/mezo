# Átépítés — 29 Szokások (plan)

Issue `mezo-r36n9.421.25` · branch `feat/atepites-29-szokasok` · skill `/atepites` · epic `mezo-r36n9.421`.

## What this run covers (the cut, SKILL §3)

| Part | Today's code | This run |
|---|---|---|
| Szokások page | `SzokasokRoom` (303) | `PSzokasokPage` |
| One habit's page | `SzokasHabitPage` (201) | `PSzokasHabitPage` |
| Chain editor | `LancSzerkeszto` (172) | `PLancSzerkesztoPage` |
| „Atlas javasol" | `BoopJavasolSheet` (109) | `PAtlasJavasolSheet` |
| Habit wizard, 7 steps | `SzokasVarazslo` + `SzokasWizardParts` (890) | **row 29b**, own run: its step page is a new pattern that rows 9 (Bejelentkezés) and 30 (onboarding) design right now; 29b reuses theirs instead of a third one. Until then every „Új szokás" / „Szerkesztem" opens today's wizard (SKILL §0: a rebuilt page links to an old one). |
| Ma card | `SzokasokMaCard` / `PMaSzokasokCard` | done in A2; only the door changes |

Nothing is hidden (`HiddenAreas.swift`: the chain reminders are Szokások' own, not the hidden Emlékeztetők area).

## Entries (all through one door, `SzokasokDoor.room`)

1. Ma card, filled (both looks) → page. 2. Ma card, empty → wizard (old, 29b). 3. A chain reminder's tap
(`boop://szokasok/<chain>` → `RitmusRouter.openSzokasok` → Ma → page), both looks. 4. Rutin page's Szokások tile
(`RutinHub`, rows 27–28 stay old) → page. 5. Szakértők „Megtartom" → wizard (old, 29b). 6. The chat's habit card
writes the habit itself and opens nothing: no route to change.

## Parity (64 / 64 megvan)

Page 34: both chains' done/total, title, streak, best, paused, tagline (→ VoiceOver), loading / failed+Újra / offline,
chain head icon, „x / y ma" (→ the lead dial), the week beads + „Kezdjük újra", empty chain, tick/untick (off for
data-ticked and paused), rope coloured by anchor, title, „adatból" (→ a small spark, spoken „adatból"), caption,
yesterday toggle, strength %, open habit, over-cap line, „Lánc szerkesztése" (→ round pencil, label kept), two reminder
switches, time + source, time picker, „Rutin szerint", „Új szokás", „Boop javasol" (→ „Atlas javasol" in the pearl),
error line, forgiveness line, refresh on open and pull, back.
Habit page 12: title, chain + place, anchor, celebration, automaticity %, stage word, the four stages (drawn, names
spoken), estimate (incl. counting / unreachable), 8-week grid + legend, three signals, „Szerkesztem" (round pencil),
back. Editor 12: name + save, pause + its line, rows (icon, title, anchor), up/down, edit, two-step delete, empty
chain, reorder note, „Új szokás ebbe a láncba", error line, busy, back. Javasol 6: title + close, intro, chain chips,
thinking, no answer, idea (title, anchor, reason, „Ezt építem" → wizard filled in).

## Az én döntéseim

- Hue: Ma's teal (the card and the reminders open it from Ma); the chains keep their marks from Ma's card (morning
  rose, evening violet). Candidate shown: neutral (#274), `-pSzNeutral YES`.
- Scenes: `szokas` (page, editor), `este` / `szokas` (habit page by chain), `tervez` (javasol sheet). No new picture.
- Lead: the two chains' dials, streak, best and week in one pressed-in card; the chain's own head carries only its
  name and the pencil. The recipe is read-only rows (bell, star) with no „→" (`IZLES.md`). Missed days on the grid are a
  red rim, not a pale red fill, so they never read as a paler „done" on the rose chain.
- `SzWizardLaunch.suggestion` is the one hand-over from an idea to the wizard, used by both sheets (tested).

## New patterns (kanon §10 after the OK)

1. **Lánc kötele** (`PSzokasokPage.row`): a chain's steps on one tray, each with a round tick on the left (raised =
   tap to tick, filled in the chain's colour = done, pressed-in = it ticks itself from data), joined by a rope in the
   chain's colour where a step hangs on the one before.
2. **Napok rácsa** (`PSzokasHabitPage.grid`): weeks as columns, days as rows in one well; done filled in the hue,
   missed an empty cell with a red rim, no day quiet.

## Kész, ha…

- [ ] Parity 64/64 with stills or tests · [ ] switch off unchanged (app tests, one still) · [ ] entries 1, 3, 4 land on
  the new page with the switch on · [ ] light + dark, largest text, smallest iPhone, loading / failed / offline / empty
  chain, Reduce Motion · [ ] VoiceOver labels on every control, the figure hidden · [ ] canon: one coloured card,
  teal, one scene, `PCSymbol` for set symbols · [ ] gates: `xcodebuild test` BoopKit + Boop, `gen-codemap`,
  `lint-docs` 0 errors · [ ] books: `terkep.md` (29 kész, 29b new row), `kanon.md` §10, `boop-ios.md`, roadmap +
  milestone, decision in `14-decisions.md` · [ ] merged to main (`--no-ff`, detached `origin/main`), pushed, primary
  checkout fast-forwarded. Phone install: the coordinator, on the owner's word.

## Amire most adsz engedélyt

Merge to main and push. Picture budget: **0 USD** (no new picture; total stays 9.44 of 10). Files of other areas:
one door line each in `Ma/MaPage.swift`, `Porcelan/Ma/PMaPage.swift` (A2), `Rutin/RutinHub.swift` (rows 27–28, not
started); the hand-over line in `Szokasok/BoopJavasolSheet.swift` (same behaviour).
