# Round 4 — less text, the graphic says it (2026-12-14)

## Owner, verbatim

> Tudod mire jöttem most rá? szerintem túl sok a bloating szöveg. nem kell: Elég jó reggel, mai cél 20-40 jelezzük
> valahogy máshogy grafikával, gauge valami, jó formában, 7ó12p. Atlas üzeneténél az üzenet ne legyen kiírva, csak
> valami cute kis grafika mintha egy notificaton 1lenen rajta. csak nem az, hanem valami message specific. nem lehet
> minden kártyán ugyanolya kis notification icon, ha attentiont igényel, mert bloated lesz úgyhogy kreatívan kell
> témától függő kis jelzéssel / ikonnal.
>
> alatta tegnap kártyán nem kell a Jó nap volt.
>
> alatta a heti tanulás - dátum - az alapod 30-kcal csükkent és alatta nyilas felirat sem kell. ezt az egészet egy
> összefoglaló ikon vagy grafikával kéne kitenni a kártyára. mi ebből a négyesből a lényeg? dátum nem kell, tudom vagy
> megnézem. Heti Tanulás szöveg oké, de nem értem mire gondol. […] Milyen volt a múlt heted? valami ilyesmi, de ez nem
> jó erről előbb eszéljünk mi passzolna szerinted.
>
> Kártyára a Mai Napod "Ma" a kártyán legyen ikonnem kell az Étel szó, 74 pont mehet centrakizéltabban balra mellette
> egy sorban a kcal de gauge legyen sima kiírás helyzett és benne legyen a szöveg. fehérje ch és fat helytt ikon és
> minden legyn sorban kérlek, most 9össze vissza vannak az ikonok egymásho képest.
>
> Mozgás elég az edzés neve, lépés külön elem, most csak betűvel van, itt is kreatívan nézzük meg és nem kell a 4
> gyakorlat meg az indítás gomb, ha rákattintasz az kérdezze meg hogy indítod az edzést?
>
> érted a logikát amit kérek? menjünk végig minden oldalon.

## The rules (apply on every page)

1. **One card = one thought**, said by a graphic. Text only where the card is not understandable without it.
2. **Descriptive sentences go** ("jó formában", "Jó nap volt", "Minden a megszokott tartományban", "Az esti
   bejelentkezés most nyitva", "Normál tartomány", "tegnap éjjel", "Az utolsó 14 éjszaka"…). The graphic's position
   and colour say it. Keep the sentence in the VoiceOver label.
3. **A number lives inside a graphic**: `TSGauge` (open ring, number inside, target band as a lighter arc) instead of
   "Mai cél 20–40 %" / "Optimális sáv: 1380–2243"-style captions; `TSIconValue` rows; tracks; soft bars.
4. **Side data leaves the card**: dates, exercise counts, minutes, old → new values, range labels (−1500 / 0 /
   +1500), sub-captions. They are on the detail page (or in the VoiceOver label).
5. **Buttons leave the card where a tap can do the job**: the card asks or leads (a tap on the workout asks
   "Elindítod az edzést?" with Indítom / Megnézem / Mégse). A main input (the journal text field) stays. A function
   is never lost: if a button had no other way in, it stays (smaller: icon button / chip) or moves into the tap.
6. **Words → icons**, lined up on one grid (`TSIconValue` keeps a fixed icon column): Étel → fork.knife, fehérje /
   szénhidrát / zsír → `TSMacro` (fish / carrot / drop), lépés → shoeprints.fill, kezdés → clock, hossz → timer,
   gyakorlat → list.bullet. Every icon has a VoiceOver label with the word.
7. **Attention marks are topic-specific** (`TSMark` / `.tsMark(symbol)`): only when something needs attention, and
   the symbol is the topic's own (moon for sleep, heart for pulse, flame for food, drop for water, figure for
   training, envelope-free: never one generic dot on every card).
