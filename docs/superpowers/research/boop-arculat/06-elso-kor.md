# 6. Az 1. generálási kör — közös könyvtár, hiányzó családok, három mozgás

> 2026-12-12 · jegy: `mezo-r36n9.412` · becslés: 1,40 $ · plafon: 1,60 $ · elköltve: **1,19 $** · az alkalmazás nem változott.
> A fizetős generálás ezzel lezárult; a prototípusok ebből a készletből és kódból rajzolt grafikából épülnek.

## A lényeg

- **66 kérésből 66 sikerült**, hiba és újrapróbálás nélkül: 63 kép és 3 néma mozgás.
- Megvan mind a hat hiányzó család: **alvás, étel, regeneráció, sport, heti összefoglaló, ünneplés**.
- A három mozgás (**Origin, Ignition, Completion**) jó lett, és már az alkalmazásban használható formában van.
- **47 darabot választottam be** a közös könyvtárba, 9 tartalék, 10 kiesett.
- A beválogatott képek az iPhone-on **35 MB helyett 4 MB-ot** foglalnak, és ugyanaz a fájl szolgálja a világos
  grafit, a sötét kréta és a két jelzőszín változatot.

## Mennyibe került

| Tétel | Darab | Tényleges költség |
|---|---|---|
| Ár-próba (egy nagy felbontású kép) | 1 | 0,011 $ |
| Képek, első menet | 51 | 0,479 $ |
| Képek, pótlás | 11 | 0,101 $ |
| Mozgások (5 másodperc, közepes felbontás) | 3 | 0,600 $ |
| **Összesen** | **66** | **1,191 $** |

- **Az egyenleget most már közvetlenül le tudom olvasni**, ezért ez a kör nem becslés: minden futás előtt és után
  megnéztem. Kezdés előtt 9,362 $, a végén 8,171 $; a különbség centre annyi, amennyit a nyilvántartás mutat.
- A mozgások olcsóbbak lettek a vártnál: darabja 0,20 $ a lefoglalt 0,23 $ helyett.
- A két kör együtt **1,65 $** a 9 dolláros keretből. Kreditvásárlás, előfizetés, automatikus feltöltés nem történt.
- Sikertelen vagy időtúllépéses kérés nem volt, így ismétlésre sem került sor.

## A három mozgás

| Mozgás | Mit látsz | Hol használja a Lab |
|---|---|---|
| **Origin** | A szétszórt grafitpor összeáll nyitott gyűrűvé, mellé kerül a kis pont: megérkezik Boop | A Ma első megnyitása (Grafitműhely), a galéria |
| **Ignition** | A grafitcsomóból kilövell egy sugár | Edzés indítása, mind az öt irányban |
| **Completion** | A félkész ív teljes gyűrűvé zárul | Edzés lezárása, mind az öt irányban |

![Origin, nyolc képkocka](creative-lab/motion/kor-1/motion-origin-kockak.jpg)

![Ignition, nyolc képkocka](creative-lab/motion/kor-1/motion-ignition-kockak.jpg)

![Completion, nyolc képkocka](creative-lab/motion/kor-1/motion-completion-kockak.jpg)

- A 0. körben a mozgás még „magától” alakult; most a **kezdő és a záró képkockát is én adtam meg**, ezért pontosan
  oda érkezik, ahová kell.
- A generált klipek hangsávval jönnek. Az alkalmazásba kerülő változatból **a hang kimaradt**, a papír pedig
  eltűnt: a mozgás bármelyik lap színére ráül, világosban grafitként, sötétben krétaként.
- Egy klip kb. 0,9 MB. Mozgáscsökkentés bekapcsolásakor csak az utolsó képkocka látszik.

## A képek családonként

A kék keret a beválogatott darabokat jelöli.

**Erő, sport és a grafitállapotok**

![Erő és sport](creative-lab/contact-sheets/kor-1-ero-es-sport.jpg)

**Nyugalom, alvás, étel, test**

![Nyugalom, alvás, étel](creative-lab/contact-sheets/kor-1-nyugalom-alvas-etel.jpg)

**Közös jelek: Boop gyűrűje, heti összefoglaló, ünneplés, állapotok, textúrák**

![Közös jelek](creative-lab/contact-sheets/kor-1-kozos-jelek.jpg)

Amit érdemes tudni róluk:

- **Ugyanaz a szerkezet három energiaszinten** (nyugodt, kiegyensúlyozott, feltöltött) is elkészült: ez mutatja,
  hogy a grafika tud állapotot jelezni, nem csak díszíteni.
- **A heti összefoglaló** elsőre rossz számú jelet adott (5–6 a hét helyett), mert a képgenerátor nem tud
  megbízhatóan számolni. Másodszorra kijelöltem a hét helyet, így pontos lett. A tanulság: **ahol a szám számít,
  ott kódból rajzolunk**, a generált kép csak a hangulatot adja.
- **Boop gyűrűjének négy állapot-tanulmánya** (figyel, gondolkodik, pihen, valami nincs rendben) mintaként
  szolgált a kódból rajzolt jelhez; a „figyel” túl tiszta, logószerű lett, az kiesett.
- **Üres és hálózat nélküli állapothoz** is készült saját, csendes rajz.

## Mi lett kódból rajzolva

Ezek nem képfájlok: az alkalmazás rajzolja őket az adatokból, ingyen, bármilyen méretben.

| Grafika | Mire való |
|---|---|
| **Boop jele** — nyitott grafitgyűrű és pont, hét állapottal | Jelenlét, figyelem, gondolkodás, válasz, pihenés, zavar, ünneplés |
| Szintvonalas térkép | Izmok terhelése, a nap három értéke |
| Pályák (koncentrikus ívek) | Körforgó dolgok: a nap pontszámai, bejelentkezések |
| Porhalmok és porfelhő | Heti tanulás hét napja, a napi tábla |
| Sávos skála, napvonalzó, heti oszlopok, éjszakák | A számok célsávval és megszokott sávval |
| Vonalkázás és raszter | A „második szín” ott, ahol nincs saját szín (alvás, étel, sport) |

**Boop nem töltésjelző.** A gyűrű sosem forog körbe. A pont viselkedik: a résben pihen és néha körülnéz, figyeléskor
kihajol, gondolkodáskor egyenetlen úton bejárja a gyűrű belsejét, válaszkor lüktet, pihenéskor legurul alulra,
zavar esetén elhúzódik és megremeg, ünnepléskor tesz egy tiszteletkört. A jel a Lab galériájában mind a hét
állapotban kipróbálható.

## Hol van minden

| Mit | Hol |
|---|---|
| Nyers képek (63) | `creative-lab/raw-generations/kor-1/` |
| A három eredeti klip és a képkocka-csíkok | `creative-lab/motion/kor-1/` |
| Az alkalmazásba kerülő könyvtár (44 kép, 6 klip) | `design-lab/BoopLab/Resources/`, jegyzéke: `creative-lab/optimized/index.json` |
| Minden kép és klip adatlapja, értékelése | `creative-lab/manifest/assets.json` |
| Költségnapló az egyenleg-leolvasásokkal | `creative-lab/manifest/ledger.json` |
| Az összes használt leírás (prompt) | `creative-lab/prompts/library.json` és a `kor-1-*` kötegek |
| Az átalakító eszközök | `creative-lab/scripts/ink-export.py`, `video-ink.swift`, `motion-frames.py` |

Külső szolgáltatásnak semmilyen egészségadat, képernyőkép vagy naplóbejegyzés nem ment; a leírásokban sem a termék,
sem személy neve nem szerepel.
