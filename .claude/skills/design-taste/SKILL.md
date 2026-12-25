---
name: design-taste
description: Use when designing, comparing or reviewing the layout of an Atlas screen, card or widget - before a first cut is shown to the owner, when choosing between layout variants, or when a critic scores simulator stills. Symptoms it catches - no clear lead element, filler or machine wording, the same fact twice, a label or abbreviation nobody explains, mixed progress units on one card, sections that run together, truncated or mid-word-broken text, missing VoiceOver labels.
---

# design-taste — the owner's six layout rules as a scoring sheet

The owner is a non-engineer who judges a screen in two seconds and has corrected the same faults about forty times
(`docs/IZLES.md`, decision #292). This skill turns those corrections into six rules that can be **scored on a still**,
so a builder can check a layout before he sees it and a critic can rank variants the same way every time.

**It does not replace** `docs/IZLES.md` (everything he decided, read it first), `.claude/skills/atepites/kanon.md` (the
Porcelán grammar: colours, parts, text) or `.claude/skills/atepites/elso-valtozat.md` (the ten first-cut checks and the
sorting table). Where they say more, they win. Talk to the owner about results in Hungarian business language.

## The six rules

Each rule has one question you answer by looking at the still, not at the code.

### 1. One clear hero
**Question:** cover the screen for a second, look again: does the eye land on one element, and is it what he opens
this screen for?
- Exactly one lead element per screen: the largest, on top, the only tinted card (`kanon.md` §2.2–2.3). At most one
  primary action.
- Everything else is visibly quieter. Values of the same kind share one size and face.
- The hero is the *answer*, not decoration: a state, a number with its meaning, or today's one to-do.
- **Fails:** two elements of equal weight on top · a big chart or dial that is not the point („a trend indokolatlanul
  nagy", „nem látom mire figyeljek") · a wide chart card on top of a subpage · no lead at all, only equal cards.

### 2. No filler text
**Question:** delete this text in your head. Does he lose anything he needs?
- Every text is a value with its unit, a name he cannot infer, or one whole Hungarian sentence about what is happening
  and what it means for him.
- **Fails:** a grey subtitle or label under a number · a section title the content gives away („Szokások" over
  habits) · praise and mood lines („Jó nap volt", „Szép munka") · a line under an icon's sentence · a state line on a
  door card (the name is enough) · machine wording with signs in the sentence (`→`, `±`, `+2,5 kg`) · a time stamp or
  count nobody acts on.
- A removed text keeps its meaning in the VoiceOver label of the element that now carries it.

### 3. Nothing twice
**Question:** for each fact on the screen, is there a second place that says the same?
- One fact, one place. What a graphic shows is not also written. A verdict and a message that say the same are one
  card. What has a shared control (the „+", the header calendar) gets no second button.
- A pinned live total is not repeated on the cards under it.
- **Fails:** the number in the ring and again beside it · a headline restating the big number · two lines about one
  result that could contradict each other („A terv fölött" over „Pontosan annyi…") · the same action twice in a menu.

### 4. No unexplained label or abbreviation
**Question:** would someone who never saw the app say what each number, word and mark means, without a legend?
- A number stands in one line with its unit and its meaning („x hét a célodig"), or beside a speaking icon from the
  clay set. Never a bare number.
- Allowed short forms are only everyday units: `kg`, `g`, `kcal`, `km`, `perc`, `óra`, `%`. Everything else is spelled
  out in his words („tartalék", not RIR; „Regeneráció", „Rutin").
- A chart answers by itself what the line is and where the goal is. A colour means one thing; a bar that shows one
  frame has one colour.
- **Fails:** „mi a saját, mi a 0,4, mi a febr. 1.?" · engine shorthand · an eyebrow of jargon · a vague or stand-in
  icon shipped as final · a legend needed to read a chart („nem értem most a csík az a cél vagy … mi a vége?").

### 5. One progress unit per card
**Question:** how many different ways does this card measure „how far am I"? The answer must be one.
- One card shows its thing in one way: *either* a count („4 / 6 edzésnap"), *or* a bar, *or* a ring, *or* a
  percentage. Not a dial with „hét / 12" and a badge („három eltérő egység. nem jó így").
- The same unit returns wherever that quantity returns on the screen and on its sibling cards.
- Every count on a screen speaks of the same period (one week's numbers on a page).
- What must be reached moves toward green, a limit toward red. Never a countdown („még 2 nap").
- **Fails:** `58 %` next to `7 / 12` on one card · days on one sibling card and percent on the next for the same kind
  of thing · a multi-coloured bar for one quantity.

### 6. Visually distinct sections
**Question:** squint at the still: can you count the sections, and does each one look like one thing?
- Each section is one unit about one subject, with its own speaking icon, separated by space or by its surface
  (raised · pressed-in · flat), never by a grey heading alone.
- Numbers of different kinds side by side each stand in their own field of equal size („nagyon összefolynak").
- Things he picks from are separate cards, not rows that run together.
- **Distinct is not different:** sibling cards share one skeleton, alignment and order (icon, sentence, state line).
  Sections differ by content, icon and hue mark, not by a new card design each („nem zavaró, hogy nagyon eltérő
  kártya designok vannak?").
- **Fails:** everything on one card or one tray · a section that only a heading separates · three card designs for
  three siblings · a card inside a card.

## Checks that fail a variant whatever its score

These are not taste. One miss is a **serious** problem.

| Check | Fails when |
|---|---|
| Truncation | any text ends in „…", is clipped by its box, or loses a line at any size in the matrix |
| Mid-word break | a word is split without a hyphen, a number is split from its unit, or a one-letter line appears |
| Overlap | text or controls cover each other, the bottom bar or the status bar |
| VoiceOver | a control has no label · a label is an image or symbol name · a value shown only as a graphic is not spoken · a text removed for rule 2 is not carried by a label · the decorative figure is not hidden · the reading order is not the visual order |
| Reach | a control or data field of the old screen is no longer reachable (in front or one tap away) and the owner did not drop it |
| Words | an emoji, „Mezo" or „Boop" in a visible string; English left in the interface |

## The evidence a score needs

Score stills, never descriptions. The matrix for one variant of one screen:

- **Devices:** the smallest supported iPhone (iPhone SE, 4.7") and a large one (iPhone 17 Pro Max).
- **Text size:** the default and the largest accessibility size.
- **States:** every state the screen really has; at least **empty**, **partial** and **full**.
- That is 2 × 2 × 3 = 12 stills at least, the first screenful of each, plus one scrolled still where the screen is
  longer than one screenful. The app's default look (dark) for all; the light look for the full state on both devices.
- **VoiceOver:** the accessibility tree of the full state as text (the simulator's `inspect`), one per device.

A cell that is missing is reported as missing. It is never assumed to pass.

## Scoring (the critic's contract)

The critic did not write the code and gets only: this file, `docs/IZLES.md`, the stills, the accessibility trees and
one line on what the screen is for. It does not get the builder's reasoning.

Per variant, the output is exactly this, in this order:

1. **Score table** — one row per rule, 0–3: `0` broken on the first screenful · `1` a clear miss he would correct ·
   `2` minor, visible only when looking for it · `3` clean. Total out of 18.
2. **Hard checks** — the table above, pass or fail per row, with the still that fails.
3. **Problems** — one line each: `severity · rule or check · still (device, size, state) · where on the screen ·
   what is wrong · the smallest fix`. Concrete: quote the text, name the element.
4. **Verdict** — one sentence: what this variant does better than the others, and what it gives up.

**Severity:** *súlyos* = any failed hard check, or a rule at 0–1 · *közepes* = a rule at 2 that he would notice ·
*apró* = polish. A variant is ready to show only with **no súlyos problem in any cell of the matrix**. After a fix,
re-score only the cells and rules the fix touched (`munkamenet` §Verification).

**Ranking variants:** fewest *súlyos*, then the higher total, then the better largest-text stills. A tie is the
owner's choice: show both with the trade-off in one sentence each.

## Common mistakes

| Mistake | Instead |
|---|---|
| Scoring from the code or from the builder's summary | Only the stills and the accessibility tree count |
| Emptying the screen to pass rules 2 and 3 | Each card in front still tells its state by itself: one value or graphic and one plain line („most sokkal kevesebb van rajta" is also a miss) |
| Fixing truncation by shrinking the type or cutting the sentence to a stub | Let it wrap, stack side-by-side parts under each other at large sizes, or shorten the wording to a whole sentence |
| Making sections distinct with a new card design or a stronger shadow | Space, surface kind, icon and one hue mark (`kanon.md` §2.1: never strengthen a shadow locally) |
| Adding a label to explain a number | One line: number, unit, meaning; or a speaking icon |
| A legend under a chart | Redraw the chart so it reads alone |
| Passing the default size and assuming the largest | The largest size on the smallest iPhone is where most hard checks fail |
| Calling a problem *apró* because it is cheap to fix | Severity is what he sees, not what it costs |

## Keeping this file true

When the owner rejects a layout for a reason these six rules do not cover, add a dated line to `docs/IZLES.md`. If the
same kind of miss shows in a second area, it becomes a rule or a *Fails* line here, with his words. Rules are never
removed without his word.
