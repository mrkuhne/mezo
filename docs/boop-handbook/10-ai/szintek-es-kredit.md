---
cim: Szintek és kredit
szint: Funkció
terulet: AI és memória
allapot: Részben kész
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B8]
osszefoglalo: Free, Plus és Pro szint saját kredittel — a láthatatlan dollárplafon helyett látható, hogy mennyi AI fér még bele, és kreditből bármi pótolható.
---

## Mit csinál
- **Három szint.** Free, Plus (6 990 Ft / hó) és Pro (16 990 Ft / hó). A naplózás, a tervek és a grafikonok minden
  szinten teljesek; a szintek abban különböznek, mennyit gondolkodik veled Boop.
- **Mély válasz keretben.** Plusban havi 60, Próban havi 250 mély válasz jár az okos modellen. Utána a chat korlátlanul
  megy tovább a gyors modellen, és egy kredit egy újabb mély választ ér.
- **A kredit a fejlécben.** A Ma és a Napló tetején egy kis ikon és egy szám mutatja az egyenleget. Reggel, a hajnali
  jóváírás után lassan, tizedenként pörög fel.
- **Keretem.** A számra koppintva látod a szintedet, a megújulás napját, az egyenleget egy gyűrűn a plafonhoz mérve,
  hogy mennyi maradt a havi keretekből, és hogy mit ér egy kredit. Itt lehet egy-egy extra Szakértők estéjét vagy éjszakai
  felismerést venni a mai napra. Alatta a **„Ma ennyit gyűjthetsz”** kártya mutatja, mi van már meg a mai tervedből
  (lánc, check-in, étel, edzés, tökéletes nap), mennyit ér, és mennyi jött tegnap; az **„A heted”** csík a hét
  tökéletes napjait és azt, hány kell még a heti jutalomhoz.
- **Mélyebben.** A gyors modell válasza alatt egy „Mélyebben · 1” gomb ugyanazt a kérdést újra megválaszolja az okos
  modellel, ugyanazon a helyen.
- **Kis ikon a chatben** jelzi, ha egy választ az okos modell adott.
- **Kredit a megtervezett napért.** Nem a naplózás ér kreditet, hanem az, ha megcsinálod, amit a napra terveztél: a
  reggeli és az esti láncot, a négy check-int, az étel célt (kalória és fehérje), a tervezett edzést. Egy nap legfeljebb
  1,0 kreditet ér, egy jó hét még 1,0-t. A teljes lista lent, a „Miért kapsz kreditet” részben.
- **Szintváltás és kreditcsomag** (40 kredit, 1 990 Ft) az App Store-on keresztül. Ez a rész kész, de rejtve van, amíg az
  App Store-beállítások el nem készülnek.
- **Free-ben** az AI-funkciók kreditből mennek: a gombon ott az ár (például „Kérdezd Boopot · 0,2 kredit”), és egy hét
  ingyenes Plus-próba is jár.

## Miért kapsz kreditet

| Mire | Mennyi | Mikor |
|---|---|---|
| Havi feltöltés Plusban | 15 kredit | havonta egyszer, a megújulás napján; legfeljebb 30-ig tölt |
| Havi feltöltés Próban | 50 kredit | havonta egyszer; legfeljebb 100-ig tölt |
| Reggeli lánc kész | 0,1 | naponta, ha van reggeli láncod |
| Esti lánc kész (lefekvésig) | 0,1 | naponta, ha van esti láncod |
| Mind a négy check-in megvan | 0,2 | naponta |
| Étel a célon: kalória ±10 %, és a fehérje eléri a célt | 0,2 | naponta, ha van napi célod |
| A tervezett edzés vagy sport megvolt | 0,2 | azokon a napokon, amikor volt tervezve |
| Tökéletes nap: minden megvan, ami a napra tervezve volt | +0,2 | naponta |
| Tökéletes hét: a napok legalább 80 %-a tökéletes (legalább 3 nap) | +1,0 | hetente, hétfőn |
| Kreditcsomag vásárlása | 40 kredit | — |

Egy nap így legfeljebb 1,0 kreditet ér. A kreditet a szerver hajnalban írja jóvá az előző napért (fél ötkor), és még
egyszer ránéz az azelőtti napra is, így egy késve rögzített check-in sem vész el. Amit egyszer jóváírt, azt nem veszi
vissza. Ami nem volt a napra tervezve (például nincs edzés aznap, vagy indokkal kihagytad), az nem számít bele, és nem is
ront a napon. A kímélő nap semleges: nem gyűjtesz, de nem is maradsz le semmiről, és a heti számításból is kimarad. Ha
aznap semmit nem rögzítettél ételből, az étel nem számít teljesítettnek. Maga a naplózás (például a kézzel beírt alvás)
nem ér külön kreditet, mert akkor jobban járnál kézzel, mint az automatikus adattal. A Free szint nem kap havi
feltöltést, de a megtervezett nap ott is hozza a kreditet.

