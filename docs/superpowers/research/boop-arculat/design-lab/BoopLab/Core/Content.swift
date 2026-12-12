import Foundation

// The content contract of the Lab: every block of the shipped Ma · Napló · Edzés · Test tabs, with the app's own
// preview-fixture values (see ../../TARTALOM-LELTAR.md). All five concepts render exactly this — nothing is added,
// nothing is left out. The values are invented preview data, not anybody's measurements.
// The fixed "today" is Saturday 12 December 2026, 09:41.

enum Sense { case load, recovery, neutral }

enum Fx {
    static let dateTitle = "Dec. 12., Szombat"
    static let dateLine = "december 12., szombat"
    static let dateShort = "2026. dec. 12."
    static let weekday = "szombat"
    static let dayOfYear = 346
    static let clock = "9:41"

    // MARK: Shell
    static let askBoop = "Kérdezd Boopot"
    static let askBoopHint = "Megnyitja a beszélgetést Booppal"
    static let captureLabel = "Rögzítés"
    static let mealChips = ["Fotó", "Szöveg", "Vonalkód", "Recept", "Kamra", "Ital"]
    static let mealGroup = "Étkezés"
    static let quickGroup = "Gyors rögzítés"
    static let quickDoors: [(title: String, sub: String)] = [
        ("Víz", "egy koppintás"), ("Kiegészítők", "bevettem"), ("Edzés indítása", "a mai terv szerint"),
        ("Sport", "röpi, futás, bármi"), ("Súly", "mérés felvétele"), ("Check-in", "fél perc"),
        ("Napló", "egy sor, bármikor"), ("Alvás", "éjszaka kézzel"),
    ]
    static let accountEyebrow = "Fiók"
    static let accountTitle = "A fiókod"
    static let accountKnowledge = "Mit tud rólam Boop"
    static let appearanceTitle = "Kinézet"
    static let appearanceOptions = ["Sötét", "Világos", "Rendszer szerint"]
    static let signOut = "Kijelentkezem"
    static let calendarLabel = "Naptár"
    static let calendarHint = "Nap választása"
    static let backToToday = "Vissza a mai napra"

    // MARK: Week (Monday 7 – Sunday 13 December; today is index 5)
    static let weekLetters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let weekNumbers = [7, 8, 9, 10, 11, 12, 13]
    static let todayIndex = 5

    // MARK: Ma — scores
    struct Score: Identifiable {
        let id: String, name: String, value: Int, caption: String
        let band: ClosedRange<Int>?, sense: Sense
        let headline: String, sentence: String
    }
    static let scores: [Score] = [
        Score(id: "terheles", name: "Terhelés", value: 34, caption: "Mai cél 20–40 %", band: 20...40, sense: .load,
              headline: "Lassan indul a nap", sentence: "Délutánra a séta behozza a célt."),
        Score(id: "regeneracio", name: "Regeneráció", value: 74, caption: "jó formában", band: nil, sense: .recovery,
              headline: "Elég jó reggel", sentence: "Az alvásod és a pulzusod rendben, az edzésnapot bírni fogod."),
        Score(id: "alvas", name: "Alvás", value: 78, caption: "7 ó 12 p", band: nil, sense: .neutral,
              headline: "Nyugodt éjszaka", sentence: "A mély alvásod a heti átlag fölött volt."),
    ]
    static let scoreNoData = "Nincs mai adat"
    static let sleepStages: [(name: String, minutes: Int)] = [("Mély", 88), ("REM", 96), ("Könnyű", 238), ("Ébren", 30)]

    // MARK: Ma — Boop's message
    static let boopEyebrow = "BOOP"
    static let boopTime = "ma 06:40"
    static let boopHeadline = "Elég jó reggel"
    static let boopLines = [
        "Jó reggelt! Hét órát meghaladó alvás után nyugodt napnak nézel elébe.",
        "A nyugalmi pulzusod a megszokott alatt van.",
        "Ma vállak és hát edzés van, 17:30-kor.",
    ]
    static var boopBody: String { boopLines.joined(separator: " ") }
    static let boopTalk = "Beszéljük meg"
    static let yesterdayTitle = "Boop a tegnapodról"
    static let yesterdayPreview = "Jó nap volt."
    static let yesterdayNarrative = [
        "Jó nap volt. Megvolt az edzés, és a tányér is rendben volt: a fehérje alig maradt el a céltól, a feldolgozatlan étel aránya a hét legjobbja.",
        "Egy dolog lóg ki: két napja fél egy után fekszel, és ma reggel ezt az energiád is mutatta. Ma este ez a legjobb befektetés.",
    ]
    static let yesterdayChips: [(text: String, win: Bool)] = [("Megvolt az edzés", true), ("Jó tányér", true), ("Késő lefekvés", false)]

