# Ízlés-lap — Atlas (iPhone + Watch)

> Olvasd el minden látható változás előtt. Legfeljebb 70 sor; soronként egy döntésszám (a `#` jelek a
> [döntésnaplóra](superpowers/research/boop-standalone/14-decisions.md) mutatnak) vagy a tulajdonos szava dátummal.
> Elutasításnál új sor, ugyanabban a munkában. Ellenőrizve: 2026-12-18.

## Így néz ki most az app (a fő ágon)
- **Név:** Atlas (2026-12-17). A régi feliratokban és a kezdőképernyőn még Boop áll, a csere jegye `mezo-r36n9.421`.
- **Alsó sáv:** Ma · Napló · Edzés · Test, külön „+”, felette a kérdező sáv; görgetéskor egy sorba csukódik (`VilagosShell.swift`).
- **Kinézet:** a „Világos” készlet (`BoopKit/Sources/BoopDesign/Vilagos/`, `VK…`): alapból sötét (#202), kapcsolható
  világosra (#205), párnás kártyák, körgyűrűk saját színnel: Terhelés narancs, Regeneráció zöld, Alvás lila.
- **Oldalritmus:** teljes szélességű jelenetek és lapozható sorok; kártya csak ott, ahol sok az adat (#219). A jelenetek
  széle beleolvad az oldalba (#220).
- **Öt közös elem:** oldalfej rögzített vissza gombbal, egyféle átmenet, váz betöltéskor, egyféle gomb, egyféle lap (#239,
  [leírás](superpowers/specs/2026-12-12-boop-egyseges-design.md)).
- **Átmenet:** kártyából kinyílik, sorból és gombból oldalra nyílik, mindenhonnan vissza lehet húzni (#232).

## Mindig
- **Kevés szöveg, több ábra:** az irányt és a mércét mérő, sáv, szín vagy ikon mutassa, ne felirat („tüntessük el a
  szövegeket, amiket fölöslegesen írunk”, 2026-12-14). A részlet koppintásra nyílik.
- **Ami elérendő, az zöld felé halad, ami határ, az piros felé** (2026-12-14). A fogyás jó vagy rossz színe a célhoz igazodik (#203).
- **Vizuális rangsor:** felül egy hős elem, a dolog alakját mutató kis grafika, saját rajzolt ikon (`mezo-r36n9.177`, #204, #208).
- **A lapozható sor önállóan áll**, alatta pöttyök; soha nincs kártyán belül (#142).
- **Azonos dolog azonos alakban:** az aznapi sport ugyanolyan kártyát kap, mint az edzés (2026-12-14); a fejlécek és a
  napválasztók egyformák (#223, #224).
- **A szomszédos kártyák ne keveredjenek össze, de ne is üssenek el egymástól** („nem zavaró, hogy nagyon eltérő kártya
  designok vannak?”, 2026-12-11).
- **Amit elindíthat vagy felülírhat, azt előbb megnézheti**; a gombok alul vannak (`mezo-r36n9.177`).
- **Vissza lehet lépni** minden többlépéses folyamatban („nem tudok visszalépni”, #226).
- **Finom mozgás és rezgés**, ahol értéket állít; a jelző azonnal kövesse az ujját (2026-12-10, #204).
- **Látható változást a szimulátorban mutass**, kérés nélkül (`mezo-0jznu`).
- **Minden meglévő funkció marad**, amikor a kinézet változik („anélkül, hogy bármi elveszne”, 2026-12-12).

## Soha
- **Csupa szöveg és lista**, végtelen görgetés vagy ömlesztett lista („puritán és béna”, `mezo-r36n9.177`; 2026-12-10, 2026-12-11).
- **„Kevés kártya, sok egymondatos tény”** irány (#119).
- **Fotó a jeleneteken, fejléceken és kártyákon**: rajz kell helyette (#219). Kivétel: a receptek képei (#188) és a saját ételfotói.
- **Nyíl a szövegben**: „A ↔ B” vagy „A → B” típusú cím és mondat (2026-12-13, #237). A szám melletti kis rajzolt
  irányjel (fel / le) megengedett, a Porcelán így mutatja az irányt (#263).
- **Kategóriacím, amit a tartalom úgyis elárul** („nem kell kiírni, hogy Szokások”, 2026-12-13).
- **Alcím minden alá**, sablonos dicséret vagy töltelékmondat („Jó nap volt”, 2026-12-13).
- **Ugyanaz az értesítésjel minden kártyán** (2026-12-13).
- **Széles, grafikonos kártyák egy aloldal tetején** és ütem-számlap a Súlyon (2026-12-19, Súly: „nagyon nem. küldtem egy
  referencet, ilyesmire gondoltam”; „84 ütem herot engedjük el”). Helyette kis kártyák egymás alatt, mellettük a figura.
- **Több szín egy grafikonon**, Atlas-ikon az üzenetkártyán, külön ítélet- és Atlas-kártya (2026-12-19, Súly: „megint három
  különböző színt haszálunk”, „az atlas ikon nem kell mégse”, „Igen, egy kártya”).
- **Emoji**, rendszerikon a saját rajzok helyett (#208; kivétel: a Porcelánban a vezérlők, például nyíl, pipa, plusz, egyvonalas
  jelek maradnak, minden más jel a saját agyag ikonkészletből jön, #263), „Mezo” a feliratokban (#260).

## Szövegek
- Magyar, emberi, rövid. Statisztika helyett egész mondat arról, mit jelent neki (#237).
- „Rutin” a neve, nem „Évad” (2026-12-11, `mezo-r36n9.317`); „Regeneráció”, nem „Forma” (2026-12-07).
- A kísérő egyetlen hang, a neve Atlas; a szakértőket ő nevezi meg (#234).

## A végleges arculat: Atlas · Porcelán (2026-12-18, #263)
- **Eldőlt:** „megvan az elfogadott prototípus. a mostni Atlas Porcelán, ez lesz a végleges UI megoldás”. Az öt főoldal, a
  színek, a karakter, a rajzok, az ikonvilág és a szövegelrendezés végleges; a szabályai:
  [`kanon.md`](../.claude/skills/atepites/kanon.md). A többi terv (Kavics, Zúzmara, Harmat és társaik) lezárva.
- **Átállás:** területenként, az `/atepites` paranccsal, egy kapcsoló mögött („Kapcsolóval”, #264). Amíg egy terület nincs
  átépítve, ott a fenti kinézet érvényes, és a kettőt egy képernyőn nem keverjük. Hol tart:
  [`terkep.md`](../.claude/skills/atepites/terkep.md).
- **Nincs heti napválasztó sor a főoldalak tetején** (2026-12-18, #267: „felesleges mindegyik oldalon a hétváltó sor a
  tetején. úgyis ott a naptár … nem fogok ilyen sűrűn ugrálni a napok között”). Napot a fejléc naptárában vált; ott a
  kiválasztott nap benyomódik az oldal színében, ahogy korábban a heti soron. Az új kinézetben ne hozzuk vissza.
- **A Naplón nincs edzés** (2026-12-19, #276: „az egész edzés blokkot vedd ki a naplóból”); utólagos edzésrögzítés az Edzés fülön lesz.
- **Napválasztás: kis naptár ikon, ami lenyit egy naptárt**, nem „Más nap” címke (2026-12-19, #276: „a másik nap gomb béna”).
- **Oldalról becsúszó lista: lebegő, felül-alul lekerekített panel, majdnem a képernyő szélességében**, nem a széltől szélig érő fiók (2026-12-19, beszélgetés-lista: „ne full screen legyen hanem alul és felül legyen lekerekítve picit mint a kártyák”).
- **Főoldalon nincs teljes lista, csak ami számít** (2026-12-19, Étel oldal: „nem túl sok scrolling ez az oldalra?”, majd „Csak ami számít”): a célokból az, ami figyelmet kér, a tényezőkből a két legtöbbet adó és elvivő; a teljes lista a saját oldalán, egy koppintásra.
- **A rögzített étkezések nem idővonalon vannak, és nincs rajtuk időpont** (2026-12-19: „ez a timeline így nem tetszik”, „az hogy hánykor logoltam tökre nem fontos”): egy kártyán sorok, elöl Atlas pontszáma, a név, és egy sorban a fehérje, szénhidrát, zsír és a kalória egyforma súllyal („a kcal ne subtitle legyen”). A célok és a tényezők előbb jönnek, mint amit már rögzített.
- **Pontszámon nincs mozgó csillogás** (2026-12-19: „a jobb felső sarkában legyen egy pici spark szerűség inkább, nem kell mozognia”): Atlas pontszámát egy kicsi, álló szikra jelöli a kör sarkán.
- **A makróknak saját ikonjuk van** (2026-12-19: „kapjon saját ikont a makró”): csirkecomb, cipó, fél avokádó; a villám, a levél és a csepp mást jelent.
- **Az aloldalak listái lapozható kártyák** (2026-12-19, Súly és Alvás: „mindenhol ahol listák vannak most a súly és alvás
  aloldalon, azokat váltsuk le kérlek carouselre lapozható kártyákra”); a teendők listája marad lista („az alvásnál a mit
  tehetsz maradhat lista, bocs”).
- **Egy rövid folyamat lépésenként, teljes képernyőn** (2026-12-21, Esti zárás: „nem kell a 4 egység címe, hanem ez legyen
  négy külön full screen oldal, kicsit mint a wizard vagy az onboarding”): nem egy hosszú oldal számozott lépéscímekkel.
