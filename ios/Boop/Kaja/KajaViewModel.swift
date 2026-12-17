import SwiftUI
import BoopCore
import BoopDesign

// The Kaja page's view model (mezo-r36n9.288.8): the server's `KajaDay` turned into what the cards draw — Hungarian
// names, glyphs and colours per contributor and goal. No number is invented here: a missing value stays nil.

enum KajaHue {
    static let water = Color(red: 0.36, green: 0.70, blue: 0.98)
}

struct KVFactor: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let icon: String
    let name: String
    let points: Double     // signed: + adds, − takes
    let max: Double
    let note: String
    let mealIds: [UUID]
    let isLimit: Bool
    /// false: the server sent nothing for it today — the row stays listed (owner 2026-12-08: „legyenek ott mindig").
    var hasData = true

    init(_ c: KajaContributor) {
        key = c.key
        let t = KVFactor.table[c.key] ?? (c.key, "circle.fill", false)
        name = t.0
        icon = t.1
        isLimit = t.2 || c.sign < 0
        points = Double(c.sign) * c.points
        max = c.max
        note = c.valueText
        mealIds = c.mealIds
    }

    /// A factor the day has no data for yet: listed, zero points, no bar.
    init(missing key: String) {
        self.key = key
        let t = KVFactor.table[key] ?? (key, "circle.fill", false)
        name = t.0; icon = t.1; isLimit = t.2
        points = 0; max = 0; note = "Ehhez a naphoz még nincs adat."; mealIds = []; hasData = false
    }

    /// Every factor in list order: what lifts first, then the limits. `sensitivity` only when the server sends it
    /// (it exists only for someone with a recorded sensitivity).
    static let order = ["fiber", "plants", "legumes", "unprocessed", "protein", "protein-spread", "post-workout",
                        "macro-balance", "water", "regularity", "veg-fruit", "wholegrain", "omega3", "micros",
                        "sugar", "salt", "satfat", "upf", "glucose-spike", "late-eating", "alcohol",
                        "processed-meat", "fried"]

    /// The server's factors by weight, then every listed factor it did not send.
    static func all(_ sent: [KVFactor]) -> [KVFactor] {
        let have = Set(sent.map(\.key))
        return sent.sorted { abs($0.points) > abs($1.points) } + order.filter { !have.contains($0) }.map { KVFactor(missing: $0) }
    }

    /// key → (name, glyph, is a limit)
    static let table: [String: (String, String, Bool)] = [
        "fiber": ("Rost", "leaf.fill", false),
        "plants": ("Növényi változatosság", "square.grid.3x3.fill", false),
        "legumes": ("Hüvelyes, olajos mag", "circle.hexagongrid.fill", false),
        "unprocessed": ("Feldolgozatlan étel", "sparkles", false),
        "protein": ("Fehérje", "fork.knife", false),
        "protein-spread": ("Fehérje elosztva", "square.split.3x1.fill", false),
        "post-workout": ("Edzés utáni evés", "figure.strengthtraining.traditional", false),
        "macro-balance": ("Makró-egyensúly", "chart.pie.fill", false),
        "water": ("Víz", "drop.fill", false),
        "regularity": ("Rendszeresség", "clock.fill", false),
        "veg-fruit": ("Zöldség és gyümölcs", "carrot.fill", false),
        "wholegrain": ("Teljes kiőrlésű gabona", "laurel.leading", false),
        "omega3": ("Omega-3", "fish.fill", false),
        "micros": ("Vitaminok, ásványi anyagok", "pills.fill", false),
        "sugar": ("Cukor", "birthday.cake.fill", true),
        "salt": ("Só", "aqi.medium", true),
        "satfat": ("Telített zsír", "drop.triangle.fill", true),
        "upf": ("Ultra-feldolgozott étel", "shippingbox.fill", true),
        "glucose-spike": ("Vércukor-kiugrás", "waveform.path.ecg", true),
        "late-eating": ("Késői evés", "moon.fill", true),
        "alcohol": ("Alkohol", "wineglass.fill", true),
        "sensitivity": ("Érzékenység", "exclamationmark.shield.fill", true),
        "processed-meat": ("Feldolgozott hús", "flame", true),
        "fried": ("Olajban sült", "frying.pan.fill", true),
    ]

    /// Each contributor its own colour (owner round 1: „ne legyen ennyire egy világ").
    var hue: Color {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch key {
        case "fiber": return c(0.55, 0.80, 0.22)
        case "plants", "veg-fruit": return c(0.30, 0.78, 0.45)
        case "legumes": return c(0.85, 0.62, 0.35)
        case "unprocessed": return c(0.25, 0.75, 0.75)
        case "protein", "protein-spread": return VK.protein
        case "water": return KajaHue.water
        case "regularity": return c(0.62, 0.52, 0.98)
        case "post-workout": return VK.terheles
        case "macro-balance": return VK.carbs
        case "wholegrain": return c(0.86, 0.70, 0.42)
        case "omega3": return c(0.40, 0.66, 0.92)
        case "micros": return c(0.72, 0.56, 0.95)
        case "sugar": return c(0.98, 0.45, 0.65)
        case "salt": return c(0.70, 0.78, 0.86)
        case "satfat": return c(0.98, 0.75, 0.30)
        case "upf", "processed-meat": return c(0.93, 0.36, 0.27)
        case "glucose-spike", "fried": return c(0.98, 0.55, 0.20)
        case "late-eating": return VK.alvas2
        case "alcohol": return c(0.80, 0.35, 0.55)
        default: return c(0.6, 0.6, 0.65)
        }
    }
}

