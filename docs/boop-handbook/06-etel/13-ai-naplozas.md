---
cim: AI ételnaplózás a háttérben
szint: Funkció
terulet: Étel
allapot: Élesben
hol: [iPhone app, Háttérrendszer, AI]
szulo: 00-attekintes
szakasz: [B4]
osszefoglalo: Elmondod vagy lefényképezed, mit ettél; Boop a háttérben elemzi, értesít, ha kész, és a saját kamrádból és szokásaidból állítja össze a vázlatot.
---

## Mit csinál
- **Elküldöd, és mész tovább.** Leírás vagy fotó után a rögzítő azonnal bezárul („Köszi, elküldtem — szólok, ha kész.”). Nem kell a képernyőt nézned.
- **A Kaja oldalon kártya mutatja, hol tart:** *Boop elemzi* · *Kész · jóváhagyásra vár* · *Nem sikerült* · *A telefonon van*.
- **Szól, ha kész.** Az appban egy panel jelenik meg: „Kész a naplózás — megnézed?” (**Megnézem** / **Később**, egy felvételnél egyszer). Ha közben kiléptél, értesítést kapsz, és az értesítésre koppintva a Kaja oldalra jutsz. Ha csak később nyitod meg az appot, ott is jelez.
- **A te ételeidből párosít.** Boop a kamrádból, a receptjeidből és abból dolgozik, amit leggyakrabban eszel (például „kávé tejjel” a te szokásos kávéd lesz, nem egy általános). Amit egyszer kijavítasz, megjegyzi.
- **Bizonytalan tétel:** ha Boop nem biztos benne, a legvalószínűbbet teszi be, és a során ott van: „Nem vagyok biztos · koppints”. Koppintásra a „Melyik volt?” lapon a saját alternatíváid közül választasz. Amit választasz, megjegyzi — legközelebb ezzel kezdi.
- **Az adag:** amit mondasz, az számít (például „két szelet”); ha nem mondtad, a szokásos adagodat veszi („nálad szokásos 150 g”, legalább háromszori rögzítés után), különben becsül.
- Jóváhagyás nélkül semmi nem mentődik.

## Hogyan működik
1. A telefon elküldi a leírást vagy a fotót a szervernek, és kap egy azonosítót; ha a küldés megismétlődik, nem lesz belőle két elemzés.
2. A szerver az AI-jal megnézeti, milyen ételek vannak a leírásban, aztán maga ellenőrzi és párosítja őket a te kamrádhoz — így ugyanarra a mondatra mindig ugyanaz a válasz jön.
3. Amikor kész, a telefon lekéri a vázlatot (az app megnyitva figyeli), vagy értesítés érkezik.
4. A lassú szerver nem „nincs net”: az app külön jelzi, ha csak lassú a válasz, és újrapróbálja.
5. A kész elemzések hét napig maradnak meg, a fotó az elemzés után törlődik.

## Miért így
- Az AI sokszor lassú vagy változékony, ezért a háttérbe került, a párosítás pedig szabály-alapú és megjegyez (2026-12-08 döntések: *Bizonytalan tételnél okos tipp + csere*; *Értesítés és visszatéréskor jelzés*; *Az adag: szokásod + amit mondasz*).
- Az értesítés csak akkor érkezik meg, ha a szerveren az Apple-értesítés be van kapcsolva; addig az app megnyitásakor jelez.
