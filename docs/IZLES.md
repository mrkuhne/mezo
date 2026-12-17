# Ízlés-lap — Atlas (iPhone + Watch)

> Minden látható változás előtt ezt olvasd el. Rövid marad: legfeljebb 70 sor, minden sorban a döntés száma vagy a
> tulajdonos szava dátummal. A `#` számok a [döntésnaplóra](superpowers/research/boop-standalone/14-decisions.md) mutatnak.
> Ha valamit elutasít, ami máshol is igaz, ide kerül egy sor, ugyanabban a munkában. Ellenőrizve: 2026-12-17.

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
- **Nyilak az értékek mellett**, „A ↔ B” típusú mondat (2026-12-13, #237).
- **Kategóriacím, amit a tartalom úgyis elárul** („nem kell kiírni, hogy Szokások”, 2026-12-13).
- **Alcím minden alá**, sablonos dicséret vagy töltelékmondat („Jó nap volt”, 2026-12-13).
- **Ugyanaz az értesítésjel minden kártyán** (2026-12-13).
- **Emoji**, rendszerikon a saját rajzok helyett (#208), „Mezo” a feliratokban (#260).

## Szövegek
- Magyar, emberi, rövid. Statisztika helyett egész mondat arról, mit jelent neki (#237).
- „Rutin” a neve, nem „Évad” (2026-12-11, `mezo-r36n9.317`); „Regeneráció”, nem „Forma” (2026-12-07).
- A kísérő egyetlen hang, a neve Atlas; a szakértőket ő nevezi meg (#234).

## Még nyitott
- **Az új Atlas-arculat:** több terv fut egymás mellett (Himalaya, Zen, Vitality, Bento, Rainforest). Amíg nem választ, a
  fő ágon a fenti kinézet érvényes, és a tervek elemeit nem keverjük bele. Közös tetszik-lista eddig: kék alap, melegebb
  fehér, pasztell kiegészítők, besüllyedő kiválasztott menüpont, finom vonalak (2026-12-17).
