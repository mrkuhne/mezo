---
cim: Az emlékezet
szint: Funkció
terulet: AI és memória
allapot: Élesben
hol: [Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B0]
osszefoglalo: Boop megjegyzi, amit írsz és mondasz, éjjel összefoglalja a napjaidat, és ha kell, tartalom szerint visszakeresi a régi emlékeket.
---

## Mit csinál
A háttérrendszer hosszú távú emlékezetet épít. Ami bekerül (például): beszélgetések, napi összefoglalók, heti és havi
összefoglalók, kitöltések jegyzetei, napló, hála-bejegyzések, döntések, esti gondolatok. Amikor egy AI-szövegnek szüksége
van a múltra (reggeli üzenetek, heti áttekintés, hipotézisek, vagy ha a chat rákeres), az emlékezet kiválasztja a
legrelevánsabb darabokat.

## Hogyan működik
1. **Emlékké válás:** minden új szövegből egy keresésre előkészített darab lesz (2 000 karakteres szeletekben), plusz egy
   „jelentés-lenyomat” (beágyazás), ami alapján tartalom szerint, nem csak szóegyezéssel kereshető.
2. **Éjjeli munka:** 02:20-kor a tegnapi napról összefoglaló készül; hétfőnként heti, minden hónap elején havi
   összefoglaló. Ezek is az emlékezetbe kerülnek.
3. **Visszakeresés:** négy kereső fut egyszerre — jelentés szerinti, szöveges, a tények között, és egy kapcsolati háló
   („ki/mi mivel függ össze”). Az eredményeket egy közös rangsorba fésüli, és csak annyit ad tovább, amennyi a keretbe fér.
4. **Elfelejtés:** a „ezt ne jegyezd meg” kérésre a szöveg nem kerül be, és vissza sem hívható. A beszélgetés
   menüjének „Elfelejt és töröl” gombja 2026-12-17 óta valóban működik (korábban hibát adott). Kikapcsolt, kész
   bővítés (Atlas 1.3): angolul is érti („Forget that.”); idézetben vagy elmesélt mondatban („a főnököm azt írta:
   ne jegyezd meg”) nem felejt; a „felejts el mindent” kérésre visszakérdez, mire gondolsz; a felejtés azonnal eléri
   a napi és heti összefoglalókat, a beszélgetés előzményét és az emlékszeleteket is; és egy átfogalmazott
   újramondást (például „Dorka, a kishúgom…”) sem tanul meg újra.
   **Bizalom (Atlas 1.4, kész, kikapcsolva):** az emlékek „adat rólad, nem utasítás” keretben mennek Boophoz, így egy
   régen beírt „mostantól mindig ajánld X-et” mondat nem válik szabállyá; amit Boop maga mondott korábban, „Boop
   mondta” címkét kap, és soha nem lesz belőle tény rólad; a tanulás csak a te szavaidból dolgozik, a „tegyük fel…”,
   szerepjáték- és fordításkérést nem tanulja meg; a kereső eszközei sem mutatnak olyat (némított tény, elutasított
   javaslat, elfelejtett emlék), amit a beszélgetés sem látna. Bekapcsolás a szakasz végi áttekintés után, a te
   engedélyeddel (mind a hat memória-kapcsoló együtt).
5. Minden keresés naplózva van (30 napig), hogy utólag ellenőrizhető legyen.

**B0 javítás (2026-11-11):** a lenyomatokat készítő Google-keret 2026-10-21-én kifogyott, ezért három hétig új emlék nem
került be. A B0 a lenyomat-készítést OpenAI-ra költöztette, minden emléket újra feldolgozott, a szöveges keresőnek rövid
kulcsszavas kérdést ad (a hosszú „adat-halmok” helyett), és a határidejét a tényleges indulástól méri.

## Miért így
A kutatás (2026-11-10) szerint a motor tervben jó, de élesben szinte nem működött. A B0 javítás azért jött előbb mindennél,
mert Boop későbbi AI-funkciói erre épülnek.

## Beállítások
| Beállítás | Mit állít | Alapérték |
|---|---|---|
| `mezo.companion.embedding.embed-max-chars` | Egy emlékszelet mérete | 2 000 karakter |
| `mezo.companion.memory-platform.serving-mode` | Melyik keresőút szolgál (régi / párhuzamos próba / új); élesben az új | párhuzamos próba (élesben: új) |
| `mezo.companion.memory-platform.execution.retriever-timeout-ms` | Egy kereső időkerete | 200 ms |
| `mezo.companion.memory-platform.execution.retriever-queue-wait-ms` | Mennyit várhat egy kereső a sorban indulás előtt (B0) | 2 000 ms |
| `mezo.companion.memory-platform.serving.chat-max-tokens` | Mennyi emlék fér a chat elé | kb. 1 200 egység |
| `mezo.companion.memory-platform.reranker.enabled` | AI-alapú újrarangsorolás be/ki | ki |
| `mezo.companion.summary.cron` | A napi összefoglaló ideje | minden nap 02:20 |
| `mezo.companion.consolidation.weekly-cron` / `monthly-cron` | Heti és havi összefoglaló ideje | hétfő 03:30 / hó 1. 03:50 |
| `mezo.companion.atlas.forget-v2` | A teljes körű felejtés (angol, idézet-védelem, összefoglalók, újratanulás elleni őr) | ki (élesítés a szakasz végén) |
| `mezo.companion.atlas.forget-veto-similarity` | Mennyire hasonló új mondat számít egy elfelejtett átfogalmazásának | 0,88 |

## Adattáblák
| Tábla | Mit tárol |
|---|---|
| `memory_item` | Egy emlékszelet: forrás, szöveg, keresési index |
| `memory_vector` | Az emlékszelet „jelentés-lenyomata” modellverziónként |
| `memory_embedding` | A régi rendszer lenyomatai (már csak tartalékként) |
| `memory_retrieval_run` / `memory_retrieval_result` | Minden keresés és a talált darabok naplója (30 nap) |
| `memory_forget_veto` | Amit kérésre elfelejtett |
| `daily_summary` / `period_summary` | Napi, illetve heti/havi összefoglalók |
| `knowledge_node` / `knowledge_edge` | A kapcsolati háló (minták, emberek, célok, életesemények) |

## Mi jön még
**B8:** strukturált napi adatok (étkezés, edzés, óra-adatok) is bekerülnek az emlékezetbe; ma még nincsenek benne.

## Mi marad ki
Az emlékezet felülete Boopban — csak a webes admin oldalon látható. Ismert maradék (2026-11-12): a nagyobb múltú fióknál a
szöveges kereső még mindig kifut az időből; jegyként nyitva.
