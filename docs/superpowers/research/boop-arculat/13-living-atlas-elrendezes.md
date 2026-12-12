# 13. Living Atlas — elrendezés-kísérlet a Ma képernyőn (negyedik mérföldkő)

> Jegy: `mezo-r36n9.415` · ág: `spike/boop-atlas-ma` (nincs beolvasztva) · 2026-12-13
> Megbízás: „BOOP — LIVING ATLAS · FRONTIER LAYOUT & COMPOSITION EXPLORATION” (szó szerinti kivonat a jegy megjegyzésében).
> Előzmény: [12. végső finomító kör](12-living-atlas-vegso-finomitas.md). A megjelenés (színek, rajzcsalád, betűk)
> jóváhagyott és nem változik; itt csak az a kérdés, hogy az egyforma kártyák függőleges sora-e a legjobb elrendezés.

## 1. Kompozíciós átnézés — a mostani illusztrált Ma

A mostani oldal fentről lefelé: fejléc és három körmérő · Boop üzenete · Heti tanulás (hétfőn A heted) · A mai
napod (három lapozható kártya) · Szokások · Rutin · Szakértők · Idővonal.

| Mit néztem | Amit találtam |
|---|---|
| Ismétlődő forma | A kilenc blokkból nyolc ugyanaz: teljes szélességű, 24–28-as sarkú lekerekített doboz, 16-os margóval. Hat kártya belül is ugyanúgy épül: címke bal fent, rajz jobb fent, szöveg alul. |
| Doboz a dobozban | Négy helyen: a „Boop a tegnapodról” sor a kiemelt kártyán belül; a Heti tanulás megjegyzése; a Szokások „Most jön” sora; az Idővonal (kártya, benne soronként még egy doboz, az időpont a dobozon kívül). |
| Felesleges határ | A Heti tanulás egy szám és hét pötty — a doboz csak hátteret ad. A Szokások két gyűrűje és a Rutin heti útja ugyanígy megállna a lapon. Az Idővonal dupla kerete semmit nem csoportosít, amit a vonal ne tenne meg. |
| Gyenge kapcsolat | A blokkok között mindenütt ugyanakkora rés van, semmi nem vezeti át a szemet. A lap szintvonalas alapját az átlátszatlan kártyák eltakarják. A három körmérő és az alatta lévő tartalom között nincs látható összefüggés. |
| Ami a lapon élhetne | A három körmérő (már ott van), a Heti tanulás, a Szokások, a Rutin útja és súlygörbéje, az Idővonal. |
| Aszimmetria | A Szokások két lánca (a soron lévő kapjon több helyet), a Rutin (széles görbe + keskeny számoszlop), a Heti tanulás (nagy szám + kis hét). |
| Rajz a kompozícióban | Boop tájképe kifuthat a lap széléig; a Rutin súlygörbéje lehet útvonal egy gerincen; az Idővonal lehet egyetlen folytonos vonal állomásokkal. |
| Ahol a kártya indokolt | A lapozható napi kártyák (koppintható, lapozható egységek), Boop üzenete és a Szakértők (kiemelt, sötét felület, saját gombokkal), és az állapotüzenetek (nincs net, üres nap). |

## 2. A három változat — ugyanaz a valódi tartalom, más kompozíció

Minden blokk háromféle formát tud: **kártya** (a mostani, ez a kontroll), **nyitott** (keret nélkül a lapon) és
**modul** (változó méretű csempe). A három változat ezekből választ; a tartalom, a gombok, a sorrend és az adatok
mindenütt ugyanazok.

| Blokk | Kontroll | A · Fluid | B · Organikus bento | C · Hibrid |
|---|---|---|---|---|
| Körmérők | a lapon | nyitott: nagyobb mérők, a név a mérőben | modul: egy közös csempében | nyitott |
| Boop üzenete | kiemelt kártya | nyitott: széltől szélig festett sáv, ami a lapba olvad | kártya, a két gomb egy sorban | kiemelt kártya |
| Heti tanulás / A heted | kártya | nyitott: szám és hét a lapon | modul: alacsony, széles csempe | modul |
| A mai napod | három kártya | három kártya | három kártya | három kártya |
| Szokások | kártya | nyitott: két lánc sávokkal, a következő lépés egy sorban | modul: két csempe egymás mellett, a soron lévő nagyobb | modul |
| Rutin | kártya | nyitott: a súlygörbe útvonal a tájon | modul: széles görbe-csempe + keskeny számoszlop | nyitott |
| Szakértők | kiemelt kártya | nyitott: mély óceánkék sáv, ami a lapba olvad | kiemelt kártya | kiemelt kártya |
| Idővonal | kártya, benne dobozok | nyitott: egyetlen folytonos vonal állomásokkal | modul: egy csempe, belső dobozok nélkül | nyitott |

Közös, mindhárom változatban: a lapon végigfutó finom vonal („szál”) köti össze a blokkokat, és görgetéskor a
szintvonalas alap és a szál más-más sebességgel mozdul. Lassított mozgásnál minden áll.

## Technikai melléklet (angolul)

### Design

- `MaLayout` (`kartyak` control, `fluid`, `bento`, `hibrid`), `MaForm` (`card`, `open`, `module`), pure
  `MaLayout.form(for: MaBlock)`; effective only in the illustrated look (`VKLook.current.rich`), otherwise `kartyak`.
  Stored in `boop.maLayout`; DEBUG launch argument `-maLayout cards|fluid|bento|hybrid`; the DEBUG look switcher gets
  an „Elrendezés” section.
- No business logic is copied: every section view keeps its data, actions, accessibility and zoom sources and only
  gains alternative bodies for `open` / `module`.
- Section order is still `maSections(…)`: identical in all four layouts.
- States (loading skeleton, problem card, empty card, past day) are the control's in every layout.
- Motion: one extra parallax layer (`MaThread`, a Canvas route line with stations) at a different rate than the
  contour layer; nothing loops; Reduce Motion pins both.

### Form matrix

| Block | kartyak | fluid | bento | hibrid |
|---|---|---|---|---|
| dials | card | open | module | open |
| boop | card | open | module | card |
| tanulas (+ A heted) | card | open | module | module |
| napCarousel | card | card | card | card |
| szokasok | card | open | module | module |
| rutinScene | card | open | module | open |
| szakertok | card | open | card | card |
| timeline | card | open | module | open |
| rutinCard, problem, empty, skeleton | card | card | card | card |
