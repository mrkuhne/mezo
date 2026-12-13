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
