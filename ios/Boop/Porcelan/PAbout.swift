/// What a card is for: one short, quiet line on the cards of the five tabs whose name alone does not say what they give
/// (owner, 2026-12-31: „hiányoznak a feliratok a kártyákról … mi miért jó és mire való", then „ilyesmiket szeretnék
/// mindenhol, ahol releváns lehet"). Every line of the app stands here, so they read as one voice.
///
/// The rules (`docs/IZLES.md`): Atlas says it, in one sentence, two only where the data needs explaining; a fact, not a
/// slogan; never a state, a number of his or the card's name again. A card that already says it all gets no line.
enum PAbout {
    // MARK: Ma

    static func scores(isToday: Bool) -> String {
        "Mennyi terhelést kapott \(isToday ? "ma" : "aznap") a tested, mennyire pihented ki magad, és milyen volt az éjszakád."
    }
    static let habitsEmpty = "Három pici lépés egymás után. Kb. 3 perc alatt összerakjuk."
    /// A heted on Ma: with questions waiting it also says what his answer is for.
    static func week(asks: Bool) -> String {
        "Összeszedtem, mit mutat rólad a múlt heted." + (asks ? " Amire igent mondasz, arra építek tovább." : "")
    }
    static let weeklyLearning = "Az evésedből és a súlyodból számolom, mennyit égetsz valójában. Ehhez igazítom a napi kereted."
    static let experts = "Kis próbákat javasolnak a szokásaidhoz, és utána megmérjük, beváltak-e."
    /// The card that builds a Rutin, on Ma and on Edzés: what he gives, what he gets, for how long (the wizard's 4–8 weeks).
    static let rutin = "Megadod a célod, és 4–8 hétre összerakom hozzá az edzéseidet, a napi kalóriádat és az alvásodat."
    static let rutinHalfDone = "Ott folytatod, ahol abbahagytad."
    static let rutinEnded = "Az előzőből kitöltöm az újat, csak át kell nézned."

    // MARK: Étel

    /// The three readings differ in what they count (`PEtelScorePage.how`, `PEtelQualityPage`, `PEtelGlucosePage.how`).
    static let foodReadings = "A pontszám az egész napodat értékeli, a minőség csak a jó dolgokat számolja. A vércukorhatás becslés az ételeidből."
    static let foodSearch = "Receptek, ételek és a kamrád egy helyen. Amit megtalálsz, egy érintéssel rögzíted."
    /// The two small doors: two lines each on the smallest iPhone.
    static let recipes = "Amiket főzni szoktál"
    static let pantry = "Az elmentett ételeid"
    static let foodGoals = "Miből kell még, és miből volt már elég: a korodhoz, a súlyodhoz és az edzésnapjaidhoz igazítva."
    static let foodFactors = "Innen látod, mi emelte és mi rontotta a nap pontszámát."
    /// The two lines that speak of the day's score stand only when there is one.
    static func withScore(_ line: String, locked: Bool, score: Int?) -> String? { !locked && score != nil ? line : nil }
    static let weekMenu = "A receptjeidből, a napi kalóriádhoz igazítva"
    static let shoppingList = "Az összeadott hozzávalók, a bolt polcai szerint"

    // MARK: Napló

    /// The morning answers move Regeneráció by ten points at most (`ScoreInfoSheet`).
    static let checkIns = "Napi négy rövid bejelentkezés arról, hogy vagy. A reggeli a regenerációdba is beleszámít."
    static let dayAverages = "A bejelentkezéseidből. A nyíl az előző hét napodhoz hasonlít."
    /// The line explains the arrow: without one to read (no check-ins in the week before) there is nothing to explain.
    static func averages(hasTrend: Bool) -> String? { hasTrend ? dayAverages : nil }
    static let weekDoor = "Számok, tanulságok és pár kérdés a múlt hetedről."
    static let collected = "Ezeket nem kell beírnod: a méréseidből és a bejegyzéseidből gyűlnek."

    // MARK: Edzés

    /// The two doors; also their VoiceOver hints. Short: side by side each has two lines on the smallest iPhone.
    static let customWorkout = "Saját edzés a terveden kívül"
    static let customSport = "Futás, röplabda, bármi más"
    /// The owner's own message (2026-12-31), reworded.
    static let weekLoad = "Ennyi terhelést kaptak a héten az izmaid és a szervezeted a mozgásaidtól. "
        + "Segít megérteni, miért érzed magad frissnek vagy fáradtnak, és megtervezni a következő edzésed."
    static let muscles = "Így látod, melyik izmod pihent már ki, és melyik kér még időt."
    /// Only over rows that know the recovery: without it they show the week's load, which says nothing of rest.
    static func musclesCard(fromRecovery: Bool, hasRows: Bool) -> String? { fromRecovery && hasRows ? muscles : nil }

    // MARK: Test

    static let health = "A méréseidet a saját szokásos sávodhoz hasonlítom, így hamar kiderül, ha valami eltér."
    static func sleep(band: Bool) -> String {
        "Felül a legutóbbi éjszakád, alatta az elmúlt két hét." + (band ? " A halvány sáv a szokásos hosszod." : "")
    }
    /// It names last night above the bars, so it stands only when both are there, and only on today.
    static func sleepCard(isToday: Bool, hasLastNight: Bool, hasBars: Bool, band: Bool) -> String? {
        isToday && hasLastNight && hasBars ? sleep(band: band) : nil
    }
    static let weight = "Ez a trended: kiszűröm a napi ingadozást, hogy lásd, merre tartasz valójában."
    static let bodyData = "A napi alapodból számolom, mennyit ehetsz egy nap."
    /// The metric groups by id (`testGroups`).
    static func metrics(_ id: String) -> String? {
        switch id {
        case "comp": "Zsír vagy izom: innen látod, mi változik a súlyod mögött."
        case "heart": "Az órád éjszakai mérései. Ha eltérnek a szokásostól, a tested pihenést kérhet."
        case "other": "A VO₂max az állóképességed mércéje, a csuklóhőmérséklet azt mutatja, mennyire tért el az éjszakád a szokásostól."
        default: nil
        }
    }
}
