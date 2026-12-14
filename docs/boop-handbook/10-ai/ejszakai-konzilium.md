---
cim: Éjszakai konzílium és napi tanács
szint: Funkció
terulet: AI és memória
allapot: Részben kész
hol: [Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B0, B8]
osszefoglalo: A háttérben szakterületi „szakértők” éjjel átnézik az adataidat és egyeztetnek egymással — ma ez Boopban még nem látszik, B8-ban kicsi, napra szabott formában tér vissza.
---

## Mit csinál
A webes appból örökölt rendszer: hét szakterületi szakértő (például orvosi, edzői, táplálkozási, alvás, lelki), egy
**Szkeptikus** és egy levezető elnök. Céljuk egy „ki vagy te” dosszié építése: állítások rólad, bizonyossággal, előzménnyel.
Boopban **ma semmi nem jelenik meg belőle közvetlenül** — a csapatfal és a szakértői oldalak rejtve maradnak.

## Hogyan működik
1. **Éjjeli megfigyelés (02:50):** 47 szabály alapú érzékelő kiszámolja a jeleket, minden szakértő egy rövid AI-hívással
   megfigyelést ír a saját területéről.
2. **Napi tanács (21:00-tól, 15 percenként újrapróbálva):** a szakértők javaslatot tesznek, a Szkeptikus csak bizonyíték
   alapján megtartja, gyengíti vagy elveti, az elnök dönt. **2026-12-14 óta nincs külön vitakör**, amelyben a szakértők
   egymás javaslatára reagáltak: ennek az eredménye sehol nem jelent meg az appban, és éjszakánként kb. 17 AI-hívás volt.
   Visszakapcsolható egy beállítással.
3. **Heti konzílium (vasárnap 19:30)** ugyanígy, a lezárt hétre.
4. Egy körben korlátozott számú AI-hívás és adatlekérés engedélyezett, naponta is van plafon.

**B0 javítás (2026-11-11):** az éjjeli megfigyelés szeptember 23. óta szinte minden éjjel elbukott egy törölt, de
árván maradt beszélgetés miatt — ez javítva, 2026-11-11 éjjel már sikeres volt. A Szkeptikus gyakran „kifogyott a keretből”,
mert az adatlekéréseket is AI-hívásnak számolták; ezt szétválasztották, a kör kerete 14-ről 20-ra nőtt.
**Ami még nem jó (2026-11-12-i ellenőrzés):** a fő fiók esti napi tanácsa továbbra is elbukik, mert a Szkeptikus az
adatlekérési keretbe ütközik. Ezért *Részben kész*.

**Javítás (2026-12-10):** 30 nap alatt a tanácskozások 34/36-a üres volt. Az okok és a javítás:
- A tanács **prémium funkció lett**: alapból ki van kapcsolva, csak prémium fióknál fut (ma a te fiókod az). Eddig két
  szinte adat nélküli fiókon is lefutott minden éjjel, ott természetesen nem volt miről beszélni.
- A Szkeptikus keret-hibája miatt a te éjszakáid elbuktak (javítva ugyanaznap délben, külön jegyen).
- A szakértők **mindig a legfrissebb, legfeljebb 14 napos** megfigyelésekkel kezdenek. Eddig a legrégebbivel
  kezdtek, és egy hónapos lemaradásban voltak.
- A „7 napja nincs naplóbejegyzés” jelzés a Boop napi kérdéseit is beszámítja, így nem állítja többé, hogy abbahagytad.
- Hiányt csak annál jelez, aki korábban már rögzített: új vagy sosem használt fióknak nem mondja, hogy abbahagyta. A kímélő napokon felírt étkezés is rögzítettnek számít.
- Kihagyott kiegészítőt csak olyan napon számol, amikor legalább egyet kipipáltál; az étkezésként felírt kiegészítő (például a gombakávé) ilyenkor bevettnek számít.
- **A régi vélemények kiöregszenek:** éjszakánként legfeljebb 2 olyan véleményt, amely 60 napja nem változott, a szakértője
  újranéz a friss adatok alapján, és megtartja, gyengíti, átírja vagy visszavonja. Téged nem kérdez meg.

## Miért így
A kutatás szerint a rendszer gazdag, de túlépített, drága, és nem a „mit tegyek ma?” kérdésre válaszol. A döntés: Boopban
egy hang (Döntések naplója #5); a gépezet adatoldala újrahasznosítható a B8 kis, napra szabott tanácsához.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.character.observation.cron` | Az éjjeli megfigyelés ideje | minden nap 02:50 |
| `mezo.character.council.ready-at` | A napi tanács legkorábbi indulása | 21:00 |
| `mezo.character.council.max-attempts` | Hányszor próbálja újra a napi tanácsot | 3 |
| `mezo.character.council-budget.cycle-calls` | AI-hívások egy tanácskörben (B0-ban emelve) | 20 |
| `mezo.character.council-budget.total-daily-calls` | Napi összes AI-hívás plafonja | 120 |
| `mezo.character.council-debate.max-tool-calls` | Adatlekérések egy körben | 8 |
| `mezo.character.conference.cron` | A heti konzílium ideje | vasárnap 19:30 |
| `mezo.character.council.fresh-days` | Hány napnál régebbi megfigyelést hagy ki a tanács | 14 |
| `mezo.character.council.stale-claim-days` | Hány nap változatlanság után kerül egy vélemény újravizsgálatra | 60 |
| `mezo.character.council.stale-claims-per-night` | Éjszakánként hány régi véleményt néz újra (0 = ki) | 2 |
| Prémium jelölés a fiókon | Kinél fut az éjszakai tanács | alapból ki; a tulajdonosi fióknál be |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `character_observation` | A szakértők éjjeli megfigyelései |
| `character_claim` / `character_claim_revision` | Állítások rólad és azok változásai (visszavonhatóan); a `reviewed_at` mező, hogy mikor nézték újra utoljára |
| `app_user.premium` | Prémium fiók-e (csak ott fut a tanács) |
| `character_conference` | Napi/heti/havi konzíliumok menete és eredménye |
| `character_council_edition` | Napi tanács futása naponta (állapot, próbálkozások) |
| `character_council_quota` | A kör- és napi AI-keret felhasználása |
| `character_run` | Minden futás eredménye (siker/hiba) |

## Mi jön még
A konzílium véleményeit a Ma oldal Szakértők sora már kérdezi ([Szakértők a Ma oldalon](szakertok.md)).

**B8:** kicsi, napra szabott tanács, ami a javaslatok „miért?” sorait adja; a konzílium lekarcsúsítva arra, amit Boop mutat.

## Mi marad ki
A webes csapatfal, esti kiadás, csapat-chat, szakértői oldalak és az érzékelők átláthatósági felülete — Boopban kihagyva.
