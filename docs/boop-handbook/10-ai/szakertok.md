---
cim: Szakértők a Ma oldalon
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B8]
osszefoglalo: A Ma oldalon egy festett Szakértők kártya kérdez a rólad szóló véleményekről, kéthetes kísérletet javasol napi pipával, és hétfőnként Boop heti jóslatát mutatja egy „Hasznos volt?” kérdéssel.
---

## Mit csinál
A Ma oldalon, a Rutin alatt egy **Szakértők** kártya áll (2026-12-11; előtte egy nagy, lapozós kártyasor volt). A Ma
oldal többi festett kártyájának formáját viseli: a soros szakértő festett égboltja, jobb felül a fényes ikonja, bal
felül „SZAKÉRTŐK” és a szakértő nevének címkéje (erre koppintva nyílik Boop szakértői oldala). Nagy, talpas betűs
címként a nap egyetlen teendője áll: előbb a tegnap esti kísérleti kérdés (**Igen / Nem** ott helyben), aztán egy
lezárult kísérlet döntése, egy vélemény megerősítése, egy új próba ajánlata; ha mindenre válaszoltál, a legfrissebb
hír. Alatta egy kis grafika: a futó kísérlet 14 napja pöttyökkel („6. nap a 14-ből”), különben a jóslatok találati
pöttyei vagy a hét szakértő gömbje. A **„+N további ma”** sor egy lapot
nyit a mai összes kártyával, ugyanazokkal a gombokkal, mint eddig. Boop beszél, és megnevezi, melyik szakértő szerint
igaz valami rólad („Boop · a Táplálkozód szerint”). Mind a **hét szakértőnek** saját festett égboltja és saját fényes
tárgya van.
- **Napi egy kérdés:** egy vélemény, amit a szakértők írtak rólad, három gombbal: **Így van · Már nem igaz · Nem tudom**.
  Utána „Rögzítve” látszik. Egy vélemény legfeljebb 60 naponta kerül elő újra, érzékeny vélemény sosem.
- **Ha nincs új hír:** ha már van kiértékelt jóslat, a legtöbbet jósló szakértő mérlege („Edző mérlege: 4/5 bejött”, az utolsó 5 pöttyel); különben „Hét szakértő figyel rád”. Innen a teljes oldal egy gombnyomás.
- **Boop szakértői oldal:** a kártya fejére nyomva nyílik. Nem lista, hanem egy történet (2026-12-11 áttervezve): fent festett égbolt a hét szakértő fényes gömbjével és egy összegző sorral (például „1 futó kísérlet · 2 jóslat vár · 20 vélemény”). Alatta négy lapozható, teljes szélességű kártyasor, ugyanolyan kártyákkal, mint a Ma soron: **Kísérlet** (a futó kísérlet 6/14 nappal és pöttyökkel, vagy az állapotkártya, utána minden lezárt kísérlet „7,4 vs 6,6”-tal és Megtartottad / Elengedted jelzéssel), **Jóslatok** (a függő jóslatok határidővel, a kiértékeltek Bejött / Nem jött be felirattal), **Mérleg** (szakértőnként egy kártya: „9/12 bejött”, az utolsó 10 pötty, százalék csak 10 jóslattól) és **Véleményeik rólad** (szakértőnként sorban, mindegyiken Így van / Már nem igaz / Nem tudom). Ahol még nincs semmi, egy nyugodt kártya mondja meg, mi jön ide.
- Ha nincs prémium fiók, vagy a szakértők még nem írtak semmit, a sor el van rejtve.
- Kapcsolat nélkül is megnyomhatod: a válasz a telefonon marad, és később elmegy.

### Kéthetes kísérlet
- **Javaslat:** egy szakértő egyszerre egyetlen kísérletet javasol („Képernyő nélkül 22:30 után”), 14 napos próbaként, és megmondja, mit mérünk rajta. **Belevágok** vagy **Most nem**; ha 3 napig nem válaszolsz, csendben lekerül.
- **Napi pipa:** minden reggel megkérdezi, hogy tegnap este megvolt-e (**Igen / Nem**); a 14 pötty követi a napokat. Ha a következő napra még nincs mért érték (alvásminőség vagy energia 1–10, alvás hossza órában), ugyanazon a kártyán egy érintéssel megadhatod.
- **Eredmény:** a végén a kód számol, nem az AI: legalább 5 Igen és 5 Nem nap kell. Ha a két átlag alig tér el, „nincs különbség”; ha kevés az adat, azt mondja, és **Még 7 nap** is választható (egyszer). **Megtartom** beépíti, **Elengedem** lezárja.
- Az oldalon „Futó kísérlet” és „Lezárt kísérletek” (Megtartottad / Elengedted).

### Jóslat és mérleg
- **Új jóslat:** egy szakértő naponta legfeljebb egyet mond, egy mérhető értékről („< 6 óra alvás”), és megmondja, mikor derül ki („Holnapután reggel kiderül.”). Egyszerre legfeljebb 3 vár eldöntésre. Gombja nincs: ez közlés.
- **Eredmény:** másnap a kód méri meg, nem az AI: **Bejött** vagy **Nem jött be**, a mért értékkel („mért: 5,7 óra”) és a szakértő utolsó 5 jóslatának pöttyeivel. Ha egy feltételes jóslat feltétele nem következett be, vagy 3 napig nem lett mérés, **nem számít** (se találatnak, se tévedésnek).
- **Mérleg:** csak kiértékelt jóslatok számítanak. Százalék csak 10 kiértékelt jóslat után látszik, addig „5-ből 3”. Ha épp tanulási szünetet kértél, nem születik új jóslat és nem értékel ki egyet sem; a szünet után folytatja.

