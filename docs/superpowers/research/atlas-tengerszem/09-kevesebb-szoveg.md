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
