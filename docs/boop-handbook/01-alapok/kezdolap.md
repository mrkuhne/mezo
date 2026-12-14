---
cim: Kezdőlap — a tíz gömb köre
szint: Funkció
terulet: Alapok
allapot: Kihagyva
hol: [iPhone app]
szulo: 00-attekintes
szakasz: [Kezdőlap]
osszefoglalo: Az appot megnyitva tíz élő gömb fogad egy körben, alsó sáv nélkül; a közepén Boop gömbje a napi mondatával és a „Kérdezd Boopot” sorral; bármelyik gömb a saját szobájába visz, és egy lebegő „+” nyitja a rögzítést.
---

## Mit csinál
**2026-12-07 óta nem ez nyílik:** a négy fül Ma lapja váltotta (**[navigáció](navigacio)**). A kód megmaradt.

Az app megnyitásakor ez az első képernyő. Fent a **boop** felirat, középen **tíz élő gömb egy körben**, mögöttük
fotózott ködös hegygerinc, előtte lassan szálló köd.

| Gömb (felülről, az óra járása szerint) | Hova visz |
|---|---|
| **Nap** | A Nap szoba — alul saját sávval: **Ma** (a mai napod oldala) · **Napok** (az elmúlt 14 nap) · **Boop** |
| **Alvás** | Az alvás területe |
| **Étel** | Az Étel szoba (Ma · Receptek · Kamra · Hét) |
| **Edzés** | Az edzés területe |
| **Energia** | A közérzeted területe |
| **Rutin** | A Rutin szoba (lila gömb): négy füllel — Most · Hét · Terv · Kísérlet —, visszagombbal; a gömb a heti betartásodat mutatja (2026-11-28 óta) |
| **Súly** | A Súly területe — a súlytrend és a Rutin ütemének tartása (2026-11-24 óta) |
| **Forma** | Az összképed területe |
| **Pénz** | A Pénz területe |
| **Levél** | A reggeli posta területe |

Minden gömbben a mai száma áll, és annyira van tele, amennyi a szám (például az alvás 78). Ahol nincs mai adat,
„–” áll, sosem 0. Öt gömb nem a reggeli összefoglaló pontszámát mondja: a **Nap gömbje** azt mutatja, mennyire van
tele a napod a naptárad szerint; az **Étel gömb** a mai étkezéseid pontjainak átlagát; a **Pénz gömb** a heti
keretedből megmaradt részt százalékban (keret nélkül „–”, túlköltésnél 0); a **Súly gömb** azt, mennyire tartod az
Rutin tervezett ütemét; az új, lila **Rutin gömb** pedig a **heti betartásodat** százalékban (Rutin nélkül, vagy ha még
semmit nem lehetett megítélni, „–”). Amíg Boop a Formát még „tanulja”, csak a **Forma** gömbje áll „–”-on.

**Nincs alsó sáv** (2026-11-28 óta): a régi Ma · Rutin · Napló · Boop sáv és a plusz eltűnt, és a Boop alatti öt kis
ajtó (Étkezés · Víz · Súly · Check-in · Napló) is — mind az öt megvan a „Mit rögzítesz?” lapon. Helyette:

- **Középen Boop gömbje**, alatta a napi mondata és a **„KÉRDEZD BOOPOT”** felirat — erre (vagy a gömbre) koppintva
  Boop beszélgetése nyílik, visszagombbal a körre.
- A jobb alsó sarokban egy **lebegő üveg „+”** nyitja a gyors rögzítés lapját (lásd: *Gyors rögzítés*); a beszélgetésen
  eltűnik, egy szoba sávja fölé pedig följebb ül.

## Hogyan működik
1. Nyitáskor a gömbök **a ködből úsznak elő**, egymás után: először Boop, aztán körbe a tíz. A kisebb
   telefonokon a gömbök kicsit kisebbek, hogy a nevük elférjen.
2. Egy gömbre koppintva a kör **belezoomol abba a gömbbe** és átúszik a szoba oldalára; a háttér nem mozdul,
   csak elhalványul.
3. Visszalépéskor a terület elhalványul, és a kör visszaül a helyére.
4. Ha a telefonodon be van kapcsolva a **csökkentett mozgás**, mindhárom mozgásnak van álló változata: a képek
   egyszerűen átúsznak egymásba.
5. A gömbök számai a napi összefoglalóból jönnek, amit a kezdőlap tölt be és tart frissen; az Étel, a Pénz és a
   Súly gömbé a saját területük adatából (a mai étkezések, a heti keret, a súlytrend a Rutin ütemén, a heti betartás), amit a
   kezdőlap külön olvas — nyitáskor, az app előtérbe jöttekor, egy terület bezárásakor, és amikor egy étkezés, egy
   kiadás vagy egy mérés elmegy.
6. A gyors rögzítő lap „Edzés indítása” gombja bárhonnan ide hoz, és a kör megnyitja az Edzés szobát. Minden korábbi „menj oda” hivatkozás (Boop-kérdések, az Edzés „Rutin megnyitása”, a Súly „Rutin”, a Ma fal Rutin kártyái) most szobába visz. Egy korábban megjegyzett hely az első indításkor egyszer átfordul: Napló → Nap › Napok, Boop → beszélgetés, Rutin → Rutin szoba, minden más → a kör.

## Miért így
Egy képen látszik az egész életed, és egy koppintással bárhova eljutsz. A kör ugyanazt a munkát végzi, amire
korábban a Terv oldalon egy területrácsot terveztünk — így abból nem kell kettő, és a **Terv** végre azt
jelentheti, amit a neve mond: a te terved.

## Beállítások
Nincs saját beállítása. A csökkentett mozgást a telefon Kisegítő lehetőségei között kapcsolod.

## Mi jön még
- A Levél gömbje megépült (a reggeli posta); a Pénz gömbje a saját területével él, és 2026-11-24 óta számot is mond.
- A Rutin szoba 2026-11-28 óta saját füles szoba (lásd [Rutin](../04-terv/00-attekintes.md)).
