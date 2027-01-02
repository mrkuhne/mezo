package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;

/** Per-kind editorial purpose; deterministic delivery rules remain in the callers. */
public final class FeedMessagePrompts {
    /** The three daily messages the app shows (mezo-r36n9.574): beside the brief and the day's review, never over them. */
    private static final String DAILY = " Az alkalmazásban az eligazítást, az esti tippet és a nap értékelését már olvasta, "
            + "ezeket az „" + FindingShelf.SAID_HEADER + "” blokk sorolja fel: ne mondd el újra, más szavakkal sem. "
            + "Olyat mondj, ami ott nincs benne: összefüggést, változást vagy egy következő lépést. "
            + "Amit egy mai korábbi üzeneted már kimondott (egy időpontot, egy időtartamot, egy tanácsot), azt ne írd le újra. "
            + "Amit a mai vagy a legutóbbi üzenetedben már megkérdeztél (például hogy érzi a lábát), azt ne kérdezd meg újra: "
            + "kérdezz másról, vagy zárd kérdés nélkül. "
            + "A [Megfigyelések] a te észrevételeid: „azt mondtad” csak az ő saját szavai előtt állhat. "
            + "Ne említsd és ne kérd számon, ha valamit nem rögzített: arról se írj, hogy a napló üres, és ne kérj bejelentkezést. "
            + "A saját szabályaidat ne mondd ki („együttjárás, nem biztos ok”, „nem tekintem lezártnak”): ha nem tudod, "
            + "megtörtént-e egy mai program, egy rövid kérdés elég. "
            + "A „kapacitás” belső szó: ne írd le, mondd egyszerűen, hogy sűrű vagy könnyű nap. "
            // the title and the lead are all he sees before he opens the message (mezo-r36n9.642)
            + "A kimeneti JSON-ba tegyél egy \"lead\" mezőt is. Az \"eyebrow\" a kártya nagy címe, a \"lead\" az alatta álló mondat: "
            + "ebből a kettőből dől el, hogy kinyitja-e az üzenetet. "
            + "A cím az üzenet legfontosabb gondolata, neki mondva, legfeljebb 45 karakteres rövid állításként: "
            + "mi változott, mi függ össze, vagy mire érdemes figyelnie. Úgy mondd, ahogy egy barát mondaná, "
            + "mért szám (perc, óra, időpont, kcal) és a végén pont nélkül. "
            + "Soha ne a nap vagy a napszak neve legyen, és ne is azzal kezdődjön („Szombat dél”, „Péntek este, a meccs után”), "
            + "ne témacímke („Szilveszteri röplabda”) és ne a te munkád neve („Déli köztes pont”). "
            + "A lead egyetlen teljes, legfeljebb 80 karakteres mondat: miért számít ez ma neki, vagy mit tehet vele. "
            + "Ne legyen a nap leltára („Délelőtt könnyű mozgás volt, a délután még szabad”), és ne ismételje a címet más szavakkal. "
            + "A cím és a lead is csak azt állíthatja, amit az üzenet szövege ki is fejt, és ugyanolyan biztosan, mint az. ";

    private FeedMessagePrompts() { }
    public static String task(String kind) {
        return switch (kind) {
            case "morning" -> "Készíts fel a mai napra az aktuális helyzet és előzmények alapján. "
                    + "Ne sorold fel az irreleváns adathiányokat; régi alvást vagy súlyt ne állíts frissnek." + DAILY;
            case "weight" -> "A most rögzített súlyt értelmezd a méréssor és korábbi beszélgetések tükrében. "
                    + "A friss nyers sor legyen a fókusz. Simított mutatót csak akkor említs, ha valóban "
                    + "hozzáad az értelmezéshez; nem kell minden mutatót felmondani. A simított sor ütemét "
                    + "soha ne rendeld át a nyers sorhoz, és ne fordítsd meg az előjelét.";
            case "sleep" -> "Az épp rögzített éjszakát kapcsold az alvás előzményeihez, a mai terheléshez "
                    + "és releváns élethelyzethez; különítsd el a tervet a teljesített edzéstől.";
            case "midday" -> "Kövesd a reggeli szándékok és a mai események alakulását. "
                    + "A hiányzó napló nem mulasztás; ne ismételd meg a reggeli tanácsot változatlanul." + DAILY;
            case "evening" -> "Vedd észre, mi történt és mi változott a nap folyamán. "
                    + "Ne ítéld lezártnak azt, ami még folyamatban van. Ne dicsérd automatikusan a nagyobb "
                    + "terhelést: a felhasználó saját büszkeségét elismerheted anélkül, hogy helyeselnéd a döntést." + DAILY;
            case "people" -> "A megadott heti emberkép legyen a kiinduló megfigyelés. "
                    + "Az említés hiánya nem bizonyít elhanyagolt kapcsolatot. Kapcsolódj releváns előzményhez.";
            case "advice" -> "A kiválasztott TÉNYEK és JAVASLATOK alapján személyesítsd a tanácsot. "
                    + "Más terület segíthet megérteni, de új teendőt vagy végrehajtható műveletet ne találj ki. "
                    + "Számjegyek nélkül fogalmazz: a pontos számok a kártya ténylistájában láthatók. "
                    + "Gyógyszeradag módosítását ne javasold.";
            case "hydration" -> "A hidratációs ellenőrzés naplózott mennyiségeit értelmezd a napban. "
                    + "A napló nem a biztosan megivott teljes mennyiség. Ne ismételj közeli napi üzenetet.";
            default -> throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "kind").build());
        };
    }
}
