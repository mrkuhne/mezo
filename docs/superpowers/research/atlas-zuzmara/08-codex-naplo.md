# 08 — Codex-átvétel: Napló (mezo-r36n9.439)

A Codex-makett (kezdo/mely/belso/extra, naplo-lapok, atlas-lapok) Napló-részleteiből ami átjött, ami nem, és miért.
Képek: `kepek/codex-naplo-*.png` (fo = 2 bejelentkezés, teljes = 4, ures = 0, mult = múlt nap, rossz-ido, lent, bejegyzes).

## Ami átjött

- **Hős: a nap íve.** A Napló téli ablakában (alkonyi tó) a négy bejelentkezés egy szaggatott íven áll a hegyek fölött,
  mint a nap útja. Kész = fehér korong az energia számával (és a pillanat időjárás-jelével), nyitott = világító toll,
  kimaradt = szaggatott gyűrű, benne plusz, ha még pótolható, később = üres gyűrű. Az íven a megtett rész folytonos.
  Egy serif főcím („Hogy vagy most?", „Teljes a napod.", múlt napon „Így telt a nap."), a „2 / 4" bélyeg, és egy fő
  gomb: kapszula tollal és a pillanat nevével, vagy (ha nincs nyitott pillanat) kerek plusz az új bejelentkezéshez.
- **A jelenet:** a Napló-ablak hegyei kézzel komponáltak és magasabbak, a csúcsok tükröződnek a tóban (a makett
  szerint); a hold jobbra fent marad, nem ül az íven.
- **Víz-csempe:** a víz szintje szelíd hullámmal tölti a csempét, oldalt mérőskála, nagy szám („0,5 / 2,5 l"),
  kerek plusz = a régi „+2 dl" (a mennyiség VoiceOverben).
- **Napló-csempe:** rajzolt nyitott könyv tollal és szalaggal (a makett rajza, saját Canvas-ban), „Pár gondolat";
  megnyitja a napló írását. A sorok száma kis jelvényben.
- **Energia-csempe:** keskeny pala csempe a napi átlaggal és a nap görbéjével (pöttyök, hiányzó pillanat = üres
  karika), a heti átlaghoz mért pont színnel. Koppintásra lenyílik az összes átlag (Energia · Hangulat · Feszültség ·
  Test). Üres nap: kicsi, csendes sáv négy üres karikával és „Még nincs átlag".
- **Idővonal:** a nap bejegyzései (bejelentkezések, napló-sorok, esti zárás) csupasz, oldalra húzható kis időkártyák
  sorában. Bejelentkezésre a válaszok nyílnak (mint az ívről), napló-sorra a teljes sor.
- **Naplóbejegyzés lap:** ablak-fej (a választott nap + „Mi jár a fejedben?"), nyugodt író-mező serif betűvel,
  mikrofon (diktálás a mezőbe — a meglévő hangfelismerés, ahogy a cél mezőjénél), kerek pipa a mentéshez.

## Ami nem jött át, és miért

- **„Bejelentkezés" szóval a gombon, „ENERGIA · A NAP ÍVE" címkék, „Idővonal ›" link:** szöveg, amit a kép mond.
- **„Új bejegyzés" nagy gomb, „Előző / Megnyitás / Következő" lapozó:** nincs mögöttük új funkció; a könyv és a „+"
  ugyanezt nyitja. Az étkezések az idővonalon nincsenek (azok az Étel oldalé).
- **Óra-gomb jobb fent, Szokások, Küldetések:** a tulaj állandó szabálya szerint nem.
- **Nap/hold az íven az aktuális órában:** kimaradt — a jelenet saját holdja már ott van, a kettő vitatkozna.
- **Átlagok külön oldal (belso.png):** külön oldal helyett lenyíló a csempe alatt (ugyanaz az adat, kevesebb lépés).

## Paritás

- Minden pillanat-koppintás megmaradt: kész → válaszok, nyitott → bejelentkezés / esti zárás, kimaradt → pótlás,
  új bejelentkezés ma. A nap-választás, naptár, múlt nap „Atlas a napról", A heted, koffein/alkohol léptető,
  Kiegészítők, Sport, lépés/edzés/kardió/stressz/kaja változatlan.
- **A beépített napló-mező az oldalról lekerült:** az írás a könyv-csempéről nyíló lapon történik (ott a nap is
  választható, ahogy eddig a „Másik napra"). A nap sorai az idővonalon olvashatók, teljes szöveggel.
- A víz hibaüzenete és a „Víz +200 ml" visszajelzés a víz-csempe alatt jelenik meg.
- Áttekintéshez: `-preview shell -zmtab naplo -naploSeed 1|2|4` (0, 1, 2, 4 kész bejelentkezés a próbanaplóban).

## Nem ellenőrzött

- Valódi mikrofon-engedély a szimulátorban (az előnézeti felvevő kitalált mondatot ad).
- Esti zárás (ZMEsteView) — nem az én fájlom; javaslat a jelentésben.