8. Short section titles (small caps panel titles stay, but one or two words: "Bejelentkezések", not "A nap négy
   bejelentkezése").

## Kit (ios/BoopKit/Sources/BoopDesign/Tengerszem/)

- `TSGlyphs.swift`: `TSGauge(value:range:band:tint:size:figure:unit:symbol:)` and the `@ViewBuilder center:` form;
  `TSMark(symbol, tint:)` + `.tsMark(_:tint:size:)`; `TSIconValue(symbol, value, unit:tint:progress:label:)`;
  `TSMacro` (symbol, tint, title).
- `TSGlass.swift`: `TSDoor` gained `trailing: AnyView?` (a small gauge before the chevron) and `mark:` (topic mark on
  its picture).

## What changed (built 2026-12-14, screens in [`showcase-r4/`](showcase-r4/))

**Heti tanulás name** — owner's pick from three options: **„Mennyit égetsz valójában?”**, with a small gauge showing
the signed weekly change (−30) and a flame. (Rejected: „Hangoljunk rád”, „Teljes volt a heted?”.)

| Page | Gone from the card | Now a graphic / moved |
|---|---|---|
| Ma | greeting, „jó formában”, „Mai cél 20–40 %”, „7 ó 12 p”, the message text, „Elkészült ma 06:40”, „Jó nap volt”, the Heti date / headline / old→new line, „Étel” word, „0 / 2 400 kcal”, F/Sz/Zs words, „4 gyakorlat · kb. 60 perc”, „Indítás”, both Egészség sentences, the chain-streak sentence, the Rutin kcal line, the expert's quote | three gauges (Terhelés with its target band), message card = painted sun + one topic mark per message topic (moon / heart / sun), tap opens the message sheet with „Beszéljük meg”; kcal gauge + macro icons on one grid; steps gauge; tap on the workout asks „Elindítod az edzést?” (Indítom starts it on the Edzés page, Megnézem opens it); 9/9 gauge with a pulse mark when off; doors with small gauges |
| Étel | the two headline sentences, „jó nap”, −1500/0/+1500, „égetett”/„evett” words, „Étkezés rögzítése” text button, macro letters, „cél N g”, quality words, factor notes | up/down chips, icon values, round „+” in the panel corner, macro icons, quality gauges |
| Napló | „A nap négy bejelentkezése”, „0 / 4 kész”, „kimaradt”/„most”, the state sentence, „Most kitöltöm”, the Pótlom chips, „Másik napra” text, empty-state sentence, averages caption | „Bejelentkezések” + 0/4 gauge; the steps themselves are the buttons (open step → fill in, missed step → catch up; breathing ring on the open one); calendar icon; reeds alone; average gauge |
| Edzés | „Mai edzés” label, muscle subtitle, KEZDÉS/HOSSZ/GYAKORLAT labels, the big „Indítás”, „Optimális”/„Alacsony”, „Optimális sáv: …”, panel subtitles | chip „3. hét · 1. nap”, play + card tap ask „Elindítod az edzést?”, icon row, load gauges with the band and a topic mark when out of band, „Másik nap” chip |
| Test | „Minden a megszokott tartományban”, „9 mért érték…”, „9/9 normál”, „tegnap éjjel”, „Normál tartomány 78 pont”, „Az utolsó 14 éjszaka”, „szokásos: …”, weight captions and range labels, the „Hosszú távon” explanation panel | 9/9 gauge (flagged kinds as their own marks), moon → sun times, 78 gauge, the usual band behind the bars, icon rows |

Every removed sentence is still spoken by VoiceOver; every removed button's function lives in a tap, a sheet or a
small icon button. Not checked: tapping through every new tap target in the simulator, the largest type sizes,
VoiceOver itself, the phone.

## Round 5 — no obvious titles, no arrows (2026-12-14)

Owner, verbatim:

> Mai Állapot sem kell a felirat, Atlas üzenete helyett egy félig a képről felfelő kilóg üzenet ikon az eddig arthoz
> megfelelően. Atlas a Tegnapról sem kell, annak a helyén legyen a TEGNAP. Mennyit égetsz valójában mellé nyilacsak
> nem kell. ezek a nyilak sehol nem kellenek. 17:30 nem kell edzéshez. Szokásoknál nem kell kiírni, hogy szokások,
> abból amit mutat tudom kell hogy az a Szokások. úgyhogy fókuszban inkábba szokásnak kéne lennie és a Most Jön nem
> kell. de a szokás maga ne subtitle legyen, az a lényeg. reggel és este lánchoz egy egy nap és hold hogy értsük mit
> mutat. Őszi fogyás progress bar legyen annyi szelet, ahány hét és a flirat alatt. és ne az Őszi fogyást írjuk ki
> hanem azt, hogy Rutin. ez a Rutin feature, ugye? Táplálkozó nem jó, nem értem mit akar ez a menü. Idővonalat sem
> kell kiírni, látod mi az. ezzel a logikával nézzük az összes többi paget. célok felirat, makrók felirat, Nettó
> Energia fölösleges ezeket kiírni baromi egyértelmű, hogy mi az a kcal vagy makrók vagy célok, ezeket nem kell
> magyarázni

Added rules:

9. **No obvious titles.** A panel/section title goes when its content already says what it is (Mai állapot,
   Idővonal, Nettó energia, Makrók, Célok, Szokások, Bejegyzések…). Keep only (a) a collapsed fold's title — it is the
   only thing visible — and (b) a title that carries information the content lacks; then prefer a tiny chip (e.g. a
   time scope "hét") over a heading.
10. **No arrows.** No chevrons (›), no "→" round buttons, no "Részletek ›" arrows anywhere — the whole card is the
    tap target (VoiceOver hint says where it goes). Only arrows that carry meaning stay (a trend up/down).
11. **No repeated side labels** (the workout's "17:30" on Ma, "Most jön:", the expert's name as a title).

Kit: arrows removed from `TSDoor`, `TSPanel`'s action, the kit row, `TSPhotoCard` (its round button is now opt-in:
`symbol: nil` default); new `TSSegments(total:done:)` (one segment per week).

