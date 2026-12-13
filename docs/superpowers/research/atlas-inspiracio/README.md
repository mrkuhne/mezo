# Atlas — külső minták három irányhoz

> Kutatás, 2026-12-13 · jegy: `mezo-r36n9.426` · kapcsolódik: az Atlas-arculat (`mezo-r36n9.421`).
> A megrendelés szó szerint: „végezz egy nagyon alapos kutatást pinteresten és dribblen és egyéb oldalakon UX UI és
> design. az irányok amiket fel akarok kutatni képekkel: fluid canvas, organic bento, immersive interface. keress
> nekem példákat jó UX UI designokra, amik passzolnak az apphoz.”

Ez **kutatás, nem döntés**: külső példákat ad a három irányhoz, megszűrve arra, ami az Atlas világához illik
(világos papír alap, grafit és akvarell rajzok, kék–zöld–petrol, vékony gyűrűk, pirula gombok). Az appon nem változtat.

## Mit találsz itt

| Fájl | Mire való |
|---|---|
| [`tabla.html`](tabla.html) | **A képes tábla.** Böngészőben nyisd meg: 102 példa képpel (ebből 46 a Pinterestről, külön részben, irányonként csoportosítva), forráslinkkel, szerzővel és egy-egy mondattal arról, mit érdemes átvenni. |
| `_jeloltek.json` | A tábla adatai (irány, forrás, kép címe, megjegyzés). Ezt kell szerkeszteni, ha bővül a gyűjtemény. |
| `_epit.mjs` | Ebből készül a tábla: `node docs/superpowers/research/atlas-inspiracio/_epit.mjs`. |

A képek **nincsenek a repóban**: mindegyik a szerzője oldaláról töltődik be, és a forrására mutat.

## A három irány röviden

| Irány | Mi ez | Az Atlasban hol | A legjobb minták |
|---|---|---|---|
| **Fluid canvas** | Az adat keret nélkül, közvetlenül a lapon áll: görbe, idővonal, útvonal, amit a szem végig tud követni. | Rutin, Idővonal, Test trendjei, Edzés heti terhelése. **Ez legyen az alap.** | Waymark · Sleep Apnea App · Gentler Streak |
| **Organic bento** | Különböző méretű, egymás felé hajló csempék egy csoportban; kerek, pirula és lekerekített formák keverve. | Szokások, Kaja makrói, Test mérései. Keveset, csoportonként két-három csempét. | Relaxation Mobile App · Balance · Cycle Tracking |
| **Immersive interface** | A képernyő egy hely: jelenet tölti ki, a szöveg és a számok rajta lebegnek. | Kiemelt pillanatok: Ma nyitóüzenete, alvás és este, edzés utáni összegzés. Képernyőnként legfeljebb egy. | Flexitee · Aroe · Waterllama |

## Fő megállapítások

1. **A három irány nem vetélytárs.** Mindegyiknek más a dolga; a kutatás megerősíti a kompozíciós rendszer
   felosztását (Fluid Canvas = folytonos adat, Organic Bento = összetartozó kis adatok), és mellé teszi az
   immersive irányt a kiemelt pillanatokra.
2. **A fluid canvas illik legjobban az Atlashoz.** A legközelebbi külső rokonok (bézs papír, sötétzöld tinta,
   szintvonal, ceruzarajz) mind ebben a csoportban vannak.
3. **Az organic bento a legkevésbé kiforrott.** Megjelent appban alig van rá tiszta példa, a tervezői koncepciók
   járnak elöl; a sima bentó divatja sokak szerint túl van a csúcsán. Kevés csempével érdemes használni.
4. **Az immersive irány a legkockázatosabb.** Az olvashatóság, a mozgás csökkentése beállítás és a görgetés
   sebessége miatt csak ott éri meg, ahol az app „mond valamit”.
5. **A rajz lehet maga a mérő** (megtelő, kinyíló, felkelő forma): ez a leginkább Atlas-szerű ötlet, amit a
   megjelent appok közül a Waterllama mutat meg.
6. **A Pinterest-kör a rajzos irányt erősítette meg.** A legközelebbi rokonok ott botanikai és tájrajzos képernyők
   (Botany Learning App, Mindleau, Hi, creative, Breathe In), és megjelent appból is jött két tiszta minta: a
   vékony gyűrűre a Bevel, a „rajz mint mérő” ötletre a MeAgain. A három irány felosztásán nem változtat.

## Buktatók (a táblán irányonként is szerepelnek)

- Keret nélkül nem látszik, mi koppintható: lenyomott állapot és elég nagy érintési terület kell.
- Díszes háttér fölött az adat nem veszhet el: a háttér erőssége legyen korlátos, az adat mindig éles.
- A legnagyobb betűméretnél a csempék kerüljenek egymás alá, a keret nélküli lap tördelődjön.
- A felolvasó sorrendje kövesse a látott sorrendet (a bentó ezt könnyen elrontja).
- Mozgás csökkentése beállításnál a rétegek álljanak; a nagy képek nem lassíthatják a görgetést.

## Method and limits (technical)

- **Dribbble:** 13 searches, about 390 results triaged by eye, 35 kept. Search is noisy; the best single query was
  `health-timeline-mobile`. Image URLs are `cdn.dribbble.com/userupload/<id>/file/<name>?resize=1000x`.
- **Shipped apps:** 38 apps looked up through the public iTunes Search API (store screenshots), 21 kept. These are
  marketing screenshots, so some carry headline text.
- **Pinterest:** signed out, search, "ideas", board and related-pin views return gated pins (image without a pin
  link), so the first round kept only 3 individually opened pins. Second round (2026-12-13) through the owner's
  signed-in Chrome: 12 searches, 1075 results collected, the first 36 per search (405) triaged by eye, 54
  shortlisted, 43 kept (12 organic bento, 13 fluid canvas, 18 immersive). Most pins are reposts: the uploader is
  rarely the designer, and many link to UI-kit link farms, so a card names the uploader and shows an original
  source only where a real one exists (Behance, Dribbble, the studio's or the app's own page). Cards link to the
  public pin page; images are `i.pinimg.com/736x/<path>`.
- **Behance:** signed out, the search ignores the query (the same recommended projects come back), so nothing was
  taken from it directly.
- **Trend background** (a `researcher` agent report): "fluid canvas" and "organic bento" are not established trade
  terms; the canonical sources are Apple's WWDC18 "Designing Fluid Interfaces", Muzli's bento overview (2024) and
  Google's Material 3 Expressive research (2025). Most app-layout claims in that report were not re-verified.
- **Checked:** all 102 pictures load in the board and all 46 pin pages answer 200 (2026-12-13). Hotlinks can break when an author removes a shot;
  the card then shows a fallback text and the source link still works.

## Sources

- <https://dribbble.com/search/health-timeline-mobile> · <https://dribbble.com/search/bento-wellness-mobile> ·
  <https://dribbble.com/search/topographic-map-app>
- <https://developer.apple.com/design/awards/> · <https://developer.apple.com/videos/play/wwdc2018/803/>
- <https://muz.li/blog/bento-ui-grids/> ·
  <https://design.google/library/expressive-material-design-google-research>
- Earlier look research this builds on: `docs/superpowers/research/boop-arculat/14-living-atlas-kompozicios-rendszer.md`
  (on branch `spike/boop-atlas-ma`).
