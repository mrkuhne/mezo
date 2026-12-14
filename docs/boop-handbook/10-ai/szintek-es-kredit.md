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
- **A kredit a fejlécben.** A Ma és a Napló tetején egy kis ikon és egy szám mutatja az egyenleget. Naplózáskor lassan,
  tizedenként pörög fel.
- **Keretem.** A számra koppintva látod a szintedet, a megújulás napját, az egyenleget egy gyűrűn a plafonhoz mérve,
  hogy mennyi maradt a havi keretekből, és hogy mit ér egy kredit. Itt lehet egy-egy extra Szakértők estéjét vagy éjszakai
  felismerést venni a mai napra.
- **Mélyebben.** A gyors modell válasza alatt egy „Mélyebben · 1” gomb ugyanazt a kérdést újra megválaszolja az okos
  modellel, ugyanazon a helyen.
- **Kis ikon a chatben** jelzi, ha egy választ az okos modell adott.
- **Kredit a naplózásért.** Például egy étkezés 0,2, egy edzés 0,3, egy alvás vagy check-in 0,1 kredit; naponta legfeljebb
  1,0 kredit gyűlik így. A teljes lista lent, a „Miért kapsz kreditet” részben.
- **Szintváltás és kreditcsomag** (40 kredit, 1 990 Ft) az App Store-on keresztül. Ez a rész kész, de rejtve van, amíg az
  App Store-beállítások el nem készülnek.
- **Free-ben** az AI-funkciók kreditből mennek: a gombon ott az ár (például „Kérdezd Boopot · 0,2 kredit”), és egy hét
  ingyenes Plus-próba is jár.

## Miért kapsz kreditet

| Mire | Mennyi | Naponta legfeljebb |
|---|---|---|
| Havi feltöltés Plusban | 15 kredit | havonta egyszer, a megújulás napján; legfeljebb 30-ig tölt |
| Havi feltöltés Próban | 50 kredit | havonta egyszer; legfeljebb 100-ig tölt |
| Rögzített étkezés | 0,2 | 4 étkezés (0,8) |
| Befejezett edzés vagy rögzített sport | 0,3 | 1 |
| Kézzel beírt alvás | 0,1 | 1 |
| Napi check-in | 0,1 | 1 |
| Naplóbejegyzés vagy hála-bejegyzés | 0,1 | 1 |
| Kreditcsomag vásárlása | 40 kredit | — |

Összesen naponta legfeljebb 1,0 kredit jár a naplózásért. Egy dolog csak egyszer ér kreditet: ha utólag javítod, nem jár
újra. Az órától magától érkező alvás nem ér kreditet, csak a kézzel beírt. A sorozatért járó jutalom (például 7 nap egymás
után) még nincs bekapcsolva. A Free szint nem kap havi feltöltést.

Ha egy fiók a hajnali feltöltés után lesz fizetős (vagy ajándék Pro), a havi feltöltést a szerver a következő
indulásakor vagy a következő hajnalon pótolja, és egy hónapban csak egyszer adja.

## Hogyan működik
1. A szerver minden fiókhoz tárol egy szintet és egy kreditegyenleget (tizedkreditben). Minden mozgás — havi feltöltés,
   naplózásért járó jutalom, vásárlás, költés, visszatérítés — egy sor a kreditnaplóban, és mindegyik csak egyszer
   történhet meg (egy ismételt kérés nem költ kétszer).
2. Egy AI-funkció használata előtt a szerver megnézi a szint keretét. Ha van még benne, ingyen megy. Ha elfogyott, és a
   gombon ott volt az ár, kreditből megy; ha nincs elég kredit, a telefon egy kis lapon mutatja, mennyibe kerülne és
   mennyi az egyenleg.
3. A havi feltöltés a megújulás napján jön, és csak a plafonig tölt (Plus: +15, plafon 30; Pro: +50, plafon 100).
   A kredit nem jár le.
4. Naplózáskor (étkezés, edzés, sport, kézi alvás, check-in, napló) a szerver a mentés után jóváírja a jutalmat; a
   telefon a következő frissítéskor pörgeti fel a számot.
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
- A reggeli/esti lánc jutalma a Szokások lánca után.
- Ha egy naplózott tételt 24 órán belül törölsz, a jutalom visszavonása.

## Mi marad ki
- Pontok, szintlépések, jelvények — a Szokások döntése szerint nincsenek.
- A gyors válaszok nincsenek korlátozva Plusban és Próban.
