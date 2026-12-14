# Mit tud ma Boop az emlékeiről?

2026-12-14 · Boop / Mezo · git `8137cdc25abdb029075288e4ed5db69c4d030d63`

A Boop tartósan épít tudást. A saját beszélgetésből három különböző dolog maradhat meg. A szöveg visszaolvasható, a kérdés és a válasz együtt kereshető emlék lehet, tartós személyes tényként pedig rendszerint a felhasználó döntése után jelenik meg. Más útvonalakon egy ismert személyről automatikusan is menthet tényt, és az éjszakai értékelő pozitív felhasználói jel után megerősített mintát emelhet be. Az elfogadás ezért nem az összes későbbi felidézés előfeltétele.

A fejlettebb részek a verziózott szemantikus keresés, a személyes modell és a mérési eszköztár (4/5). Az időbeliség, az ellentmondások, a kontroll és a skálázás korlátozottabb (2/5). A legfontosabb kutatási kérdés, hogy egy adott állítást mikor szabad jelenlegi, saját és felhasználható tényként kezelni.

## Ami a legtöbbet számít

- **Felidézés.** A régi beszélgetés, a napló és az összefoglaló együtt kereshető. A keresés összeveti a jelentést, a szövegegyezést és a kapcsolatokat. A legfeljebb 200 engedélyezett tény ettől függetlenül kerül a válasz hátterébe. Egy régi állítás így is versenyezhet egy újjal (F02, F03, F08).
- **Felejtés.** Az iPhone kombinált törlése üres kérést küld, miközben a szerver üzenetazonosítót kér. A kód alapján a művelet várhatóan meghiúsul. A „Felejtsd el mindent!” szöveges kérés az előző felhasználói fordulót célozza. Az idézett tiltást is felismeri (F04–F05).
- **Bizalom.** Az eredeti előzmény, az elutasított javaslat, a válaszmásolat, a keresési napló és a biztonsági mentés másként él tovább. A nyers rekordolvasás nem mindenhol követi a Tudástár szűrését. A 30 napos keresési takarítás aktív, beléptetett fiókokra fut (F06–F10, F19).
- **Növekedés.** A válasz előtt több modellkör és ismételt keresés lehet. Az ütemezett munkák sorban haladnak fiókról fiókra. A tényleges kapacitást ebből nem lehet megállapítani (F11–F14).

## Kutatási sorrend

Először a felejtés és a láthatóság jelentését érdemes összevetni a kutatással. Utána az időbeli változás, az alany és a forrás bizonyossága következik. A meglévő címkézett keresési minták, forrásazonosítók, döntések és pontbontások jó kiindulópontot adnak a méréshez (F17).

**Bizonyítékhatár.** 82 helyi teszt sikeres négy osztályból. A 12 helyzetnél részműveleteket vizsgáltam. Valós modellválaszt, készülékes törlést, üzemi adatot és válaszidőt nem mértem. A telepítési leírás OpenAI-alapú, az alapbeállítás Gemini és párhuzamos próbaüzem. Az audit dokumentációs munka, az alkalmazás változatlan.

[Részletes jelentés és bizonyítékjegyzék](MEMORY_ARCHITECTURE_AUDIT.md) · [Képességek](MEMORY_CAPABILITY_MATRIX.md) · [Kutatási kérdések](RESEARCH_INTEGRATION_MATRIX.md)