    // MARK: Ma — weekly learning
    static let learnEyebrow = "Heti tanulás"
    static let learnRange = "nov. 30. – dec. 6."
    static let learnStep = "−30"
    static let learnUnit = "kcal"
    static let learnHeadline = "Az alapod 30 kcal-lal csökkent"
    static let learnOld = "2213"
    static let learnNew = "2183 kcal"
    static let learnDayLetters = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]
    static let learnGoodDays = [true, false, true, false, true, true, false]
    static let learnGoodLabel = "4 jó nap a hétből"
    static let learnNote = "Kedden szokatlanul keveset írtál fel. Hiányos volt?"
    static let learnOpen = "Megnézem"
    static let learnDismiss = "Rendben"

    // MARK: Ma — "A mai napod"
    static let dayTitle = "A mai napod"
    static let kajaLabel = "Kaja"
    static let kajaScore = "74 pont"
    static let kcalSoFar = 0
    static let kcalTarget = 2400
    static let macros: [(name: String, grams: Int, target: Int)] = [("Fehérje", 0, 150), ("Szénhidrát", 0, 260), ("Zsír", 0, 70)]
    static let sportLabel = "Sport"
    static let sessionTime = "17:30"
    static let sessionTitle = "Vállak és hát"
    static let sessionDetail = "5 gyakorlat · kb. 68 perc"
    static let start = "Indítás"
    static let done = "Kész"
    static let steps = 3240
    static let stepsGoal = 10_000
    static let stepsText = "3 240 lépés"
    static let healthLabel = "Egészség"
    static let healthCount = "9/9"
    static let healthWord = "normál"
    static let healthHeadline = "Minden a megszokott tartományban"
    static let healthSub = "9 mért érték, mind a szokásos sávodban"

    // MARK: Ma — habits
    static let habitsTitle = "Szokások"
    struct Chain { let name: String; let streak: Int; let habits: [(title: String, done: Bool)] }
    static let chains: [Chain] = [
        Chain(name: "Reggeli lánc", streak: 12, habits: [("Ébredés időben", true), ("Pohár víz", true), ("Mérlegelés", true),
                                                          ("Fehérjés reggeli", false), ("5 perc fény", false)]),
        Chain(name: "Esti lánc", streak: 4, habits: [("Koffein-határ 14:00", false), ("Képernyő le", false), ("Lefekvés időben", false)]),
    ]
    static let habitNext = "Most jön"
    static let habitDone = "Megvan"

    // MARK: Ma — Rutin
    static let rutinLabel = "Rutin"
    static let rutinWeek = "7. hét / 12"
    static let rutinTitle = "Őszi fogyás"
    static let rutinWeeks = 12
    static let rutinCurrent = 7
    static let weightNow = "84,1"
    static let weightUnit = "kg"
    static let weightGoal = "cél 82,0 kg"
    static let rutinFigures: [(value: String, label: String)] = [
        ("2 440", "kcal edzésnapon"), ("8 ó 6 p", "alvás · 22:09"), ("4×", "edzés a héten"),
    ]
    /// 56 daily trend points, oldest first, ending at 84,1 kg.
    static let weightTrend: [Double] = (0..<56).map { 86.9 - Double($0) * 0.051 }
    static let weightTarget = 82.0

    // MARK: Ma — experts
    static let expertsTitle = "Szakértők"
    static let expertLead = "Táplálkozó"
    static let expertLabel = "A Táplálkozód szerint"
    static let expertAnswer = "Válaszolok"
    static let expertsMore = "+6 további ma"
    static let expertsSheet = "Ma a szakértőktől"
    static let experts: [(name: String, claim: String)] = [
        ("Táplálkozó", "A hét közepén rendre kevesebb fehérjét eszel."),
        ("Edző", "A hét második felében erősebb vagy, mint hétfőn."),
        ("Szomnológus", "Hétvégén átlag másfél órával később fekszel le."),
        ("Pszichológus", "Edzés utáni estéken nyugodtabbnak írod magad."),
        ("Doki", "A pulzusod a nehéz hetek után két napig magasabb marad."),
        ("Drill", "A reggeli naplót a hét végén szoktad kihagyni."),
        ("Antropológus", "A barátokkal töltött esték után jobb kedvvel kelsz."),
    ]

    // MARK: Ma — timeline
    enum Kind { case sleep, checkin, meal, workout, bedtime }
    struct Moment: Identifiable {
        let id: Int, time: String, kind: Kind, title: String, detail: String, done: Bool
    }
    static let timelineTitle = "Idővonal"
    static let timeline: [Moment] = [
        Moment(id: 0, time: "23:05", kind: .sleep, title: "Alvás", detail: "7 ó 12 p · ébredés 06:17", done: true),
        Moment(id: 1, time: "08:00", kind: .checkin, title: "Reggeli check-in", detail: "Még hátravan", done: false),
        Moment(id: 2, time: "08:00", kind: .meal, title: "Zabkása gyümölccsel", detail: "420 kcal · 22 g fehérje", done: false),
        Moment(id: 3, time: "12:30", kind: .meal, title: "Csirkés rizs", detail: "650 kcal · 48 g fehérje", done: false),
        Moment(id: 4, time: "13:00", kind: .checkin, title: "Déli check-in", detail: "Még hátravan", done: false),
        Moment(id: 5, time: "17:30", kind: .workout, title: "Vállak és hát", detail: "68 perc · 5 gyakorlat", done: false),
        Moment(id: 6, time: "19:30", kind: .meal, title: "Lazac salátával", detail: "450 kcal · 38 g fehérje", done: false),
        Moment(id: 7, time: "21:30", kind: .checkin, title: "Esti zárás", detail: "Még hátravan", done: false),
        Moment(id: 8, time: "22:30", kind: .bedtime, title: "Lefekvés", detail: "Ma este ekkorra ágyban", done: false),
    ]
    static let timelineEmpty = "Ma még nem történt semmi."

    // MARK: Napló
    static let naploTitle = "Napló"
    /// Monday…Sunday: does the day have an entry.
    static let naploMarks = [true, true, true, true, true, false, false]
    static let fourEyebrow = "A nap négy bejelentkezése"
    static let fourOf = "/ 4 kész"
    static let fourOpenLine = "A délbeni bejelentkezés most nyitva"
    static let fourFill = "Most kitöltöm · Délben"
    static let fourHint = "Koppints egy kész bejelentkezésre a válaszaidért."
    static let fourNew = "Új bejelentkezés"
    enum SlotState { case missed, now, upcoming, done }
    struct Slot: Identifiable { let id: Int; let title: String; let state: SlotState; let sub: String }
    static let slots: [Slot] = [
        Slot(id: 0, title: "Reggel", state: .missed, sub: "kimaradt"),
        Slot(id: 1, title: "Délben", state: .now, sub: "most"),
        Slot(id: 2, title: "Délután", state: .upcoming, sub: "14:30 után"),
        Slot(id: 3, title: "Este", state: .upcoming, sub: "18:00-tól"),
    ]
    static let catchUp = "Pótlom"
    static let questions = ["Energia", "Hangulat", "Feszültség", "Test"]
    static let watchThen = "Az órád ekkor"
    static let watchCells: [(label: String, value: String)] = [("pulzus", "66"), ("HRV", "56"), ("lépés", "3 240"), ("alvás", "7 ó 12 p")]
    static let averageTitle = "A napod átlaga"
    static let averageOf = "/ 10 · napi átlag"
    /// Mean of the week's earlier energy answers in the fixture (7, 6, 5, 5, 4, 6, 7, 4, 3, 4, 8, 8).
    static let energyWeekAverage = 5.6
    static let manualTitle = "Kézi rögzítés"
    static let waterStart = 500
    static let waterTarget = "2,5 l"
    static let waterAdd = "+2 dl"
    static let caffeine = "Koffein", caffeineUnit = "csésze"
    static let alcohol = "Alkohol", alcoholUnit = "ital"
    static let supplements = "Kiegészítők", supplementsValue = "mai adagok"
    static let sportLog = "Sport rögzítése"
    static let journalTitle = "Mai bejegyzések"
    static let journalPlaceholder = "Mi történt ma?"
    static let journalSave = "Mentés"
    static let journalOtherDay = "Másik napra"
    static let journalEmpty = "Ma még nincs napló-sor."
    static let autoTitle = "Automatikus"
    static let autoRows: [(title: String, value: String, fraction: Double?, link: Bool)] = [
        ("Lépés", "3240 / 10 000", 0.324, false), ("Edzés", "tervezett", nil, true), ("Kardió", "0 perc", nil, false),
        ("Stressz", "nincs bejelentkezés", nil, false), ("Kaja-pontszám", "74 / 100", 0.74, false),
    ]
    static let saveFailed = "Most nem sikerült elmenteni — próbáld újra."

    /// Earlier days of the week, as the journal shows them when picked.
    struct PastDay {
        let checkins: [(slot: String, time: String, energy: Int)]
        let journal: String?
        let boop: String?
    }
    static let pastTitle = "Boop a napról"
    static let pastDays: [Int: PastDay] = [
        4: PastDay(checkins: [("Reggel", "07:10", 7), ("Délben", "12:10", 6), ("Délután", "16:10", 5)],
                   journal: "Jól ment a prezentáció, a röpi után kellemesen elfáradtam.",
                   boop: "Jó nap volt: a prezentáció sikerült, a fehérje és az edzés is megvolt. Délután leeresztettél, de estére összeszedted magad."),
        3: PastDay(checkins: [("Reggel", "08:10", 5), ("Délután", "15:10", 4)],
                   journal: "Fáradt voltam, a főzés fele kimaradt. Holnap folytatom.", boop: nil),
        2: PastDay(checkins: [("Reggel", "07:10", 6), ("Délben", "11:10", 7)], journal: nil, boop: nil),
        1: PastDay(checkins: [("Reggel", "07:10", 4), ("Délben", "12:10", 3), ("Délután", "16:10", 4)], journal: nil, boop: nil),
        0: PastDay(checkins: [("Reggel", "07:10", 8), ("Délben", "12:10", 8)], journal: "Hosszú séta, jó nap.", boop: nil),
    ]
    static let pastJournalEmpty = "Erre a napra nincs napló-sor."

    // MARK: Edzés
    static let edzesTitle = "Ma"
    static let gymSettings = "Mi van a termemben"
    enum DayMark { case done, planned, missed, rest }
    /// Monday…Sunday.
    static let gymWeek: [DayMark] = [.done, .done, .done, .done, .done, .planned, .rest]
    static let sportWeek: [DayMark] = [.done, .done, .rest, .rest, .done, .planned, .rest]
    /// What each day of the week holds (Monday…Sunday), for the day card of a picked day.
    static let weekGymNames = ["Hát", "Láb + kar", "Mell + bicepsz", "Bicepsz fókusz", "Tricepsz + core", "Vállak és hát", "Pihenőnap"]
    static func dayLine(_ index: Int) -> String {
        switch gymWeek[index] {
        case .done: "Megvolt"
        case .planned: "Tervezve"
        case .missed: "Kimaradt"
        case .rest: "Erre a napra nincs edzés tervezve."
        }
    }
    static func sportLine(_ index: Int) -> String? {
        switch sportWeek[index] {
        case .done: "Röplabda · megvolt"
        case .planned: "Röplabda · tervezve"
        default: nil
        }
    }
    static let dayMovement = "Aznapi mozgás"
    static let posterEyebrow = "Mai edzés"
    static let posterBadge = "3. hét · 1. nap"
    static let posterFocus = "Hát, váll, kar"
    static let posterFacts: [(value: String, label: String)] = [("17:30", "kezdés"), ("68 perc", "kb. hossz"), ("5", "gyakorlat")]
    static let otherDay = "Másik nap"
    static let otherDayNote = "A választott nap terve indul, a mai nap a héten nyitva marad — később ugyanitt megcsinálhatod."
    static let briefingTitle = "Eligazítás"
    static let briefingList = "A mai sor"
    static let resume = "Folytatom"
    static let seeResult = "Megnézem a mai eredményt"
    static let workoutDone = "Edzés megvolt"
    static let restDay = "Pihenőnap"
    struct Exercise: Identifiable {
        let id: Int, name: String, sets: Int, reps: String, last: String, target: String, why: String
    }
    static let exercises: [Exercise] = [
        Exercise(id: 0, name: "Weighted Pull-Up", sets: 4, reps: "6–10", last: "10 kg × 8", target: "12,5 kg × 8",
                 why: "Múlt héten 10 kg × 8 ment a tartomány tetején (RIR 2) → +2,5 kg."),
        Exercise(id: 1, name: "Barbell Row", sets: 3, reps: "8–12", last: "72,5 kg × 10", target: "75 kg × 10",
                 why: "Három hete emelkedik a legnehezebb szett → +2,5 kg."),
        Exercise(id: 2, name: "Cable Rear-Delt Fly", sets: 3, reps: "12–15", last: "12,5 kg × 12", target: "10 kg × 12",
                 why: "A jobb vállad két hete jelez → ma könnyítve megy."),
        Exercise(id: 3, name: "Incline DB Curl", sets: 3, reps: "10–14", last: "16 kg × 12", target: "16 kg × 13",
                 why: "A súly stabil, a tartomány alja megvan → +1 ismétlés."),
        Exercise(id: 4, name: "Lateral Raise", sets: 3, reps: "12–15", last: "10 kg × 14", target: "10 kg × 14",
                 why: "Tartjuk a súlyt, a technika még épül."),
    ]
    static var totalSets: Int { exercises.reduce(0) { $0 + $1.sets } }
    static let mezoLabel = "Mezociklus"
    static let mezoWeek = "3. hét / 8"
    static let mezoTitle = "Hypertrophy · Ősz"
    static let mezoSub = "5 napos · január 21.-ig"
    static let mezoLoads = [0.45, 0.72, 0.72, 1.0, 0.3, 0.72, 1.0, 1.0]
    static let mezoPhases = ["Alap", "Építés", "Építés", "Csúcs", "Pihenőhét", "Építés", "Csúcs", "Csúcs"]
    static let mezoCurrent = 3   // 1-based
    static let freeEyebrow = "Szabadon"
    static let freeCards: [(title: String, text: String, action: String)] = [
        ("Egyedi edzés", "Egy saját edzésed, a blokkon kívül.", "Választok"),
        ("Egyedi sport", "Futás, röplabda, bármi, amit mozogtál.", "Rögzítem"),
    ]
    static let weekTitle = "A heted"
    struct LoadGauge { let eyebrow: String; let status: String; let value: Int; let band: ClosedRange<Int>; let top: Int; let sense: Sense }
    static let loadGauges: [LoadGauge] = [
        LoadGauge(eyebrow: "Kardió terhelés", status: "Optimális", value: 1640, band: 1380...2243, top: 3030, sense: .load),
        LoadGauge(eyebrow: "Izom terhelés", status: "Alacsony", value: 1400, band: 1780...2893, top: 3910, sense: .load),
    ]
    static func bandCaption(_ g: LoadGauge) -> String { "Optimális sáv: \(g.band.lowerBound)–\(g.band.upperBound)" }
    static let sportWeekEyebrow = "Sport a héten"
    static let sportDone = 3, sportPlanned = 4
    static let sportOf = "/ 4 alkalom"
    static let sportRows: [(name: String, when: String, done: Bool)] = [
        ("Röplabda", "hétfő 18:00", true), ("Röplabda", "kedd 18:00", true), ("Röplabda", "tegnap 18:00", true), ("Röplabda", "ma 18:00", false),
    ]
    static let details = "Részletek"
    static let record = "Rögzítés"
    static let musclesTitle = "Izmok terhelése"
    static let legendGym = "terem", legendSport = "sport"
    /// level in percent; gym and sport in tenths of the bar.
    static let muscles: [(name: String, level: Int, gym: Int, sport: Int)] = [
        ("Mell", 70, 7, 0), ("Hát", 80, 8, 0), ("Váll", 100, 3, 7), ("Bicepsz", 50, 5, 0),
        ("Tricepsz", 45, 4, 0), ("Comb", 100, 4, 6), ("Far", 81, 5, 3), ("Törzs", 30, 0, 3),
    ]
    static let musclesEmpty = "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt."

    // MARK: Test
    static let testTitle = "Test"
    /// Monday…Sunday: was there a weigh-in.
    static let weighIns = [false, true, false, true, true, true, false]
    static let sleepEyebrow = "Alvás · tegnap éjjel"
    static let sleepLength = "7 ó 12 p"
    static let sleepTimes = "23:05 – 06:17"
    static let normal = "Normál tartomány"
    static let better = "A szokásosnál jobb"
    static let sleepScore = "78 pont"
    /// 14 nights in minutes, oldest first; nil = no measurement.
    static let nights: [Int?] = [397, 422, 444, 430, nil, 400, 427, 444, 425, 398, 403, 432, 444, 432]
    static let nightBand = 410...440
    static let weightEyebrow = "Súly"
    static let weightGoalLine = "Cél: 82 kg · fogyás"
    static let weightPace = "Trend · −0,3 kg / hét"
    static let weightToday = "Ma mérve: 84,5 kg"
    static let weightDelta = "+0,4 kg a trendhez"
    static let weightLeft = "Még 2,1 kg a célig"
    static let weigh = "Mérés"
    static let bodyEyebrow = "Testadatok és célok"
    static let baseLabel = "Napi alap"
    static let baseValue = "2 183"
    static let baseLine = "Tanult alap · mai keret 2 049 kcal"
    static let baseFoot = "alvásigény 8 ó 10 p"
    static let baseHistory: [Double] = [2371, 2371, 2340, 2318, 2318, 2290, 2262, 2262, 2240, 2213, 2213, 2183]
    static let open = "Megnyitom"
    static let watchEyebrow = "Egészségfigyelő"
    static let watchHeadline = "Minden a megszokott tartományban"
    static let watchSentence = "9 mért érték, mind a saját szokásos sávodban."

    struct Metric: Identifiable {
        let id: String, title: String, span: String, value: String, unit: String, status: String
        let series: [Double]
        var band: ClosedRange<Double> {
            let sorted = series.sorted()
            return sorted[sorted.count / 5]...sorted[sorted.count * 4 / 5]
        }
    }
    struct MetricGroup: Identifiable { let id: String; let title: String; let metrics: [Metric]; let empty: String }
    static let metricGroups: [MetricGroup] = [
        MetricGroup(id: "body", title: "Testösszetétel", metrics: [
            Metric(id: "fat", title: "Testzsír", span: "90 nap", value: "21,4", unit: "%", status: better,
                   series: [23.9, 23.6, 23.4, 23.1, 22.9, 22.6, 22.4, 22.1, 21.9, 21.7, 21.5, 21.4]),
            Metric(id: "lean", title: "Izomtömeg", span: "90 nap", value: "62,8", unit: "kg", status: normal,
                   series: [63.1, 63.0, 63.1, 62.9, 63.0, 62.9, 62.8, 62.9, 62.8, 62.7, 62.8, 62.8]),
        ], empty: "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg."),
        MetricGroup(id: "heart", title: "Szív és légzés", metrics: [
            Metric(id: "rhr", title: "Nyugalmi pulzus", span: "30 nap", value: "53", unit: "/perc", status: normal,
                   series: [52, 51, 51, 53, 55, 55, 54, 52, 52, 53, 55, 57, 57, 56, 54, 52, 53, 54, 55, 55, 53, 51, 51, 52, 54, 56, 57, 55, 54, 53]),
            Metric(id: "hrv", title: "HRV", span: "30 nap", value: "56", unit: "ms", status: better,
                   series: [49, 45, 46, 50, 53, 54, 51, 48, 47, 50, 55, 59, 60, 56, 51, 49, 49, 52, 55, 54, 50, 46, 44, 47, 52, 57, 58, 55, 52, 56]),
            Metric(id: "resp", title: "Légzésszám", span: "30 nap", value: "14,0", unit: "/perc", status: normal,
                   series: [13.9, 13.7, 13.7, 14.0, 14.3, 14.4, 14.2, 13.9, 13.8, 14.0, 14.4, 14.8, 14.8, 14.5, 14.2, 13.9, 14.0, 14.2, 14.4, 14.4, 14.1, 13.7, 13.6, 13.8, 14.2, 14.6, 14.7, 14.5, 14.2, 14.0]),
            Metric(id: "spo2", title: "Véroxigén", span: "30 nap", value: "97", unit: "%", status: normal,
                   series: [96.7, 96.3, 96.4, 96.8, 97.1, 97.2, 96.9, 96.6, 96.5, 96.8, 97.3, 97.7, 97.8, 97.4, 96.9, 96.7, 96.7, 97.0, 97.3, 97.2, 96.8, 96.4, 96.2, 96.5, 97.0, 97.5, 97.6, 97.3, 97.0, 96.8]),
        ], empty: "Az órád éjszakai mérései itt jelennek meg."),
        MetricGroup(id: "fitness", title: "Erőnlét és hőmérséklet", metrics: [
            Metric(id: "temp", title: "Csuklóhőmérséklet", span: "30 nap", value: "±0,0", unit: "°C", status: normal,
                   series: [36.02, 35.94, 35.96, 36.05, 36.13, 36.15, 36.09, 36.01, 35.98, 36.05, 36.17, 36.27, 36.28, 36.2, 36.09, 36.02, 36.03, 36.11, 36.17, 36.15, 36.06, 35.96, 35.92, 35.98, 36.1, 36.21, 36.24, 36.18, 36.09, 36.05]),
            Metric(id: "vo2", title: "VO₂max", span: "90 nap", value: "44", unit: "ml/kg/perc", status: better,
                   series: [43.1, 43.4, 43.2, 43.6, 43.5, 43.9, 43.7, 43.8, 44.0, 44.0]),
        ], empty: "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri."),
    ]

    // MARK: States (the app's own strings)
    struct StateCopy { let title: String; let text: String; let action: String? }
    static func stateCopy(_ tab: LabTab, _ state: LabDataState) -> StateCopy? {
        switch (tab, state) {
        case (_, .normal): nil
        case (.ma, .loading): StateCopy(title: "Betöltöm…", text: "A nap betöltése folyamatban", action: nil)
        case (.ma, .empty): StateCopy(title: "Még üres a napod", text: "Kösd össze az Egészséget és a naptárat, és holnap reggeltől én viszem a napodat.", action: "Összekötöm")
        case (.ma, .offline): StateCopy(title: "Most nem érem el az adataidat", text: "Amit ma rögzítettél, megvan. Amint visszajön a net, frissítem a reggeledet.", action: "Újra próbálom")
        case (.ma, .error): StateCopy(title: "Nem sikerült frissíteni", text: "Az utolsó frissítés közben hibát kaptam. Amit eddig behúztam, megvan; próbáljuk újra.", action: "Újra próbálom")
        case (.naplo, .loading): StateCopy(title: "Betöltés", text: "", action: nil)
        case (.naplo, .empty): StateCopy(title: "Ma még nincs napló-sor.", text: "", action: nil)
        case (.naplo, .offline): StateCopy(title: "Még nincs elküldve", text: "Amit most rögzítesz, a telefonon marad, amíg vissza nem jön a net.", action: nil)
        case (.naplo, .error): StateCopy(title: "Most nem sikerült elmenteni — próbáld újra.", text: "", action: "Újra")
        case (.edzes, .loading): StateCopy(title: "Betöltöm…", text: "Betöltöm a mai edzésedet.", action: nil)
        case (.edzes, .empty): StateCopy(title: "Ma nincs edzés", text: "Nincs futó mezociklusod, ami mára edzést tervezne.", action: "Rutin építése")
        case (.edzes, .offline), (.edzes, .error): StateCopy(title: "Most nem érem el", text: "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz.", action: nil)
        case (.test, .loading): StateCopy(title: "Betöltöm…", text: "Az Egészség adataidat olvasom.", action: nil)
        case (.test, .empty): StateCopy(title: "Nem látom az Egészség adataidat", text: "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve.", action: "Kapcsold össze")
        case (.test, .offline), (.test, .error): StateCopy(title: "A súlyodat most nem érem el.", text: "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e.", action: nil)
        }
    }
    static let edzesBuildTitle = "Építsd fel a Rutinod"
    static let edzesBuildText = "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben."
    /// Pages the shipped app pushes from these tabs but which are outside the four compared screens.
    static let outside = "Ez az oldal nem része az összehasonlításnak; a mostani alkalmazásban változatlanul megvan."
}