### Round 5b (same day)

Owner, verbatim:

> azt, hogy Energia ne írjuk ki, azt hogy Érd el és Ne Lépd túl grafikával mutassuk ne írjuk ki. zöld felé haladjunk
> ahol el kell érni pl és piros felé, ahol nem szabad elérni ezt vizuálisan tudjuk jelezni. eszerint a Test részt is
> gondold újra kérlek, sportnak amúgy ugyanolyan kártyát kéne kapnia mint ahogy az edzést indítjuk csak indítani a
> sport logolást és lehetne carousel, két szép kártya. a súly kiírás nagyon béna így. kcal és a fogyás tempó is mehet
> egy sorba, fogyást ne írjuk ki, jelezzük, hogy a 82kg az fogyás és pozitív vizuálisan - ez mindenkinek cél aki fogyni
> akar, aki hízni akar, annak viszont ugye rossz bulkingra szóval erre figyeljünk.

12. **Reach = toward green, limit = toward red** (`TSGoalBar(progress:kind:)`, `TSGoalBar.tint`): no „Érd el” /
    „Ne lépd túl” / „Energia” labels.
13. **Direction-aware colour**: "good" follows the user's own goal direction (losing weight is green for a cutting
    goal, bad for a bulking goal) — read it from the data (target vs current), never a fixed direction.

Also: [`10-prompt-kevesebb-szoveg.md`](10-prompt-kevesebb-szoveg.md) — the reusable prompt for other sessions.

### Round 5c (same day)

Owner, verbatim:

> a Checkint azért valahogy jelezni kéne, most ott sok mindent vettünk ki nagyon. a mi történt ma? résznél a mentés
> alatt mi az a kép, meg az a random calendar? ezeket egységesítsük már három ikonra kérlek egy sorban.

14. **Don't over-cut**: the check-in panel got back a one-word name with a small icon ("Check-in") and a tiny state
    mark under the steps ("most" pill on the open one, "pótold" on a missed one that can be caught up).
15. **One icon family for actions**: the journal's save / write longer / another day are three equal round glass
    icon buttons in one row (checkmark, square.and.pencil, calendar); the empty-state picture left today's writer.

## What round 5 changed (screens in [`showcase-r5/`](showcase-r5/))

- **Ma**: no "Mai állapot" title; the message card is the painted sun with a message bubble sticking out of its top
  edge plus the topic marks (no title, no arrow); "Tegnap" photo card with only its name; no "17:30" on the workout;
  Szokások = the next habit as the title with sun / moon chain gauges, no "Most jön"; Rutin = "Rutin" + one segment
  per week; Szakértők = what it asks (the observation) with ✓ / ✕ right on the card for yes/no questions; no
  "Idővonal" / "A mai napod" titles; no chevrons anywhere.
- **Étel**: no "Nettó energia", "Mai étkezések", "Makrók", "Célok", "Minőség", "Tovább" titles; goals without
  "Energia" / "Érd el" / "Ne lépd túl" — reach goals fill toward green and end in a flag, limits toward red and end in
  a cap line (energy goals count as reach — that is what the data's group says); folds open with + / −.
- **Napló**: "Check-in" named again (see 5c); no "Bejegyzések" / "Átlag" titles; three action icons; folds + / −.
- **Edzés**: workout + sport as two photo cards in a swipeable row with dots (the sport card logs the next planned
  sport; a logged one shows done and opens it); no section titles ("hét" chip over the load gauges); no arrows;
  planned sport rows without "tervezett".
- **Test**: no panel titles; one weight card — kg big, the goal as a flag on a track from the start weight, the walked
  stretch and the pace coloured by the user's own goal direction (cutting: down is green; bulking: down is red; no
  goal: neutral); daily base kcal and pace in one row; sleep / trends coloured good = sage, worse = rose; no "→"
  between bedtime and wake; "Részletek" buttons gone (the card opens the details).
