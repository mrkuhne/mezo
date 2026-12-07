---
cim: Az alvás-szoba
szint: Funkció
terulet: Alvás
allapot: Élesben
hol: [iPhone app, Háttérrendszer]
szulo: 00-attekintes
szakasz: [S3, B2]
osszefoglalo: Az Alvás gömbre koppintva megnyílik egy teljes oldal az éjszakádról, a heti mélyalvásról és arról, mit tehetsz ma este.
---

## Mit csinál
A Ma oldalon az Alvás gömbre (vagy az idővonal egy alvás-állomására) koppintva megnyílik az alvás-szoba.
Ugyanazt a négy részes vázat követi, mint a többi szoba:

1. **A szint** — a fő szám (például „7ó 12p”), egy mondat Boop hangján, a hipnogram, és csempék: alvásidő (lefekvés–ébredés), mélyalvás, elalvás időpontja. Innen nyílik az *Az éjszakád* részletes lap is.
2. **A hét** — a mélyalvás percei az elmúlt 7 napon, oszlopokban, átlagvonallal.
3. **A napok mögötte** — a hét napjai egyenként, a mai felül.
4. **Mit tehetsz** — Boop javaslata és a teendők (például a lefekvés-kártya az emlékeztető kapcsolójával és Boop esti tippjével).

A Ma oldal reggeli részében az alvás a „Boop mondja” kártya kiemelt szavaival is megnyitható.

### Az új sötét kinézet (2026-12-07)
A szoba ma a Test fülről (az alvás-kártyáról) nyílik, és az új, sötét kinézetet viseli: felül lila, világító fejléc
az alvás-pontszám számlapjával (ugyanaz a számlap, mint a Ma oldalon), a fő mondattal és Boop mondatával; alatta egy háromállású váltó — **Ma · Hét ·
Előzmények**. A *Ma* az éjszaka kártyája („Az éjszaka részletei” gombbal), három szám (alvás, mély alvás, nyugalmi
pulzus), az éjszaka menete és az alvás terület ikonos gombjai egy kártyában (Lefekvés, Előzmények, Mi hat rá). A
*Hét* a mélyalvás hét oszlopa átlagvonallal, a heti átlag / legjobb / mai, és ami hatott rá. Az *Előzmények* a napok
listája, a mai felül. Alul mindig **Mit tehetsz**: az éjszaka és a mai este idővonala, a lefekvésnél Boop esti
tippjével és az emlékeztető gombjával. A jobb felső „i” elmagyarázza, hogyan számolódik az alvás-pontszám. A régi
oldal „Keresés” és „Beállítások” gombja (mindkettő csak „hamarosan” üzenetet adott) elmaradt. Az *Az éjszaka
részletei* lap is sötét: mély alvás és elalvás kártya, a szakaszok lila árnyalatokkal, a hét mélyalvása, Boop mondata.

## Hogyan működik
1. A telefon lekéri a háttérrendszertől a napi reggeli összefoglalót; ebben benne van a tegnap éjszaka, a heti mélyalvás-sor és a lefekvési cél.
2. A szoba ebből rajzol; amihez nincs adat, az a csempe egyszerűen nem jelenik meg (nem írunk ki 0-t).
3. Ha egy éjszaka időpontok nélkül van rögzítve, az alvásidő csempe megmarad, az időpontok helyén „–” áll.
4. Balról jobbra húzással visszalépsz a Ma oldalra.

## Miért így
- Minden szoba ugyanarra a vázra épül (ítélet → szint → a napok mögötte → teendők), hogy a Boop egy appnak érződjön, ne négy-ötnek (B2, tulajdonosi döntés 2026-11-11).
- Hiányzó adatra nem rajzolunk hamis nullát, mert az félrevezető.

## Beállítások
Nincs.

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `boop_brief` | A napi reggeli összefoglaló (benne az éjszaka és a heti sor), naponta egy |
| `sleep_log` | Az éjszakák, amelyekből az összefoglaló készül |

## Mi jön még
- B7–B8: alvásadósság és hosszabb távú alvás-következtetések megjelenhetnek a szobában.

## Mi marad ki
- Éjszakánkénti pulzusgörbe és HRV a szobában nincs.
- A webes alvásoldal rendszeresség- és hatékonyság-mutatói nincsenek átvéve.
