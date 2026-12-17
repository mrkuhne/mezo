# 05 · Text diet on the five main pages

Owner request (2026-12-14), the philosophy to carry over: remove the text we write needlessly; where possible let a
gauge, a progress bar or colour tell a value's direction and its scale; do not write out what is obvious; use icon
buttons (a checkmark instead of „Mentés”, a pencil, a plus).

Scope: the five main pages (Ma, Étel, Napló, Edzés, Test) of the Porcelán face, plus the save / cancel buttons of the
Napló journal sheet. Detail pages keep their text for now.

## Rules every page follows

1. **Cut a text when a visual already says it** — a dial's colour or band, a ring's fill, a bar, a glyph ring's state
   (dashed = missed, filled = done), a highlighted item — or **when it repeats something on screen** (a headline that
   restates the big number, an eyebrow that restates the day the strip already shows, a subline that restates the
   title, a pill that restates a bar).
2. **Value, direction and scale are drawn:** a dial with its `band:` for the target / normal range, bars, colour by
   direction (`PC.better` good, warm for over, neutral), a small up / down arrow instead of a „több / kevesebb”
   sentence.
3. **Buttons:** secondary actions become `PCRoundButton` icons — `checkmark` (OK / done / save / „Rendben”),
   `pencil` (fill in / edit), `plus` (add), `arrow.right` (open), `play.fill` (start), `arrow.left.arrow.right`
   (swap), `arrow.uturn.backward` (make up a missed one). The page's one primary action may keep a single short word
   next to its icon.
4. **Nothing is lost for VoiceOver:** every removed text moves to the `accessibilityLabel` / `Value` / `Hint` of the
   element that now carries the meaning; every icon-only button has an `accessibilityLabel`.
5. **Keep:** data values and units, names the user cannot infer (a session's name, a meal), Atlas's own texts (they
   are content), group heads only where a page has three or more groups, empty / error / offline messages (one line).
6. No control, route, sheet, state or data field is removed; nothing is invented.

## What changed

New artwork for it (round s4, 0.036 USD of the 1 USD allowance): `pc-ico-heart` (health) and `pc-ico-flame` (energy),
in a more grown-up glaze than the reference (`assets/MANIFEST.md`). Existing objects double as icons: the bowl (Étel),
the kettlebell (Edzés), the moon (sleep), the scale (weight).

**Ma**
- Score tiles: „jó formában" and „Mai cél 20–40 %" gone — the dial's colour and its drawn band carry them; Alvás keeps
  the night's length (data). The spoken label keeps every caption.
- Atlas note: „Beszéljük meg ›" → a round chat icon (spoken: „Beszéljük meg"); the stamp is the clock only.
- „A mai napod" head gone. Étel tile: the bowl instead of glyph + „Étel", the score as a mini dial instead of
  „74 pont", a flame before the kcal. Mozgás tile: the kettlebell instead of „Mozgás", „4 gyakorlat · kb. 60 perc" →
  list / timer icons with the numbers, „Indítás →" → a play disc, „Kész" → a green check, „3 240 lépés" → walker icon +
  number. Egészség tile: the heart instead of the title, both sentences gone — the 9/9 ring says it and turns warm when
  something is off; the gap states keep one line.
- Heti tanulás: the headline that restated the number is gone; „Megnézem / Rendben" → arrow and checkmark buttons.

**Étel** — verdict word under the dial gone; „Legtöbbet ad / von le" → two chips (green ↑ / warm ↓ + factor);
„Még hátra mára" → „hátra" + two bars with the remaining amount (flame for energy); Minőség / Vércukorhatás keep label +
ticks only; sublines of the search door and the group heads gone; „Részletek" → arrow button; „Elvetem" → xmark.

