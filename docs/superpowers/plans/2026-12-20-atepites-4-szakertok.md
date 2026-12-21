# Átépítés — 4 Szakértők (plan, round 2)

Issue `mezo-r36n9.421.30` · branch `claude/atepites-4-szakertok-2683a7` · skill `/atepites` · epic `mezo-r36n9.421`.

Round 1 (council lead, four groups on one page, a busy Ma card) was rejected by the owner on 2026-12-21: „túl sok
minden keverdeik egy helyre", the cards „rendszeretelenül össze-vissza", „magyartalan és adat heavy". His answers in
the brainstorm: the hero is **„A mai teendő"**, the day's other items **„Lapozva a tetején"**.

## What he gets

With „Új kinézet" on, in Ma's teal; switch off: the old screens, untouched.

- **Ma card** (`PMaSzakertokRow` / `PMaSzakertokCard`, `PMaLegacyCards.swift`): one raised door — the area's clay icon,
  „Szakértők", one line of what waits today (`PSzkPageModel.maLine`: „Egy kérdés vár rád a kísérletről", „Ma 3 dolog
  vár rád", „Ma nincs új hír"), the round arrow. No „Most jön", no Igen/Nem, no „+1".
- **Szakértők page** (`PSzakertokPage`): back · title · „i". The hero „A mai teendő" (`PSzkTodayHero`): the day's
  cards one after the other in the page's one coloured card, „A heted"'s swipe deck with the dots; an answer sinks into
  a stamp. It replaces the „Ma a szakértőktől" sheet in the new look. Then three doors (`PSzkDoorCard`): **Kísérletek**,
  **Jóslatok**, **Vélemények rólad**, each with its icon and one line.
- **One card structure** (`PSzkCard`, every kind): face + small eyebrow (what · whose), one big sentence, at most one
  quieter line, one status line (a thin bar for „6. nap a 14-ből"), then the answers. Predictions lead with Atlas's own
  sentence and „hétfő reggel kiderül"; the „> 4 · múlt héten 4" numbers are gone.
- **„i" sheet** (`PSzkInfoSheet`): who the seven are and what each watches (the server's own life areas).
- **Kísérletek page**: the running one as the lead (what, why, the fourteen days, what it measures), else the waiting
  card with the data per measure; „Korábbi kísérletek" with what each showed and kept / let go.
- **Jóslatok page**: lead „18/27 bejött eddig"; „Most futnak" (sentence + when it turns out); „Kiderültek" (verdict,
  what was measured, „Hasznos volt?" on the weekly ones); „Ki hányszor talált" + the percent footnote.
- **Vélemények rólad page**: the opinions as the deck, three answers each; one line on what the answers do.
- **Expert faces**: each expert's clay icon on a seat in the hue of the area it speaks for; Atlas is the pearl.
- **Words**: the server still writes „Boop · …"; the new screens say Atlas (`PSzk.voice`); server rename
  `mezo-r36n9.421.36`.

## Entries

1. Ma card → page (the only door in the new look). 2. Old look: Ma card head → page through `SzakertokDoor`.
Checked and not entries: the chat's Szakértők sheet, the check-in's finishing page, A heted, the bell.

## Parity

Every control and data field of round 1 is still there, moved: the day's answers (tick, 1–10 / hours, offer, result +
habit wizard, confirm, weekly feedback, check-in door) from the Ma card and the sheet into the hero; the groups into
the three pages; the council names behind „i". **Removed on the owner's word** (2026-12-21): the Ma card's lead line,
beads, „+N", round answers and Monday's weekly block (all in the hero now); the predictions' big threshold and the
weekly baseline („múlt héten 4"); the page summary line. **Not built, no data:** a history of answered opinions (the
server only sends open ones).

## New patterns

1. **Area hub** — a hero deck of today's items in the page's coloured card, then doors (raised: icon, name, one line,
   round arrow) to the area's own pages. 2. **One card structure** for an area's mixed cards (eyebrow, one sentence,
   one status line, answers).

## Pictures — after the OK

Stand-ins now: Ma card `brain`, Kísérletek `chart`, Jóslatok `sparkle`, Vélemények `chat`; page scenes `szokas`,
`naptar`, `beszelget`. New: 4 icons (`szakertok` the council, `kiserlet` a flask, `joslat` a crystal ball, `velemeny`
two speech bubbles) and 3 scenes, man and woman (`kiserlet`, `joslat`, `velemeny`). About 0.05 + 0.35 USD.

## Kész, ha…

- [x] Parity as above, stills light + dark: Ma card, page, the three pages, „i", every card kind in the hero.
- [x] Switch off unchanged: `SzakertokMaCardTests` and the app suite green; one still with the switch off.
- [x] Entries land on the new screens.
- [x] Looks: largest accessibility size, iPhone SE width, empty / loading / failed / offline, Reduce Motion.
- [x] VoiceOver: every control labelled, faces hidden, doors read as one button.
- [x] Canon: one coloured card per page, Ma's teal, symbols via `PCSymbol`; `kanon.md` §10 gets the two patterns.
- [x] Gates: `xcodebuild test` BoopKit + app; `PSzkTests` (voice, compare, maLine, door lines); `gen-codemap`;
      `lint-docs` 0 errors.
- [x] Books: `terkep.md` row `kész`, `kepek.md` new icons + scenes, `boop-ios.md`, roadmap + milestone, decision in
      `14-decisions.md`.
- [ ] Shipped: merged to main (`--no-ff`, detached `origin/main`), pushed, primary checkout fast-forwarded.
      **Phone install: the coordinator, on the owner's word.**

## Amire most adsz engedélyt

- Merge to main and push (switch default off).
- The Ma card change in `PMaLegacyCards.swift` and the door line in `SzakertokRow.swift`.
- Picture budget: **at most 0.50 USD** for 4 icons and 3 scenes (so far 10.94 spent, with this at most 11.44 of 13).

## Evidence (2026-12-21)

Stills light + dark of the Ma card, the page, the three pages and „i"; loading, failed, offline, not available, no data;
the largest accessibility size; iPhone SE (3rd gen); switch off (the old page). VoiceOver tree: every door, answer and
the „i" labelled, faces hidden. App tests 1308 / 1308; BoopKit 2197 with one known timing flake
(`LearningPauseTests`, passes alone). `PSzkTests` 11 / 11. Fresh-context review (most capable model): 3 should-fix and
7 nits, all fixed in `fix(ios): Szakértők review round`. Pictures: e13 + s23, 0.252 USD (ledger 11.19 of 13).