### Boop heti jóslata (2026-12-14)
- **Mit látsz hétfőn:** a Ma oldalon a Szakértők kártya „A héted jóslata” blokkal indul. Felül a **múlt hét**: a
  jóslat mondata, Bejött / Nem jött be, és amit a hét ténylegesen hozott (például „7,1 óra lett”). Alatta egy külön
  sor: **„Hasznos volt ez a jóslat?”** — Hasznos / Nem hasznos. Alul az **ezen a héten** jóslat nagy számmal
  (például „> 7 óra alvás · heti átlag”), a mondattal, „múlt héten 6,9” és „hétfő reggel kiderül”. Ha a héten több
  jóslat is van, „+1 heti jóslat a Szakértőknél”. Kedden már a szokásos napi kártya jön. Ha egy hét kevés adattal
  zárult, a Szakértők oldalon „kevés volt az adat, jövő hétfőn újra megnézem” áll mellette, amíg pótolható.
- **Mindig számot mond:** heti alvásátlag (óra), a heti edzésnapok száma (terem-edzés vagy sport, egy nap egyszer számít) vagy a heti átlagsúly, egy határral (alatta
  marad / fölötte lesz). A határ a múlt heti érték közelében van, hogy valóban kétesélyes legyen; mérőszámonként
  legfeljebb egy jóslat, hetente legfeljebb 3.
- **Kiértékelés:** a hét utáni hétfő reggel a kód méri meg, nem az AI. A határon pontosan rajta lenni nem
  találat. Kevés adatnál (alvás 4 éjszakánál, súly 2 mérésnél kevesebb) várakozik; ha a hét vége után 7 nappal sincs
  elég adat, „nem volt elég adat” lesz belőle, és **nem számít**.
- **„Hasznos volt?”:** a válaszod azonnal látszik, net nélkül is megmarad, és meggondolhatod (az utolsó számít). A
  következő heti jóslat készítésekor Boop látja az utolsó 8 megjelölt jóslatot: a hasznosnak jelölt témák felé
  hajlik, a nem hasznosakat nem ismétli.
- **A Szakértők oldalon:** a Jóslatok sor Boop heti jóslataival kezdődik („Boop · heti jóslat”), a lezártakon ott a
  „Hasznos volt?” sor; a Mérlegben Boop saját sora áll elöl. A régi, csak irányt mondó heti jóslatok nem látszanak és
  nem számítanak.
- **Pótlás kedden:** ha hétfőn nem készült számmal mondott jóslat, kedd reggel még egyszer próbálkozik.

## Hogyan működik
1. A szerver naponta egyszer kiválasztja a „legrégebben megnézett” véleményt, és megjegyzi, hogy ma ez a mai kérdés.
   Ezért ha válaszoltál, frissítés után sem jön helyette másik.
2. **Így van:** a vélemény bizonyossága kicsit nő (legfeljebb 85%-ig). **Már nem igaz:** a vélemény megszűnik.
   **Nem tudom:** nem változik semmi, csak 60 napig nem kérdezi újra.
3. A válaszod a következő éjszakai konzíliumnak is bizonyíték.

## Miért így
Azért kérdez, hogy jobban bízhass a szakértőkben: a téves vélemény egy kattintással kikerül. Egy kérdés naponta, hogy ne
legyen zaj (tulajdonosi döntés, 2026-12-10). Boop beszél, a szakértők forrásként jelennek meg, nem külön beszélgető
szereplőként.

## Beállítások
Nincs külön beállítás.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `character_claim` | a vélemények; új mező: mikor válaszoltál utoljára (`answered_at`) |
| `character_szakertok_day` | a nap egyetlen kártyája, hogy frissítés után is ugyanaz maradjon |
| `experiment` (`source = council`) | a kéthetes kísérlet: szakértő, mérőszám, várt irány, eredmény, döntésed |
| `experiment_day` | naponta egy Igen / Nem |
| `prediction` (`expert_key` kitöltve) | a szakértő jóslata: mérőszám, küszöb, feltétel, kiértékelés ideje, állapot (a „lejárt” sosem számít) |
| `prediction` (`expert_key` üres) | Boop heti jóslata: mérőszám, küszöb, múlt heti érték (`baseline_value`), kiértékelés ideje, állapot |
| `message_feedback` (`artifact_kind = prediction`) | a „Hasznos volt?” válaszod egy heti jóslatra (az utolsó számít) |

## Mi jön még
Egyelőre nincs tervezve több.

## Mi marad ki
Értesítés semmiről, ami itt születik (a telefon még nem kap szerverről értesítést); egyszerre több kísérlet; a Szkeptikus
külön megjelenése; a „Nem hasznos” mögé indoklás kérése.

## Amikor még kevés az adat
Kísérlet és jóslat csak akkor indul, ha az alvás, az alvásminőség vagy az energia két hétből legalább 4 napra megvan. Amíg ez nincs meg, a Szakértők sor utolsó kártyája megmondja: „a kísérlet és a jóslat adatra vár”, mutatja a legtöbb napot (például 2/4), és a reggeli kérdés kitöltésére visz. Amint megvan, ugyanez a kártya átvált: „Boop · holnap reggel érkezik — Az első kísérlet és jóslat úton van”, és megmondja, hogy reggel 6 óra körül egy szakértő javasol egy kéthetes kísérletet és tesz egy jóslatot (hajnali 5:40 előtt „ma reggel”). Így sosem marad üresen a sor, amíg nem fut kísérlet és nincs függő jóslat. Az oldal Kísérlet sorában ugyanez a kártya áll.