**Napló** — eyebrow and „most nyitva" line gone (the highlighted ring says it); „0 / 4 kész" → „0 / 4"; „kimaradt" /
„most" gone (dashed / highlighted ring); „Pótlom" → ↺ button under each ring; primary = pencil + the moment's name;
„Új bejelentkezés" → plus; empty Atlas notes hidden; the past-day hint moved to VoiceOver; „Mentés" → filled
checkmark, „Kész" → keyboard-down icon, „+2 dl" → plus (also in the journal sheet: „Mentem" → checkmark).

**Edzés** — date eyebrow, „Mai edzés" and „Fut" pills gone; the muscle line only names muscles not in the title;
stats → clock / timer / list icons; „Másik nap", „Aznapi mozgás", „Mégis a mai napot" → round icons; „3. hét / 8" pill
gone (the lit bar says it); „Optimális" pill and band caption gone on the load tiles (the dial band says it); week-plan
rows keep only the sport text; „Részletek / Rögzítés" → arrow / plus.

**Test** — readings labelled with one word + an icon (moon, scale, heart, %, waveform), in / out of band by colour
and a dot, the trend by an arrow; Egészségfigyelő: heart + nine dots + the ring, sentences gone; Alvás / Súly:
„Részletek / Rögzítés / Mérés" → arrow / plus; status pills → tinted glyphs; „Most nem" → xmark; the empty
Testadatok paragraph → one line.

Kept on purpose: Atlas's own texts, group heads where a page has three or more groups, data values and units, the one
labelled primary action per page, error / offline / empty lines (shortened). Detail pages are unchanged.

## Round 2 (owner, 2026-12-14)

> „heti tanulás, atlas üzenet reggel, még mindig sok a szöveg. szokások, őszifogyás rutin, szakértk ezeket is
> cináljuk meg appnak megfelelő stílusban. test adatok kártyákon így is sok a szöveg a súly és testadatok oldalon.”

| Where | What changed |
|---|---|
| Ma · Heti tanulás | Eyebrow → lightbulb seat; week dots without letters; the suspicious-day sentence → a chip with a question glyph + the day name |
| Ma · A heted | Eyebrow and sentences → clock / question-bubble + minutes, flame + streak, round arrow / play disc |
| Ma · Atlas note | Headline + the first sentence that says something (a bare greeting is skipped), two lines at most; the whole brief is spoken and waits behind the chat door |
| Ma · Szokások | New porcelain face (`PMaLegacyCards.swift`): dial per chain, flame + streak, 7 beads, the next step in a well with a check / plus button |
| Ma · Rutin (Őszi fogyás) | Porcelain face: week pill + road, weight well with spark + flag target, three icon + number figures |
| Ma · Szakértők | Porcelain face: kind glyph + the quote, record as beads + n/N, answers as round icon buttons (words in the labels) |
| Test · cards | Alvás dial; Súly hero + arrow + rate + one flag line; Testadatok flame + base + learned/formula seal |
| Súly page | Hero number, arrow rate, flag target + kilos left on a bar; last weigh-in, body composition as icon + number; 5 recent weigh-ins |
| Testadatok page | New porcelain face (`PTestadatokPage.swift`, only the page; wizard and week view keep the old face): base build bar, goal bar, learned base spark, icon rows |

Removed text stays in the VoiceOver labels. Dropped on the way: the Szakértők council orbs (fallback graphic) and the
dashed projection on the Rutin weight line; the Testadatok page ignores the `-tdScroll` / `-tdSheet` DEBUG hooks.

## Round 3 (owner, 2026-12-17)

> „Indent a menüben … Menüben minden menüpont más szín -> öröklődik a szín az oldal hátterére … nagyon tetszik a
> kártyáknak a 3d stílusa és ez a pasztell színek használata … a Sportok az ne így legyen sorolva, hanem egy carousel
> kártya … inkább ikonográfiával meséljünk … az Atlas tegnapodról és az Atlas jó reggel egy kártyára mehetne.”

Taken over in spirit from the two sister experiments (Zen: sunken tab, colour per page, pastel relief; Himalaya: the
Edzés deck, one-word Atlas card), built on this branch's own kit; no file of theirs was changed or copied in.

| Where | What changed |
|---|---|
| Bottom bar | The chosen tab sinks into the bar (a tinted well that slides); each tab has its own hue: Ma mint, Étel honey, Napló sky, Edzés peach, Test lavender |
| Page ground | `PCSkin`: the ground, the soft washes, the header shelf and the wells inherit the tab's hue |
| Cards | Two-sided relief (light upper left, shade lower right) and a pastel `tint` per meaning; raised opens, pressed only shows |
| Ma · Atlas | One card, two halves: **Ma** (sun) opens the whole morning message with the chat door, **Tegnap** (sunset) opens the review as the same porcelain sheet (marks, text, chat door); no review = the morning half takes the whole card |
| Ma · Heti tanulás | Signed change + arrow, seven day slices, the check; everything else is spoken |
| Ma · the rest | Score tiles tinted by their dial; no captions on scores, doors, timeline, Rutin, Szokások, Szakértők |
| Edzés · the day | A swipe deck of two equal cards: the training (name, start, calendar) and only that day's sport (name, one check); one card alone has no deck; no training = the sport card is the day |
| Edzés · the rest | Free doors are object + word; week plan marks sport with an icon; the weekly sport list stays in A heted |
| Étel, Napló, Test | Pastel tiles, icons with one number; sub-lines moved into the spoken labels; Napló averages are a 2×2 grid that opens the four moments |

Every removed line is in the VoiceOver label of its control, or on the page behind the tap.

Stills: `screens/dieta3-*` (light + dark, sub-pages, and `xl*` at an accessibility text size).

**Build note (2026-12-17):** Xcode 27.3 arrived without its Metal toolchain, so round 3 was first built with
`EXCLUDED_SOURCE_FILE_NAMES=Orb.metal` and the library of the previous build copied back. The toolchain (27C47, 839 MB)
was installed the same day with `xcodebuild -downloadComponent MetalToolchain`; the normal simulator build and an
unsigned device build both succeed, no workaround needed. An Xcode update can drop it again: run the same command.

## Round 4 — the header (owner, 2026-12-17)

The owner preferred the Kavics (Zen) header and its finer `ATLAS`. Ported into `PCHeader` / `PCWordmark` /
`PCWeekStrip`, so all five pages share it:

- wordmark in Manrope light, 15 pt, widely tracked; the Porcelán pearl stays as the mark; outlined gear,
- on another day the calendar button carries the short date, next to it „Ma"; when the row is too narrow (large text,
  a page's own control) the date leaves the button and VoiceOver still says it,
- the week strip lost its rail: the chosen day is a filled disc in the page's hue, today a thin ring, marks are small
  dots, Étel's score is a ring round the number,
- days to come are dimmed and closed (a tap there used to fall back to today); Edzés keeps them open,
- VoiceOver gained „Előző hét" / „Következő hét" on the strip,
- Ma's Atlas card writes the shown day's date instead of „Ma" on a past day.

Stills: `screens/fejlec4-*`. App tests: 1094 passed.

**Follow-up (owner, same day):** the pressed-in rail is back under the week, with the Kavics days on it (disc, ring,
dots), and the header returned to Porcelán's own type (`ATLAS` in Outfit semibold, rounded labels): the thin Manrope
did not fit this look. Still: `screens/fejlec5-ot-oldal.jpg`.

**Correction (owner, same day; this is the current state):** no rail under the week. Only the chosen day is pressed in,
in the page's hue, like the chosen page in the bottom menu (`PCPressed`; in light its glaze is mixed 15 % deeper,
because the ground already wears the hue). Today is a thin ring, Porcelán's own type stays. Still:
`screens/fejlec6-ot-oldal.jpg`.

