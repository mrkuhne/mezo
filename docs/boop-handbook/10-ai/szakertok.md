---
cim: Szakértők a Ma oldalon
szint: Funkció
terulet: AI és memória
allapot: Részben kész
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B8]
osszefoglalo: A Ma oldalon egy Szakértők sor kérdez a rólad szóló véleményekről és kéthetes kísérletet javasol napi pipával — a jóslat még hátravan.
---

## Mit csinál
A Ma oldalon, Boop reggeli üzenete alatt van a **Szakértők** sor. Boop beszél, és megnevezi, melyik szakértő szerint igaz
valami rólad („Boop · a Táplálkozód szerint”). Mind a **hét szakértőnek** saját festett égboltja és saját fényes tárgya van.
- **Napi egy kérdés:** egy vélemény, amit a szakértők írtak rólad, három gombbal: **Így van · Már nem igaz · Nem tudom**.
  Utána „Rögzítve” látszik. Egy vélemény legfeljebb 60 naponta kerül elő újra, érzékeny vélemény sosem.
- **Ha nincs új hír:** „Hét szakértő figyel rád”, és hány véleményük van rólad; innen a teljes oldal egy gombnyomás.
- **Boop szakértői oldal:** a sor címére nyomva nyílik. Fent a hét szakértő, alatta a mérleg (egyelőre üres, amíg nincs
  kiértékelt jóslat), majd a **mostani véleményeik rólad**, mindegyiken Így van / Már nem igaz.
- Ha nincs prémium fiók, vagy a szakértők még nem írtak semmit, a sor el van rejtve.
- Kapcsolat nélkül is megnyomhatod: a válasz a telefonon marad, és később elmegy.

### Kéthetes kísérlet
- **Javaslat:** egy szakértő egyszerre egyetlen kísérletet javasol („Képernyő nélkül 22:30 után”), 14 napos próbaként, és megmondja, mit mérünk rajta. **Belevágok** vagy **Most nem**; ha 3 napig nem válaszolsz, csendben lekerül.
- **Napi pipa:** minden reggel megkérdezi, hogy tegnap este megvolt-e (**Igen / Nem**); a 14 pötty követi a napokat. Ha a következő napra még nincs mért érték (alvásminőség vagy energia 1–10, alvás hossza órában), ugyanazon a kártyán egy érintéssel megadhatod.
- **Eredmény:** a végén a kód számol, nem az AI: legalább 5 Igen és 5 Nem nap kell. Ha a két átlag alig tér el, „nincs különbség”; ha kevés az adat, azt mondja, és **Még 7 nap** is választható (egyszer). **Megtartom** beépíti, **Elengedem** lezárja.
- Az oldalon „Futó kísérlet” és „Lezárt kísérletek” (Megtartottad / Elengedted).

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

## Mi jön még
Jóslatok kódból pontozva, szakértőnkénti mérleggel (S3).

## Mi marad ki
Értesítés semmiről, ami itt születik; egyszerre több kísérlet; a Szkeptikus külön megjelenése.
