# Átépítés 3a — Beszélgetés · válaszok (Atlas · Porcelán)

> bd `mezo-r36n9.421.19` · branch `feat/atepites-3-chat-valaszok` · skill `.claude/skills/atepites/` · neutral (#274)
> Owner OK: look + plan in one (see „Amire most adsz engedélyt"). The first cut on the branch is the spike.

## Goal

Atlas's answers inside the chat in Porcelán, behind „Új kinézet", then **open row 2's door**
(`PChatDoor.opened = true`): with the switch on, the whole conversation (frame + answers + cards) shows in Porcelán.
Switch off = today's app exactly.

## The cut (§3)

Row 3 (~2,700 lines, ~15 card kinds, two sheets with four modes) is bigger than one run, so it splits along the
navigation:

| Part | What | When |
|---|---|---|
| **3a** (this run) | everything that appears **in the conversation**: the answer's words and streaming, the marks row (looked up · memories · facts · experts), the three reactions, „Mélyebben", the 80 % line, „Utánanéztem", what Atlas learned (Megjegyezném / Megjegyeztem / Elfelejtettem), and every card under an answer (single, several at once, plan, everyday, closed, „Megnyitom neked"), with their editing | now; **opens the door** |
| **3b** (new map row) | the sheets behind them: the „miért / források" sheet (looked up, memories, facts, experts, its inner page, the memory groups) and the recipe / weekly-menu page | next run; until then they open in today's look, as any not-yet-rebuilt page does (§0) |

## Design (new patterns, kanon §10)

1. **Atlas's answer** (`PChatAnswer`): the words flat on the table (row 2), headings in Outfit, quiet dots for
   bullets; under them raised mark pills (clay icon + count; pressed in while the server still counts) and three
   drawn round reactions, the picked one pressed in. „Mélyebben · 1" is a raised secondary with the credit glyph.
   What Atlas learned sits in a well with the pearl, its Igen / Ne / Visszavonom as round buttons.
2. **Proposal card** (`PChatCardFrame`): one white raised tray; the thing's clay icon on a seat **in its own area's
   hue** (water blue, meal honey, workout rose, weight violet, check-in teal; the chat itself stays neutral); title;
   round close. The card's picture (big Outfit value, drawn macro bar, the week as wells with the target day in rose).
   Foot: the problem line, the round pencil (Módosítom / tick to close), the one filled action. Facts that only show
   sit in one well with hairlines. A written / undone / expired card sinks into a well with its round undo; „Megnyitom
   neked" is a raised shelf row.

Reused: `PCStepper`, `PCChip`, `PCStatusPill`, `PCRoundButton`, `PCPrimaryButton`, `PCSecondaryButton`,
`PCGlyphSeat`, `PCShelfRow`, `PCRule`, `PCBar`, the clay icon set. **No new picture** (0 USD).

## Parity (3a): 85 / 85 megvan in the first cut

Answer 18 (words, caret, failed → Újra, degraded line, smart mark, 4 pills + pending, 3 reactions, Mélyebben + busy,
80 % line, Utánanéztem, proposed + note + Igen / Ne, learned + Visszavonom, forgotten, sheet opens) · router 6
(several-at-once, plan, everyday, single, closed, open; expiry by the minute; success haptic; edits survive) · frame
10 (icon, title, close, offline, failed / refused, Írom…, Újra, Módosítom / Bezárom, second word, wide, destructive,
writable) · pictures 10 (water, meal, move + day pick, journal, check-in, workout time, day close, sport / event,
pantry, plain) · editors 13 · several-at-once 5 · closed 7 (status words, line, why, undo, Mégis, „Megnyitom a
listát", „Indítom") · open 1 · plans 8 (habit + chains, experiment, recipe + Megnézem, menu + Kérek másikat, Rutin →
guided flow, own workout + editor, questions → answers sent) · everyday 7 (ticks, supplement view / edit / away,
food setting and fix change rows, remove, warning, weakening question). Same stores, same actions: `PChatActionCards`
is built from the very `ChatActionCards` value the old look gets (`init(_:)`), so no logic forks.

## Steps

1. First cut (done, commit `6f1544884`) → owner OK.
2. Open the door: `PChatDoor.opened = true`; `PChatVazTests.doorWaitsForTheAnswers` → asserts the door is open with
   the look on and shut with it off; a small builder test for `PChatLook` (every kind has a symbol the clay set knows
   or a drawn one, and a hue).
3. Verification round (stills: switch off · on; light / dark; largest text; SE width; offline, failed, busy, expired;
   Reduce Motion; VoiceOver labels via the accessibility tree).
4. Gates: `xcodebuild test` kit + app; `gen-codemap`; `lint-docs`.
5. Fresh-context review (most capable model) with this parity list and the diff; fix.
6. Books: terkep row 3 → 3a kész + new row 3b; kanon §10 two lines; `docs/features/boop-ios.md`; roadmap +
   milestone; decision #278; IZLES only if he rejects something.
7. Merge `--no-ff` from detached `origin/main`, push, primary checkout fast-forward, close the issue, backup.

## Kész, ha…

- [ ] Parity 85 / 85 with stills or tests; nothing invented
- [ ] Switch off: today's chat unchanged (app tests pass; one still)
- [ ] Entries: every chat door (tab, „Kérdezz Atlastól", a page's ask, the bell's chat link) lands on the Porcelán chat with answers once the door is open
- [ ] Looks: light, dark, largest text, smallest iPhone, offline / failed / busy / expired, Reduce Motion
- [ ] VoiceOver: every control labelled, removed words in labels, figure hidden
- [ ] Canon: neutral, marks in their area's hue only, one primary per card, `PCSymbol` for every set symbol, controls drawn
- [ ] Gates: kit + app tests, gen-codemap, lint-docs 0 errors
- [ ] Books: terkep, kanon §10, boop-ios.md, roadmap, #278
- [ ] Shipped: merged to main; **phone install left for later** (owner: „majd telepítjük később")

## Amire most adsz engedélyt

- Merge to main (behind the switch; with the switch off nothing changes) and **opening the chat's door** with it.
- Picture budget: **0 USD** (no new picture; running total stays 9.39 of 10).
- Phone install: not in this run unless you ask.
- Files of other issues: none.