struct KVGoal: Identifiable, Equatable {
    enum Kind { case target, limit }
    var id: String { key }
    let key: String
    let name: String
    let value: Double?
    let goal: Double
    let auto: Double
    let unit: String
    let kind: Kind
    let weekAvg: Double?
    var own: Bool

    init(_ g: KajaGoal) {
        key = g.key
        name = KVGoal.names[g.key] ?? g.key
        kind = g.group == .limit ? .limit : .target
        own = g.own
        // water reads in litres on screen
        let scale = g.unit == "ml" ? 1000.0 : 1
        unit = g.unit == "ml" ? "l" : g.unit
        value = g.value.map { $0 / scale }
        goal = g.target / scale
        auto = g.autoTarget / scale
        weekAvg = g.weekAvg.map { $0 / scale }
    }

    static let names: [String: String] = [
        "kcal": "Kalória", "protein": "Fehérje", "carbs": "Szénhidrát", "fat": "Zsír", "fiber": "Rost", "water": "Víz",
        "creatine": "Kreatin", "sugar": "Cukor", "salt": "Só", "satfat": "Telített zsír", "potassium": "Kálium",
        "magnesium": "Magnézium", "calcium": "Kalcium", "iron": "Vas", "zinc": "Cink", "vitc": "C-vitamin",
        "vitd": "D-vitamin", "b12": "B12-vitamin", "folate": "Folsav",
    ]

    var met: Bool? {
        guard let v = value else { return nil }
        return kind == .target ? v >= goal * 0.9 : v <= goal
    }
}

struct KVMeal: Identifiable, Equatable {
    let id: UUID
    let hour: Double       // 7.5 = 07:30
    let name: String
    let kcal: Int, p: Int, c: Int, f: Int
    let icon: String
    let glucose: GlucoseLevel?
    let score: Int?
    /// The server's slot (`breakfast`, `lunch`, `dinner`, `snack`, `drink`), for the drawing a meal wears.
    let slot: String?

    init(_ m: KajaMeal, calendar: Calendar) {
        id = m.id
        if let at = m.at {
            let comps = calendar.dateComponents([.hour, .minute], from: at)
            hour = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60
        } else { hour = 12 }
        name = m.name
        kcal = m.kcal; p = m.p; c = m.c; f = m.f
        glucose = m.glucoseBand
        score = m.score
        slot = m.slot
        icon = switch m.slot {
        case "breakfast": "cup.and.saucer.fill"
        case "snack": "takeoutbag.and.cup.and.straw.fill"
        case "drink": "mug.fill"
        default: "fork.knife"
        }
    }
}