## Round 5 — the owner's eleven points (2026-12-17)

- **Ma:** Terhelés · Regeneráció · Alvás are three equal tiles in one row; the Atlas card always follows them. The
  weekly cards say what they want: „Nézd át a múlt heted" / „Folytasd a múlt heted".
- **Bottom bar:** „Kérdezd Atlastól" stands in its own row above the tray (five pages and „+"). On scroll down the tray
  folds into the page's icon and the same field glides into the bottom row. Pages keep 184 pt free at the bottom.
- **Étel order:** energy (eaten / goal, left, burned, net) → macros in grams only → pending entries → Napi pontszám ·
  Minőség · Vércukorhatás → the rest. Each reading opens its own page: `PEtelScorePage`, and in `PEtelWhyPages.swift`
  `PEtelQualityPage` (what gave it, where points were left) and `PEtelGlucosePage` (the day, every meal, what it cost).
  Both follow `KajaContributorEngine`: quality = earned plus points of 100, score = quality − minus points, glucose =
  number of meals estimated „high". No „2 / 10" at Étel-célok.
- **Minőségi tényezők:** the seven with the most points, then „Mind a N" → `PEtelFactorsPage` in four groups. A factor opened
  from a page behind Étel is pushed on that page (`subFactor` in `KajaRoot`), so back returns there.
