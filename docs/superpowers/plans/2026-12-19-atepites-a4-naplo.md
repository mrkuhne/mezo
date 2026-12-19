# Átépítés A4 — Napló főoldal (sync) · `mezo-r36n9.421.8`

> `/atepites` Alap 4. The Napló main page in Atlas · Porcelán (`PNaploPage`, `PNaploParts`) was cut from the code of
> 2026-12-13 and came to main with A1 behind the „Új kinézet" switch. This run checks it against today's Napló page
> (`ios/Boop/Naplo/`) and builds what is missing, in the canon. Switch off stays today's app exactly.

## Result of the sync: nothing is missing

**What changed on the old page since 2026-12-13** (`git log --since=2026-12-13 -- ios/Boop/Naplo/`): two lines, the
bell (`917afab66`, `mezo-r36n9.460`) and the credit counter with its door to Keretem (`97e41aa9b`, `mezo-r36n9.458`).
The rest are the A1 merge and the picture rounds (icons and character, gated on the switch). Both header doors reach
the Porcelán page through A2's shared header (`pcBell` / `pcCredit`, set by the shell for Ma and Napló; `kanon.md` §10
„Header doors"); no page change is needed. The shared code the page uses (journal capture, day marks, check-in and
evening covers, the quick sheets, `AHetedStore`) is the same object for both faces.

So this run builds **no new block**. It proves parity, writes the books, and ships the row as `kész`.

## Entries (with the switch on, all land on `PNaploPage`)

| Entry | Where | Seen |
|---|---|---|
| The Napló tab | `PorcelanShell.tabPage(.naplo)` | still `n1` |
| A chat card pointing to „naplo" | `PorcelanShell.openScreen("naplo")` → `open(.tab(.naplo))` | code (same line as the old shell's) |
| „A heted" preview door | `-previewAHeted naplo` | still `h1` |

## Parity list (33 rows, all *megvan*)

