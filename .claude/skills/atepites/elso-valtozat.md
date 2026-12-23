# Első változat — what the first cut must already get right

> Owner, 2026-12-21 (#292, `mezo-r36n9.421.39`): „vannak visszatérő elemek, amiket rendszeresen megcsinál magától a
> claude fejlesztés és nekem nem tetszenek … fölös infok, rendezetlenség, szerkezetlenség, nem beszédes UX elemek,
> nincs jó ikon". Collected from his roughly 40 correction requests in 11 rebuild sessions (2026-12-18 → 12-21).
> **Read this before you design the first cut. Tick §3 before you show him anything.** Owner-facing summary:
> `docs/IZLES.md` §Az első változat tíz visszatérő hibája. Quotes carry no personal values; keep it that way.

## 1. Why the first cuts failed

The runs carried every row of the old page onto the new page and only changed the skin. He does not want the old page
in new clothes. He wants the page **designed**: what he comes to it for is in front, calm and readable; everything
else is one tap away. Parity means every function stays **reachable**, not that everything is on the first screen
(`SKILL.md` §0).

## 2. The sorting table (mandatory, shown with the first cut)

Give every row of the parity list one place, and show him the result with the first cut, in Hungarian:

| Place | Meaning | Rule |
|---|---|---|
| **Elöl** | On the page's first one or two screens | Only what he opens this page for, and what asks for his attention today |
| **Ajtó mögött** | On the detail page of its card, or behind an icon button (`i`, history, calendar) | The default for history, full lists, explanations, breakdowns, settings of the thing |
| **Elhagynám** | You propose to drop it | Only shown data or text: a duplicate, filler, a number nobody acts on. Never a control, an input, a route or a state. He decides at the look OK |

The message with the first cut gives the three counts, names what is in front and why it earns the place, lists
every *Elhagynám* row with one reason each, and names anything that moved to another page. It also says that the
checks of §3 were ticked, and which one could not be met and why. The first cut is built as proposed. A row he wants
back goes back.

**Two ways to fail the sorting.** *Too much:* in front is the lead part plus at most five groups (`kanon.md` §2.7);
more is a miss, whatever the reasons. *Too little:* every card in front still tells the state of its thing by itself,
with one value or one graphic and one plain line („nem kapok róla elég infot", Rutin; „most sokkal kevesebb van
rajta", Súly). Emptying the page is not curating.

**VoiceOver.** A text that moved or was replaced by an icon or a graphic keeps its meaning in the label of the element
that now carries it (`kanon.md` §5.4). A row he drops is dropped for VoiceOver too.

## 3. The ten checks

Tick each against every screen of the first cut. A miss is fixed before he sees it, not after.

1. **Only what matters is in front.** No old value struck through, no difference, no confidence or „±" number, no
   time stamp, no count, unless that number is what the page is about (the change on Heti tanulás, the trend on
   Súly). „nagyon sok a bloat info" (Súly) · „az hogy hánykor logoltam tökre
   nem fontos" (Étel) · „az áthúzott kalória nem kell" (Testadatok) · „jelentéktelen infok" (Rutin).
2. **Nothing twice.** One fact in one place. What a graphic shows is not also written. What has a shared control
   (the „+", the header calendar) gets no second button on the page. A verdict and a message that say the same are one
   card. „fölösleges, mert duplázva van az info" (Heti tanulás) · „minek írjuk ki? látom" · „rögzítés nem kell, ott a
   + gomb rá" · „mi a különbség a pályán vagy és az alatta lévő üzenet között?" (Súly).
3. **Not everything on one card or one page.** One lead part on top, then a few cards, each about one thing, each
   opening its own detail page where the rich content lives. „minden be van tömörítve egy kártyára" (Súly) ·
   „egybefolyik és jelentéktelennek tűnik … ömlesztve" (Rutin) · „túl sok minden keveredik egy helyre" (Szakértők).
4. **One thing leads; like things look alike.** One main message per page. Values of the same kind have the same
   size and face. One card shows its thing in one way, not as a number, a ring and a badge at once. „nem látom mire
   figyeljek, a trend indokolatlanul nagy" · „miért vannak eltérő betűk mindenhol?" (Súly) · „a felső rész nagyon
   kaotikus … nem kell külön méret" (Heti tanulás) · „három eltérő egység. nem jó így" (Rutin).
5. **No grey subtitle or label under a number.** Number, unit and meaning are one line („x hét a célodig"). An icon
   replaces a label. No section title the content gives away, no badge that only repeats the number or the sentence
   beside it (the pills of `kanon.md` §10 stay). „szürke subtitlek vannak így
   összevissza … nem kell subtitle" (Súly) · „a kcal ne subtitle legyen" (Étel) · „a legutóbbi hét felirat nem kell …
   kcal alap nem kell, tegyünk kcal ikont" (Heti tanulás) · „nem kell a 4 egység címe" (Esti zárás).
6. **No filler and no machine wording.** One whole, plain sentence about what is happening and what it means for
   him. No signs in the sentence (>, ±, →), no praise, no restating. „ilyen bullshit szövegek nem kellenek" (Heti
   tanulás) · „magyartalan és adat heavy … ebből nem értem mi a jóslat?" (Szakértők).
7. **Sibling cards share one skeleton; reuse before you invent.** Same order (icon, sentence, state line), same
   alignment, one row with the icon as on the neighbouring cards. An element that exists (the Rutin progress strips,
   one per week with the past ones filled; the question deck; the stat cards) is used again, not redrawn another way. One colour per chart. „nincsen egységes
   struktúra" (Szakértők) · „legyen egy sorban az ikonnal mint a többi kártyán" (Testadatok) · „már van ilyen design.
   nem kell több" (Rutin) · „megint három különböző színt használunk" (Súly).
   Things he picks from (recipes, pantry foods) are one raised card each with their values on it, never bare rows on a
   shared tray, and no poorer than today's screen: „nagyon egybefolyik … nagyon le lett butítva … hiányzik hogy lássam
   kártyákon a … makrót és kcalt" (Étkezés rögzítése).
8. **Every card has a speaking icon; every graphic reads without a legend.** The icon comes from the clay set
   (`kepek.md`); if none fits, the first cut uses the nearest one as a stand-in and says so, and the plan asks for
   the new icon in its picture budget; a vague icon never ships. Usual
   actions are icon buttons (calendar, history, `i`), not word buttons. A chart must answer by itself what the line is
   and where the goal is. „kapjon saját ikont a makró" (Étel) · „beszédes ikonokra"
   (Rutin) · „kártyák saját ikonokkal" (Szakértők) · „nem értem most a csík az a cél vagy … mi a vége?" (Súly) · „a
   másik nap gomb béna, legyen egy kis naptár ikon" (Napló) · „ez a két bar nem tetszik" (onboarding).
9. **The main view is one or two screens.** No endless scroll, no full list, no explanation in front: history, the
   whole list and „who is who" sit behind an icon on their own page. Judge it on the standard iPhone at the default
   text size. „nem túl sok scrolling ez az oldalra?" → „Csak ami számít"
   (Étel, #278) · „tegyük egy info gomb mögé" (Szakértők) · „korábbi hetek minek van itt? … history ikon" (Heti
   tanulás) · „végtelen görgetés" (Napló).
10. **He can see it, and nothing vanishes silently.** The first cut is open in the simulator panel on the screen he
    should look at, without being asked, and the message says which simulator. What you removed or moved is listed
    (§2). The frame (bell, settings, wordmark, bottom bar) is not yours to change. „tedd ki simulatorba pls" (five
    sessions) · „miket vettünk le az oldalról?" · „eltűnt az értesítések és beállítások … azokat kérem vissza" (Súly).

## 4. What he approved after the corrections, and where he pointed

- **Súly, Alvás** (#287): the figure on the left, three small stat cards beside it, each with its own small graphic;
  one card for the verdict with Atlas's sentence; lists as swipe cards; the long chart on its own page.
- **Étel** (#278): only what asks for attention in front; logged meals as rows on one tray (score first, name, the
  macros and kcal in one line with their own icons); goals and factors before what is already logged.
- **Heti tanulás** (#288, #290): title, date, then the one change as two numbers of the same size with an icon; no
  state badge; earlier weeks on their own page behind a history icon.
- **Esti zárás** (#289): a short flow is full-screen steps, not one long page with numbered heads.
- **Where he pointed for Rutin and Szakértők** (2026-12-21, not yet approved): a hero with the most important thing,
  under it cards with their own speaking icon, each opening its own detailed page („legyen egy hero ahol a legfontosabb
  adatot kitesszük", „mindegyiknek saját oldalán legyen kidolgozva a sok részletes információ").

- **Étkezés és recept** (#298): the photo full width with no hero card; energy, macros and the score's parts as tiles
  on the page itself, because they are what he opens it for („jöjjenek ki a főoldalra"); doors with their name only.
- **Edzés eleje és vége** (#300): the closing on one page of equal titled parts instead of two steps; a card shows the
  name, the kind and a taken check, its numbers and the reason one tap away, in whole Hungarian sentences.

- **Blokképítő** (#309): numbers of different kinds side by side in their own coloured pills („nagyon összefolynak"); no line
  under an icon's sentence („megint csak nem kell subtitle": checks 4 and 5 again); a list he must fix is editable where it
  is shown; every count on a page speaks of the same week.

## 5. When you are unsure

Do not guess and ship. He likes to think along: bring two or three options with your pick, and how leading apps
solve the same thing („profik hogy csinálják?", „erről beszéljünk együtt ötletelve"). When he sends a reference
picture, take its structure (grouping, cards, icons), not its skin: „nem kell 1-1 átvenni, de inspirációnak jó. a
saját színvilág maradjon".

## 6. Keeping this file true

A run whose first cut he corrects adds a dated line to `docs/IZLES.md`. If the correction is a new **kind** of miss
(seen in a second area), it becomes a check here, with his words. Checks are never removed without his word.
