# Átépítés A2 — Ma főoldal (sync) · `mezo-r36n9.421.4`

> Run of `/atepites` (skill `.claude/skills/atepites/`). Sync of the approved Porcelán Ma page
> (`ios/Boop/Porcelan/Ma/`) with today's Ma page (`ios/Boop/Ma/`). Parallel: A3 Étel, A5 Edzés. This run is the one
> writer of the shared header (`PCChrome.swift`) and shell (`PorcelanShell.swift`).

## What changed on main since the prototype's cut (2026-12-13), verified in code

| Gap | Feature | Where it showed | Fix in this run |
|---|---|---|---|
| The bell and its to-do sheet | `mezo-r36n9.460` | old head of Ma, Napló, Edzés, Test | `PCHeader` draws it on all five pages; the shell owns the sheet |
| The credit counter and its door to Keretem | `mezo-r36n9.458` | old head of Ma and Napló | `PCHeader` draws it where the shell hands it in (Ma, Napló); the shell owns the Keretem sheet |
| Monday's weekly prediction with „Hasznos / Nem hasznos" | `mezo-r36n9.457` | Szakértők card on Ma | `PSzWeeklyBlock` on the Porcelán Szakértők card, same feedback call |
| Chat cards „Indítom" / own workout | `mezo-r36n9.449` | old shell's chat router | the Porcelán shell's router gains `edzes_indit:<id>` and `sajat_edzes` |

Nothing else of the Ma page changed since the cut (git log over `Ma/`, `Szakertok/`, `Szokasok/`, `Rutin/`, `AHeted/`,
`Napertekeles/`, `Testadatok/`): the remaining blocks come from the shared stores and are today's.

## How the other pages get the bell and the counter

The shell sets two environment values on each page's navigation stack: `pcBell` (all five) and `pcCredit` (Ma and
Napló). `PCHeader` reads them, so **no page file changes**: Étel, Napló, Edzés and Test show them as soon as this
merges. A page that should show the counter later is one line in the shell (`t == .ma || t == .naplo`).

## Parity (26 of 26 megvan)

Header: calendar · day back to today · credit → Keretem · bell → to-do sheet · settings. Readings: three dials, each
opens its page, read-only on a past day. Sections in the shipping rule (`maSections`): Rutin card (page or wizard) ·
problem line with Újra · Atlas's message → sheet → chat · yesterday's review → sheet → chat · Szakértők (page, today's
sheet, tick yes/no, check-in, experiment beads, record, „+N", per-kind actions, **weekly lead + feedback + „+N heti
jóslat"**) · Szokások (room, wizard, log, unfinished chain, router deep link) · A heted / Heti tanulás (+ dismiss) ·
Rutin scene → page · the day's doors (Étel points → Étel, Mozgás → Edzés, Egészség → Test) · timeline · empty state
with connect / sync · loading skeleton · past-day load and failure · scene-phase and meal-draft refresh.

## Az én döntéseim

- Header order: wordmark · („Ma") · calendar · page control · credit · bell · settings (the old head's credit · bell ·
  account order). On the smallest width a third fallback row shrinks the wordmark.
- The bell's count sits in a small capsule in the page's hue (not red: red is only a bad mark in the canon).
- Weekly block: last week first (verdict as a small green / quiet mark, the sentence, the „Hasznos / Nem hasznos"
  chips), this week as the big number in a pressed-in well; the other weekly predictions as a worded link, so it never
  reads like today's „+N" chip.
- The bell sheet and Keretem open in the old look until their own runs (map rows 1 and 7).
- The A heted card's title may wrap instead of being cut at the largest text (found in the look round).
- Picture budget: **0 USD** (no new picture; the clay bell exists).

## Kész, ha…

- [ ] Parity: the 26 rows above megvan (stills, tests).
- [ ] Switch off: the old Ma page and the old shell unchanged; app suite green.
- [ ] Entries: tab, chat card „ma", the bell's „naplo / a_heted / menu / suly / lista", the Szokások deep link land.
- [ ] Looks: light, dark, largest text, the smallest iPhone, a past day (header with „Ma" + date + counter + bell),
      empty / loading / offline; Reduce Motion.
- [ ] VoiceOver: bell „Értesítések, N teendő", counter „Kredit: 41,2, megnyitja a Keretemet", weekly threshold spoken.
- [ ] Canon: one hero, symbols through `PCSymbol`, checked against `kanon.md`, `kepek.md`, `IZLES.md`.
- [ ] Speed: `-pcSlide YES` mostly 34–42 of 42 frames on Ma.
- [ ] Gates: BoopKit and app `xcodebuild test`; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` A2 kész, `kanon.md` §10 (header doors), `boop-ios.md`, roadmap + milestone, decision row.
- [ ] Shipped: merged to main, installed on the phone, walked through with the switch on and off.

## Amire most adsz engedélyt

- Beolvasztás a fő változatba (merge to main) and push.
- Telepítés a telefonodra (`ios/scripts/install-on-phone.sh`; exclusive, I say so before it runs; the phone must be
  unlocked and plugged in).
- Képköltség: 0 dollár.
- Nincs más munkához tartozó fájl: the header and shell are this run's; Napló, Étel, Edzés and Test pick the bell up
  without their files being touched.
