#if DEBUG
import SwiftUI
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.288.8) — the Kaja page with invented numbers, for the owner's look OK.
// Launch: `-preview shell -previewRoom etel -kajaSpike page|locked|timeline|search|goals|factors`
// (+ `-kajaScroll mid|bottom`). Not wired to any data; replaced by the real build after the plan OK.

enum KajaHue {
    static let kaja = VKHue(strong: Color(red: 0.55, green: 0.80, blue: 0.22), light: Color(red: 0.84, green: 0.95, blue: 0.48))
    static let water = Color(red: 0.36, green: 0.70, blue: 0.98)
}

extension KSFactor {
    /// Each contributor its own colour (owner round 1: „ne legyen ennyire egy világ").
    var hue: Color {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch name {
        case "Rost": return c(0.55, 0.80, 0.22)
        case "Növényi változatosság": return c(0.30, 0.78, 0.45)
        case "Hüvelyes, olajos mag": return c(0.85, 0.62, 0.35)
        case "Feldolgozatlan étel": return c(0.25, 0.75, 0.75)
        case "Fehérje": return VK.protein
        case "Víz": return c(0.36, 0.70, 0.98)
        case "Rendszeresség": return c(0.62, 0.52, 0.98)
        case "Edzés utáni evés": return VK.terheles
        case "Makró-egyensúly": return VK.carbs
        case "Hozzáadott cukor": return c(0.98, 0.45, 0.65)
        case "Só": return c(0.70, 0.78, 0.86)
        case "Telített zsír": return c(0.98, 0.75, 0.30)
        case "Ultra-feldolgozott étel": return c(0.93, 0.36, 0.27)
        case "Vércukor-kiugrás": return c(0.98, 0.55, 0.20)
        default: return c(0.6, 0.6, 0.65)
        }
    }
    var isLimit: Bool { points < 0 || ["Hozzáadott cukor", "Telített zsír", "Só", "Ultra-feldolgozott étel", "Vércukor-kiugrás"].contains(name) }
}

enum KajaSpike {
    /// S4 round 4's greyer dark (#202125) until it lands in the kit.
    static let ground = Color(red: 0.125, green: 0.13, blue: 0.145)
    static var asked: String? { UserDefaults.standard.string(forKey: "kajaSpike") }
    static var scroll: String? { UserDefaults.standard.string(forKey: "kajaScroll") }
}

struct KSDay: Identifiable {
    let id: Int
    let letter: String
    let number: String
    let score: Int?        // nil = locked / nothing logged
    let isToday: Bool
    var isSelected: Bool
}

struct KSFactor: Identifiable {
    let id = UUID()
    let icon: String
    let name: String
    let points: Double     // signed
    let max: Double
    let note: String
}

struct KSGoal: Identifiable {
    enum Kind { case target, limit }
    let id = UUID()
    let name: String
    let value: Double?
    let goal: Double
    let unit: String
    let kind: Kind
    let weekAvg: Double?
    var own: Bool = false
}

struct KSMeal: Identifiable {
    let id = UUID()
    let hour: Double       // 7.5 = 07:30
    let name: String
    let kcal: Int, p: Int, c: Int, f: Int
    let icon: String
    let glucose: Int?      // 0 low, 1 mid, 2 high, nil unknown
    var score: Int = 70    // the meal's own score (server, 0–100)
}

struct KSModel {
    var locked: Bool
    var score: Int
    var kcalToUnlock: Int
    var days: [KSDay]
    var eaten: Int
    var kcalGoal: Int
    var burned: Int?
    var fat: Double, carbs: Double, protein: Double
    var fatGoal: Double, carbsGoal: Double, proteinGoal: Double
    var meals: [KSMeal]
    var factors: [KSFactor]
    var goalsEnergy: [KSGoal]
    var goalsTarget: [KSGoal]
    var goalsLimit: [KSGoal]

    static func time(_ h: Double) -> String { String(format: "%02d:%02d", Int(h), Int(((h - floor(h)) * 60).rounded())) }