Ha egy fiók a hajnali feltöltés után lesz fizetős (vagy ajándék Pro), a havi feltöltést a szerver a következő
indulásakor vagy a következő hajnalon pótolja, és egy hónapban csak egyszer adja.

## Hogyan működik
1. A szerver minden fiókhoz tárol egy szintet és egy kreditegyenleget (tizedkreditben). Minden mozgás — havi feltöltés,
   a megtervezett napért járó jutalom, vásárlás, költés, visszatérítés — egy sor a kreditnaplóban, és mindegyik csak egyszer
   történhet meg (egy ismételt kérés nem költ kétszer).
2. Egy AI-funkció használata előtt a szerver megnézi a szint keretét. Ha van még benne, ingyen megy. Ha elfogyott, és a
   gombon ott volt az ár, kreditből megy; ha nincs elég kredit, a telefon egy kis lapon mutatja, mennyibe kerülne és
   mennyi az egyenleg.
3. A havi feltöltés a megújulás napján jön, és csak a plafonig tölt (Plus: +15, plafon 30; Pro: +50, plafon 100).
   A kredit nem jár le.
4. Hajnali fél ötkor a szerver minden fiókra megnézi a tegnapi és a tegnapelőtti napot: a Szokások láncait, a négy
   check-int, az Évad napi ítéletét (étel, tervezett edzés, kímélő nap), és tételenként jóváírja, ami megvolt; hétfőn (és kedden még
   egyszer, hogy a vasárnap késve beírt dolgok is számítsanak) a múlt hetet is. Az új szabály szerint az első jóváírt nap 2026. december 15. Ugyanaz a tétel soha nem jár kétszer. A Keretem napi kártyája ugyanezt a számolást mutatja a mai
   napra, élőben; a telefon a következő frissítéskor pörgeti fel a számot.
5. Vásárláskor a telefon az App Store-tól kapott, aláírt igazolást elküldi a szervernek. A szerver Apple tanúsítványával
   ellenőrzi, és csak utána ír jóvá; az App Store a megújulásokról és visszatérítésekről magától is szól a szervernek.
   Visszatérített kreditcsomagnál az egyenleg csökken, ami nem fér bele, az tartozásként marad.
6. A régi, felhasználónkénti 30 dolláros keret helyett szintenkénti vészfék véd egy elszabadult költés ellen
   (Free 5, Plus 25, Pro 60 dollár / 30 nap); ez normál használatnál soha nem szólal meg.

## Miért így
A tulajdonos döntése (2026-12-14): a láthatatlan dollárplafon a hónap közepén szó nélkül lekapcsolta az AI-t. Helyette
látható keretek és saját kredit kell, hogy mindenki tudja, mennyi fér még bele, és bármi pótolható legyen. Részletek a
Döntések naplóban („Fizetős szintek és saját kredit a láthatatlan dollárplafon helyett”). Amíg az árusítás nem indul,
mindenki ajándék Pro szinten van; a mostani három fiók utána is az marad.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `MEZO_CREDIT_GATING_ENABLED` | A szintek kereteinek érvényesítése | be (élesben 2026-12-14 óta) |
| `MEZO_CREDIT_STORE_ENABLED` | A szintváltás és a kreditvásárlás megjelenik az appban | ki (az App Store-beállításokig) |
| `MEZO_CREDIT_DEFAULT_TIER` | Milyen szinten indul egy új fiók | Pro (élesítéskor Free) |
| `MEZO_LLM_BUDGET_TIER_FUSE_ENABLED` | A szintenkénti vészfék a régi 30 dolláros keret helyett | be |
| `mezo.credit.reward-cron` | Mikor írja jóvá a szerver a megtervezett nap kreditjét | 04:20 (budapesti idő) |
| `MEZO_CREDIT_APPLE_APP_ID` | Az app App Store-azonosítója a vásárlások ellenőrzéséhez | üres (az App Store-beállításokkal jön) |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `credit_account` | Fiókonként a szint, az egyenleg, a tartozás, a megújulás napja és az App Store-előfizetés adatai |
| `credit_ledger` | Minden kreditmozgás egy sora (feltöltés, jutalom, vásárlás, költés, visszatérítés) |
| `feature_usage` | Ki melyik AI-funkciót mikor használta, a havi és napi keretek számolásához |

## Mi jön még
- Az App Store-beállítások után: próbavásárlás a telefonon, majd az árusítás bekapcsolása (az új fiókok Free-ben
  indulnak, a Plus-próbával).
- Sorozatért járó jutalom (például több tökéletes hét egymás után) — még nincs eldöntve.

## Mi marad ki
- Pontok, szintlépések, jelvények — a Szokások döntése szerint nincsenek.
- A gyors válaszok nincsenek korlátozva Plusban és Próban.
