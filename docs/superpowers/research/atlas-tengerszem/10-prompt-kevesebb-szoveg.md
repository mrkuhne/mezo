# Prompt — „Kevesebb szöveg, a grafika mondja” (újrahasznosítható UX/UI-szabály)

Ezt a promptot más munkamenetekbe lehet bemásolni, ahol képernyőkön dolgozunk. Az ATLAS · Tengerszem 4–5. körének
tanulságait foglalja össze (2026-12-14; frissítve az egységes ikonokkal, a „ne vágj túl” szabállyal és a
lapozható kártyákkal).

---

```text
Nézd át az összes képernyőt, amin dolgozunk, ezzel a szemmel: túl sok rajtuk a fölösleges szöveg. A felhasználó
ránéz egy kártyára, és egy pillantás alatt értenie kell, mit mutat — ezt grafika csinálja, nem mondatok. Minden
képernyőn menj végig kártyáról kártyára, és alkalmazd ezeket a szabályokat:

1. EGY KÁRTYA = EGY GONDOLAT. Döntsd el, mi a kártya lényege (az a 1 dolog, amiért ránézek). Csak az maradjon fókuszban;
   minden más le a kártyáról, a részletes oldalra.

2. MAGYARÁZÓ MONDATOK KI. „Jó formában vagy”, „Jó nap volt”, „Minden a megszokott tartományban”, „Normál tartomány”,
   „tegnap éjjel”, „Az utolsó 14 éjszaka”, „Az esti bejelentkezés most nyitva” — ezeket a grafika állása és színe
   mondja el. A mondat a képernyőolvasó (VoiceOver/TalkBack) címkéjébe kerül, ott megmarad.

3. A SZÁM GRAFIKÁBAN ÉL. Szám + felirat helyett: mérőóra (nyitott gyűrű, benne a szám), sáv, szeletelt sáv (pl. annyi
   szelet, ahány hét), apró oszlopok. A célt / a jó tartományt halvány ív vagy sáv jelzi a grafikán — nem „Mai cél
   20–40 %” vagy „Optimális sáv: 1380–2243” felirat.

4. CÉL FELÉ = ZÖLD, KORLÁT FELÉ = PIROS. Ahol valamit el kell érni, a kitöltés a zöld felé halad; ahol valamit nem
   szabad túllépni, a piros felé — ezt vizuálisan jelezzük, nem „Érd el” / „Ne lépd túl” felirattal.
   IRÁNYFÜGGŐ SZÍN: a „jó” iránya a felhasználó céljától függ (fogyni akarónak a súlycsökkenés zöld, hízni / izmot
   építeni akarónak ugyanez rossz). Soha ne színezz fix irányra; a cél irányát az adatból vedd.

5. MAGÁTÓL ÉRTETŐDŐ CÍMEK KI. Ha a tartalom megmondja, mi az, nem kell fölé cím: „Mai állapot”, „Idővonal”,
   „Nettó energia”, „Makrók”, „Célok”, „Szokások”, „Bejegyzések”, „Energia”, „Súly”, „Alvás”. Ami marad: egy
   összecsukott rész neve (csukva csak az látszik), és cím ott, ahol nélküle a tartalom kétértelmű — akkor is inkább
   egy apró címke (pl. „hét”), mint fejléc. A kivett cím a képernyőolvasónak megmarad.

6. NINCSENEK NYILACSKÁK. Se ›, se →, se „Részletek ›”. Az egész kártya koppintható; hogy hová visz, azt a
   képernyőolvasó-tipp mondja. Csak a jelentést hordozó nyíl marad (trend fel / le). Összecsukható részen nyíl
   helyett halk + / −.

7. SZÓ HELYETT IKON, EGY RÁCSON. Étel → villa-kés, fehérje / szénhidrát / zsír → egy-egy ikon (mindenhol ugyanaz),
   lépés → lábnyom, kezdés → óra, hossz → időzítő. Az ikonok fix szélességű oszlopban, egy vonalban álljanak — ne
   „össze-vissza”. Minden ikonnak legyen képernyőolvasó-címkéje a szóval.

8. GOMBOK A KOPPINTÁSBA. Ha a kártyára koppintás el tudja végezni, nincs külön gomb: az edzés kártyára koppintva
   megkérdezi: „Elindítod az edzést?” (Indítom / Megnézem / Mégse). Fő beviteli mező (pl. napló szövegmező) marad.
   Egy funkció sem veszhet el: ami gomb volt és nincs más útja, az kisebb ikon-gomb lesz, vagy a koppintásba /
   egy felugró lapba költözik.

9. FIGYELEMJELZÉS CSAK HA KELL, ÉS TÉMÁHOZ ILLŐ. Nem ugyanaz a piros pötty minden kártyán — az zajos. Kis, a témára
   jellemző jel: hold az alvásnál, szív a pulzusnál, láng az ételnél, súlyzó az edzésnél; egy üzenetnél pedig az
   üzenet témái (miről szól). Csak akkor jelenik meg, ha tényleg figyelmet kér.

10. AZ ÜZENET NINCS KIÍRVA A KÁRTYÁRA. Egy hosszabb szöveg (AI-üzenet, szakértői megfigyelés) a kártyán csak egy
    kedves kis grafika + témajelek; koppintásra nyílik ki. KIVÉTEL: ha a kártya kérdez valamit (igen / nem), akkor
    azt mondja ki, mit kér, és a két gomb ott legyen — a felhasználónak értenie kell, mit akar tőle a kártya.

11. ISMÉTLŐDŐ MELLÉKCÍMKÉK KI. Dátum, ha úgyis tudom; időpont, ha nem lényeg; „Most jön:”; gyakorlatszám, percek,
    régi → új érték, skála-feliratok (−1500 / 0 / +1500). A részletes oldalon megvannak.

12. A LÉNYEG A CÍM, NEM AZ ALCÍM. Ha a kártya egy konkrét dologról szól (a következő szokás, az edzés neve), az legyen
    a cím, ne a kategória neve („Szokások”) és ne kis alcím.

13. EGYSÉGES IKONCSALÁD A MŰVELETEKHEZ. Egy kártya műveletei (mentés, hosszabb írás, másik nap, hozzáadás,
    rögzítés) egyforma kerek ikon-gombok egy sorban — ne keveredjen szöveges gomb, dekorációs kép és egy magányos
    ikon egymás alatt. Egy funkció = egy ikon, és mindenhol ugyanaz: pipa = mentés, ceruza = írás, naptár = másik
    nap, + = új, lejátszás = indítás. Inaktív állapot halványítva. Minden ikonnak képernyőolvasó-címkéje van.

14. NE VÁGJ TÚL. A cél az egy pillantás alatti megértés, nem a nulla szöveg. Ha egy kártya a szöveg kivétele után már
    nem mondja meg, mi az (pl. a napi check-in lépései), kapjon egy egyszavas nevet egy kis ikonnal, és az állapot
    („most”, „pótold”) apró jelként maradjon a helyén.

15. ÜRES ÁLLAPOTHOZ NEM KELL DÍSZKÉP, ha a beviteli mező maga az üres állapot („Mi történt ma?”). Kép csak ott, ahol
    tényleg nincs más a kártyán.

16. KÉT FONTOS DOLOG = LAPOZHATÓ KÁRTYÁK, NEM EGYMÁS ALATTI DOBOZOK. Ha két egyenrangú indítás van (edzés és sport),
    legyen két egyforma, szép kártya egy lapozható sorban, alatta pöttyökkel — a sor sosem kerül egy másik kártyába.

Hogyan dolgozz:
- Képernyőnként előbb listázd: mi a kártya egy gondolata, mi megy le, mi lesz belőle grafika, hová költözik minden
  kivett gomb. Utána építsd meg.
- Közös elemekből dolgozz (mérőóra célsávval, cél/korlát sáv, témajelzés, ikon + érték cella, szeletelt sáv,
  egységes kerek ikon-gomb), hogy minden képernyő
  egyformán beszéljen — ne találja ki mindegyik a sajátját.
- Ne találj ki adatot: ahol nincs adat, a grafika üres („–”).
- Hozzáférhetőség marad: a kivett szöveg a képernyőolvasó címkéjébe kerül, 44 pt-os koppintási felületek,
  legnagyobb betűméretnél is olvasható (ott a grafika mehet egymás alá), csökkentett mozgásnál nincs pulzálás.
- Ellenőrzés: minden érintett képernyőről kép világosban és sötétben; nézd meg szabad szemmel, hogy egy pillantás
  alatt érthető-e, és hogy egy funkció sem tűnt el.
```