**Header** — 1 wordmark, on another day the short date and „Ma" back to today · 2 calendar in sky, the chosen day
pressed in, dots on every day of the last 90 that hold a check-in, evening close or journal line (`NaploPage.entryMarks`,
shared) · 3 credit counter → Keretem (A2's header; the same shell door as on Ma) · 4 bell → its sheet · 5 settings.

**The four moments** — 6 each moment's state (done · now · still to come with its time · missed, dashed), spoken with
time and energy · 7 a done moment opens its answers (pending mark, answers, his sentence, what the watch said) ·
8 the open moment's „Check-in …" · 9 today with the open moment done: a new check-in („+") · 10 catch-up: one missed
moment at once, several through a menu → the check-in or the evening cover for that day.

**Writing** — 11 today a field with save (and the keyboard bar's save / hide) · 12 „Másik napra" → the journal sheet
(Most · Tegnap · Másik nap, save, the toast) · 13 a past day: „Nincs napló-sor." and „Hozzáírás" · 14 the day's lines
with time and the not-yet-sent mark · 15 the save error line.

**Averages** — 16 one card per answer (day average, the arrow against the week, the four moments' dials), hidden on a
day without check-ins (as on the old page).

**„A heted"** — 17 the door with its range, progress dial and line → the weekly page.

**Manual rows** — 18 Víz with its goal and „+" two decilitres, „most nem elérhető" without food data · 19 Koffein and
20 Alkohol with − / +, writable from seven days back to today, read-only before · 21 Kiegészítők (today only) → its
sheet · 22 Sport → the sport sheet · 23 the save error line.

**Automatic rows** — 24 Edzés (minutes or „tervezett") → the Edzés page · 25 Lépés with its dial · 26 Kardió ·
27 Stressz with the direction arrow (the words „magasabb / alacsonyabb a szokottnál" in the spoken label) · 28
Kaja-pontszám with its dial, „még zárva", „nincs pontszám".

**States and data** — 29 loading bones („Töltöm a naplódat") with the weekly door · 30 refresh on return to the app ·
31 a new meal reloads the water and the score · 32 a past day drops the previous day's numbers at once · 33 the shared
day: another page's pick moves Napló too.

**Removed on purpose, stays removed** (owner rounds, `05-szoveg-dieta.md`): the week strip (#267, the calendar picks
the day) · the count „2 / 4 kész" and the object (round 5) · Atlas's text about a past day (round 6: „no Atlas message
on Napló"; Ma shows yesterday's review, older days' reviews are not shown with the switch on) · the section titles
„Kézi rögzítés", „Mai bejegyzések", „Automatikus" and the „Koppints…" hint (text diet; the hint is the moment's spoken
hint) · the stress words on screen (text diet: the arrow says it, the words are in the spoken label).

## The calendar's dots (the Étel limit, #269)

Napló does **not** have the Étel limit. Its dots come from the phone's own diary for the last 90 days, computed when
the calendar opens, so a month paged back shows its dots too. The limit Napló does have is the old page's as well: the
server refresh fills the last 14 days; older days show a dot only if the phone already holds them.

## Az én döntéseim

- Hue sky, the scene stays the prototype's („iras", the figure writing in the journal well), the four moments' tile
  is the lead. No new picture, no new pattern, no change of the approved page.
- The several-missed menu keeps the system menu's own small symbols (a system menu cannot show the clay icons).

## *Kész, ha…*

- [ ] Parity: 33 / 33 megvan (stills `n1`–`h1`, the shared code above).
- [ ] Switch off unchanged: no Swift file changed; app tests green; one still of the old page (`o1`).
- [ ] Entries: tab, chat card, weekly preview door land on `PNaploPage`.
- [ ] Looks: light / dark, the largest text size, the smallest iPhone, loading, a past day, Reduce Motion.
- [ ] VoiceOver: every control labelled (checked in code: all icon buttons carry a label, the figure is hidden).
- [ ] Canon: sky, one scene, `PCSymbol` for every symbol the set knows; `kanon.md`, `kepek.md`, `IZLES.md`.
- [ ] Speed: a day change mostly 34–42 of 42 frames (`-pcSlide YES`).
- [ ] Gates: `xcodebuild test` BoopKit + app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` A4 kész, `docs/features/boop-ios.md`, roadmap row + milestone, `14-decisions.md`.
- [ ] Shipped: merged to main, installed on the phone (or named as the one thing left if the phone is not seen),
      walked through with the switch on and off.

## Amire most adsz engedélyt

- Beolvasztás a fő ágba (`--no-ff`) és telepítés a telefonodra (kizárólagos; ha a telefon nem látszik, ez marad az
  egyetlen hátralévő lépés).
- Képköltség: **0 dollár** (nincs új kép).
- Más jegy fájljához nem nyúlok: a közös fejléc és keret az A2-é volt, a Test oldal az A6-é.

## Eltérések a tervtől (after the owner's „Mehet", 2026-12-19)

The fresh-context review (most capable model) found no lost function and six small differences. Three were fixed in
`PNaplo*` (the run's own files), three stay as the owner's text diet decided:

- **Fixed:** the journal sheet has its close button again (`xmark`, „Bezárás", as the old sheet's frame had); the Edzés
  row's value is dimmed when no workout is done (as on the old page); each average card tells VoiceOver its place
  („2. kártya a négyből", the old carousel's „2 / 4"). DEBUG `-naploJournal YES` opens the journal sheet for stills.
- **Kept (text diet):** the sheet's hint lines and the 7-day note (the date picker enforces the same range); today's
  empty „Ma még nincs napló-sor." (the empty field with „Mi történt?" says it); Stressz without a check-in shows „–"
  (the words stay in the spoken label). „Másik nap" tapped while „Tegnap" is chosen now opens the picker on yesterday
  (the old sheet ignored that tap); the saved day is the same.