struct KVModel {
    var date: String
    var isToday: Bool
    var locked: Bool
    var score: Int?
    var kcalToUnlock: Int
    var eaten: Int
    var kcalGoal: Int
    var burned: Int?
    var net: Int?
    var fat: Double, carbs: Double, protein: Double
    var fatGoal: Double, carbsGoal: Double, proteinGoal: Double
    var qualityWord: String?
    var qualityFraction: Double
    var glucoseWord: String?
    var spikes: Int
    var meals: [KVMeal]
    var factors: [KVFactor]
    var goalsEnergy: [KVGoal]
    var goalsTarget: [KVGoal]
    var goalsLimit: [KVGoal]
    var week: [KajaDay.WeekDay]
    var nowHour: Double?

    static func time(_ h: Double) -> String { String(format: "%02d:%02d", Int(h), Int(((h - floor(h)) * 60).rounded())) }

    init(_ d: KajaDay, today: String, now: Date, calendar: Calendar) {
        date = d.date
        isToday = d.date == today
        locked = d.locked
        score = d.score
        kcalToUnlock = d.kcalToUnlock
        eaten = d.energy.eatenKcal
        burned = d.energy.activeKcal
        net = d.energy.netKcal
        kcalGoal = Int(d.goal("kcal")?.target ?? 0)
        fat = Double(d.macros.f); carbs = Double(d.macros.c); protein = Double(d.macros.p)
        fatGoal = Double(d.macros.targetF); carbsGoal = Double(d.macros.targetC); proteinGoal = Double(d.macros.targetP)
        qualityWord = d.quality?.word
        qualityFraction = d.quality?.fraction ?? 0
        glucoseWord = d.glucose?.word
        spikes = d.glucose?.spikes ?? 0
        meals = d.meals.map { KVMeal($0, calendar: calendar) }.sorted { $0.hour < $1.hour }
        factors = d.contributors.map(KVFactor.init)
        let goals = d.goals.map(KVGoal.init)
        goalsEnergy = goals.filter { d.goal($0.key)?.group == .energy }
        goalsTarget = goals.filter { d.goal($0.key)?.group == .target }
        goalsLimit = goals.filter { d.goal($0.key)?.group == .limit }
        week = d.week
        if isToday {
            let c = calendar.dateComponents([.hour, .minute], from: now)
            nowHour = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        } else { nowHour = nil }
    }

    var goalsMet: (Int, Int) {
        let known = (goalsEnergy + goalsTarget + goalsLimit).compactMap(\.met)
        return (known.filter { $0 }.count, known.count)
    }

    /// The dial's one word.
    var dayWord: String? {
        guard let score, !locked else { return nil }
        return score >= 80 ? "kiváló nap" : score >= 65 ? "jó nap" : score >= 45 ? "közepes nap" : "gyenge nap"
    }

    /// One sentence under the dial: what lifted the day most and what pulled it down.
    var summary: String {
        let plus = factors.filter { $0.points > 0 }.max { $0.points < $1.points }
        let minus = factors.filter { $0.points < 0 }.min { $0.points < $1.points }
        switch (plus, minus) {
        case let (p?, m?): return "Legtöbbet ad: \(p.name.lowercased()). Legtöbbet von le: \(m.name.lowercased())."
        case let (p?, nil): return "Legtöbbet ad: \(p.name.lowercased()). Semmi nem húzza le."
        case let (nil, m?): return "Legtöbbet von le: \(m.name.lowercased())."
        default: return "Ehhez a naphoz még kevés az adat."
        }
    }
}

/// „egy kiugrás” → „Egy kiugrás”: only the first letter goes up (`capitalized` would lift every word).
func kajaSentence(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