    static func make(locked: Bool) -> KSModel {
        let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        let scores: [Int?] = [72, 64, 81, nil, nil, nil, nil]
        let days = (0..<7).map { i in
            KSDay(id: i, letter: letters[i], number: "\(7 + i)", score: i == 3 ? (locked ? nil : 76) : scores[i],
                  isToday: i == 3, isSelected: i == 3)
        }
        let meals: [KSMeal] = locked
            ? [KSMeal(hour: 8.25, name: "Zabkása áfonyával", kcal: 410, p: 18, c: 62, f: 9, icon: "cup.and.saucer.fill", glucose: 1, score: 78)]
            : [
                KSMeal(hour: 8.25, name: "Zabkása áfonyával", kcal: 410, p: 18, c: 62, f: 9, icon: "cup.and.saucer.fill", glucose: 1, score: 78),
                KSMeal(hour: 10.75, name: "Görög joghurt dióval", kcal: 240, p: 17, c: 12, f: 14, icon: "takeoutbag.and.cup.and.straw.fill", glucose: 0, score: 84),
                KSMeal(hour: 13.0, name: "Csirkés bulgursaláta", kcal: 620, p: 44, c: 58, f: 21, icon: "fork.knife", glucose: 1, score: 81),
                KSMeal(hour: 16.5, name: "Banán", kcal: 105, p: 1, c: 27, f: 0, icon: "leaf.fill", glucose: 2, score: 62),
            ]
        let eaten = meals.reduce(0) { $0 + $1.kcal }
        let factors: [KSFactor] = [
            KSFactor(icon: "leaf.fill", name: "Rost", points: 9.0, max: 10, note: "29 g a 35 g-os célból"),
            KSFactor(icon: "square.grid.3x3.fill", name: "Növényi változatosság", points: 7.5, max: 8, note: "4 féle: zöldség, gyümölcs, gabona, olajos mag"),
            KSFactor(icon: "fork.knife", name: "Fehérje", points: 6.8, max: 10, note: "80 g a 140 g-os célból — még jön a vacsora"),
            KSFactor(icon: "drop.fill", name: "Víz", points: 4.0, max: 6, note: "1,6 l a 2,5 l-ből"),
            KSFactor(icon: "sparkles", name: "Feldolgozatlan étel", points: 8.2, max: 10, note: "az energiád 86 %-a igazi ételből"),
            KSFactor(icon: "waveform.path.ecg", name: "Vércukor-kiugrás", points: -2.5, max: 8, note: "1 étkezés várhatóan megdobta (banán, 16:30)"),
            KSFactor(icon: "birthday.cake.fill", name: "Hozzáadott cukor", points: -0.0, max: 8, note: "4 % — bőven a határ alatt"),
            KSFactor(icon: "aqi.medium", name: "Só", points: -1.5, max: 8, note: "5,8 g — kicsit az 5 g fölött"),
            KSFactor(icon: "clock.fill", name: "Rendszeresség", points: 5.0, max: 6, note: "a szokott idődben ettél"),
            KSFactor(icon: "figure.strengthtraining.traditional", name: "Edzés utáni evés", points: 4.0, max: 5, note: "40 perccel az edzés után"),
            KSFactor(icon: "chart.pie.fill", name: "Makró-egyensúly", points: 6.0, max: 8, note: "a szénhidrát kicsit a cél fölött"),
            KSFactor(icon: "circle.hexagongrid.fill", name: "Hüvelyes, olajos mag", points: 4.0, max: 4, note: "dió a joghurtban"),
            KSFactor(icon: "shippingbox.fill", name: "Ultra-feldolgozott étel", points: -0.8, max: 8, note: "az energia 6 %-a"),
            KSFactor(icon: "drop.triangle.fill", name: "Telített zsír", points: -0.0, max: 6, note: "8 % — a határ alatt"),
        ]
        func g(_ n: String, _ v: Double?, _ goal: Double, _ u: String, _ k: KSGoal.Kind, _ w: Double?) -> KSGoal {
            KSGoal(name: n, value: v, goal: goal, unit: u, kind: k, weekAvg: w)
        }
        return KSModel(
            locked: locked, score: 76, kcalToUnlock: 620, days: days,
            eaten: eaten, kcalGoal: 2600, burned: locked ? 180 : 640,
            fat: locked ? 9 : 44, carbs: locked ? 62 : 159, protein: locked ? 18 : 80,
            fatGoal: 85, carbsGoal: 290, proteinGoal: 140,
            meals: meals,
            factors: locked ? [] : factors,
            goalsEnergy: [g("Kalória", Double(eaten), 2600, "kcal", .target, 2380),
                          g("Fehérje", locked ? 18 : 80, 140, "g", .target, 121),
                          g("Szénhidrát", locked ? 62 : 159, 290, "g", .target, 262),
                          g("Zsír", locked ? 9 : 44, 85, "g", .target, 79)],
            goalsTarget: [g("Rost", locked ? 6 : 29, 35, "g", .target, 27),
                          g("Víz", 1.6, 2.5, "l", .target, 2.1),
                          g("Kálium", nil, 3500, "mg", .target, nil),
                          g("Magnézium", nil, 350, "mg", .target, nil),
                          g("Kalcium", nil, 950, "mg", .target, nil),
                          g("Vas", nil, 11, "mg", .target, nil),
                          g("Cink", nil, 14, "mg", .target, nil),
                          g("C-vitamin", nil, 110, "mg", .target, nil),
                          g("D-vitamin", nil, 15, "µg", .target, nil),
                          g("B12-vitamin", nil, 4, "µg", .target, nil),
                          g("Folsav", nil, 330, "µg", .target, nil)],
            goalsLimit: [g("Hozzáadott cukor", locked ? 4 : 11, 65, "g", .limit, 28),
                         g("Só", locked ? 0.8 : 5.8, 5, "g", .limit, 6.1),
                         g("Telített zsír", locked ? 3 : 14, 29, "g", .limit, 24)])
    }

    var goalsMet: (Int, Int) {
        let all = goalsEnergy + goalsTarget + goalsLimit
        let known = all.filter { $0.value != nil }
        let met = known.filter { g in
            guard let v = g.value else { return false }
            return g.kind == .target ? v >= g.goal * 0.9 : v <= g.goal
        }
        return (met.count, known.count)
    }
}
#endif