- **Napló:** no count and no object; the catch-up arrow and „Check-in délben" share a row. With several missed moments
  the arrow asks which; on a past day it is a wide „Pótlás" button. The count stays for VoiceOver.
- **Edzés:** Kardió and Izom on one card (Kardió in its own pink), no sport card and no carousel; Izmok terhelése
  without the figure and the colour key (VoiceOver still says gym and sport).
- The sample data's points of today now add up to today's score (76 − 2 = 74).
- Review switch: `-previewEtelSub score|quality|glucose|factors|goals`.

Known: the single factor page and the meal page are still the shipping look. Stills: `screens/kor5-*`.

## Round 6 — Napló order and the bar's motion (owner, 2026-12-17)

- **Napló:** no Atlas message. Order: check-ins → writing → averages → „A heted" → manual rows → automatic rows. A past
  day's written review therefore has no place on Napló any more; Ma shows yesterday's.
- **Averages:** `PNaploAverageCarousel`, one pastel card per answer, always open: icon, name, average, trend and the
  four moments. Large text stacks the cards. The sample check-ins now carry mood, stress and body too.
- **Bottom bar:** the move was there but ran in about 0.2 s with the Atlas row sliding over the icons. Now one number
  (`PCNavBarBody.p`, `PCMotion.fold`, 0.55 s) drives every piece in turn: icons fade, the tray closes, the row narrows
  and sinks in; opening runs back. It can turn mid-way. Reduce Motion cross-fades.
- **Words:** „Kérdezz Atlastól", also in the chat field (Porcelán only).

Stills: `screens/kor6-*` (the bar's frames from a recording).

### Smooth sliding (owner, 2026-12-17: „ahogy napot váltok nem smooth az átcsúszás")

Measured with `-pcSlide YES` (`PorcelanProbe`, frames drawn in the 0.7 s after the tap, 42 possible; debug build):
a day change with all five pages open drew 11–20 frames, now mostly 34–42. The causes, and the rules they leave:

1. **All five open pages moved together.** Each page has its own `PCChromeState`; the page in view moves at once, the
   hidden ones follow after 0.9 s, one by one, or right away when opened.
2. **A page-wide `.animation(value: day)`** morphs (and blurs) every changed text and icon on the processor. Never put one
   on a page: only the seat and the dials move, the content changes at once.
3. **Gradients filled into a shape** are repainted each frame the size changes. Use a clipped or masked gradient
   (`PCRaised`, `PCDial`).
4. The week's seat is one view that changes place, not two matched ones.
5. **A page opened for the first time** is built 0.3 s later, after the menu's dip has slid there.

Left: building a page for the first time still takes 0.1–0.2 s, Étel starts its day change about 0.1 s late. Not
measured on a phone.
