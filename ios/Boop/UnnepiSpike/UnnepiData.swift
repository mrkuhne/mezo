#if DEBUG
import SwiftUI

// THROWAWAY simulator spike for mezo-r36n9.240 (ceremonial result pages). Never merge.
// Every workout and meal here is invented. The stars are *calculated* from the invented sets with the spec's rule
// (§4.3 / §5.2), never typed in, so the pictures cannot disagree with the rule.

struct USet { var kg: Double?; var reps: Int }

struct UExercise {
    var name: String, muscle: String
    var plan: [USet], done: [USet]
    var skipped = false
}

struct URecord: Identifiable {
    var name: String, label: String, value: String, before: String
    var id: String { name }
}

struct UWorkout: Identifiable {
    var id: String
    var title: String
    var minutes: Int
    var exercises: [UExercise]
    var records: [URecord] = []
    var kcal: Int?
    var kcalFromWatch = false
    /// The server's kcal comes this many seconds after Részletek opens (it fades in).
    var kcalDelay: Double = 0
    var review = false

    private var counted: [UExercise] { exercises.filter { !$0.skipped } }

    /// §4.3 — the mean of the shares that have a target, each capped at 1; nil when no set counts.
    var ratio: Double? {
        let doneSets = counted.reduce(0) { $0 + $1.done.count }
        guard doneSets > 0 else { return nil }
        var sets = (0.0, 0.0), reps = (0.0, 0.0), kg = (0.0, 0.0)
        for e in counted {
            sets.1 += Double(max(e.plan.count, e.done.count)); sets.0 += Double(e.done.count)
            for (i, p) in e.plan.enumerated() where p.reps > 0 {
                let d = e.done.indices.contains(i) ? e.done[i] : nil
                reps.1 += Double(p.reps); reps.0 += Double(d?.reps ?? 0)
                if let target = p.kg, target > 0 {
                    kg.1 += target * Double(p.reps)
                    kg.0 += (d?.kg ?? 0) * Double(d?.reps ?? 0)
                }
            }
        }
        let shares = [sets, reps, kg].filter { $0.1 > 0 }.map { min(1, $0.0 / $0.1) }
        return shares.isEmpty ? nil : shares.reduce(0, +) / Double(shares.count)
    }

    var stars: Double? { ratio.map { max(0.5, ($0 * 10).rounded() / 2) } }

    var verdict: String {
        guard let stars else { return "Rögzítve." }
        switch stars {
        case 5...: return "Hibátlan nap."
        case 4...: return "Erős nap."
        case 3...: return "Rendben volt."
        case 1.5...: return "Elindult."
        default: return "Ez is számít."
        }
    }

    var setsDone: Int { exercises.reduce(0) { $0 + $1.done.count } }
    var setsPlanned: Int { counted.reduce(0) { $0 + max($1.plan.count, $1.done.count) } }
    var reps: Int { exercises.flatMap(\.done).reduce(0) { $0 + $1.reps } }
    var volume: Int { Int(exercises.flatMap(\.done).reduce(0.0) { $0 + ($1.kg ?? 0) * Double($1.reps) }.rounded()) }

    var eyebrow: String { (review ? "A mai edzésed" : "Edzés lezárva") + " · \(minutes) perc" }

    var subtitle: String {
        let all = setsDone >= setsPlanned ? "Mind a \(setsPlanned) szett megvan" : "\(setsDone) szett a \(setsPlanned)-ból"
        return records.isEmpty ? "\(all)." : "\(all), és \(records.count) új rekord."
    }

    var muscles: [(muscle: String, sets: Int, level: Double)] {
        var out: [String: Int] = [:]
        for e in counted { out[e.muscle, default: 0] += e.done.count }
        let rows = out.filter { $0.value > 0 }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }
        guard let top = rows.first?.value else { return [] }
        return rows.prefix(5).map { ($0.key, $0.value, Double($0.value) / Double(top)) }
    }
}

private func same(_ n: Int, _ kg: Double?, _ reps: Int) -> [USet] { Array(repeating: USet(kg: kg, reps: reps), count: n) }

extension UWorkout {
    static let strong = UWorkout(
        id: "eros", title: "4,5 csillag, 2 rekord", minutes: 64,
        exercises: [
            UExercise(name: "Barbell Row", muscle: "back", plan: same(4, 85, 8),
                      done: [USet(kg: 85, reps: 8), USet(kg: 85, reps: 8), USet(kg: 80, reps: 8), USet(kg: 80, reps: 7)]),
            UExercise(name: "Weighted Pull-Up", muscle: "back", plan: same(3, 12.5, 8),
                      done: [USet(kg: 12.5, reps: 8), USet(kg: 12.5, reps: 7), USet(kg: 10, reps: 7)]),
            UExercise(name: "Face Pull", muscle: "shoulders", plan: same(3, 25, 15), done: same(3, 25, 14)),
            UExercise(name: "Hammer Curl", muscle: "biceps", plan: same(3, 16, 12), done: same(3, 16, 11)),
            UExercise(name: "Incline Curl", muscle: "biceps", plan: same(3, 12, 12), done: same(1, 12, 12)),
        ],
        records: [URecord(name: "Barbell Row", label: "Hétfői rekord", value: "85 kg × 8", before: "82,5 kg × 8"),
                  URecord(name: "Weighted Pull-Up", label: "Összesített csúcs", value: "12,5 kg × 8", before: "10 kg × 8")],
        kcal: 380)

    static let okay = UWorkout(
        id: "rendben", title: "3 csillag, rekord nélkül · a kcal később érkezik", minutes: 41,
        exercises: [
            UExercise(name: "Bench Press", muscle: "chest", plan: same(4, 80, 8), done: same(4, 77.5, 7)),
            UExercise(name: "Overhead Press", muscle: "shoulders", plan: same(4, 45, 8), done: same(3, 45, 7)),
            UExercise(name: "Cable Fly", muscle: "chest", plan: same(4, 20, 12), done: same(3, 20, 12)),
            UExercise(name: "Triceps Pushdown", muscle: "triceps", plan: same(4, 30, 12), done: []),
        ],
        kcal: 240, kcalDelay: 2)

    static let body = UWorkout(
        id: "testsuly", title: "Saját testsúlyos, 5 csillag", minutes: 38,
        exercises: [
            UExercise(name: "Pull-Up", muscle: "lats", plan: same(4, nil, 8), done: same(4, nil, 8)),
            UExercise(name: "Push-Up", muscle: "chest", plan: same(4, nil, 15), done: same(4, nil, 16)),
            UExercise(name: "Bulgarian Split Squat", muscle: "quad", plan: same(4, nil, 12), done: same(4, nil, 12)),
            UExercise(name: "Hanging Leg Raise", muscle: "core", plan: same(3, nil, 12), done: same(3, nil, 12)),
        ],
        kcal: 265, kcalFromWatch: true)

    static let empty = UWorkout(
        id: "ures", title: "Nincs szett", minutes: 1,
        exercises: [UExercise(name: "Barbell Row", muscle: "back", plan: same(16, 85, 8), done: [])])

    static var reviewed: UWorkout {
        var w = strong
        w.id = "visszanezes"; w.title = "Visszanézés (nyugodt, jegyzet nélkül)"; w.review = true; w.kcalFromWatch = true; w.kcal = 402
        return w
    }

    static let all: [UWorkout] = [strong, okay, body, empty, reviewed]
}

struct UMeal: Identifiable {
    var id: String, title: String
    var name: String, time: String
    var points: Int, kcal: Int, protein: Int, carbs: Int, fat: Int
    var quiet: String?

    var stars: Int { max(1, min(5, Int((Double(points) / 20).rounded(.up)))) }
    var verdict: String {
        ["Rögzítve — minden adat segít.", "Ez is számít.", "Rendben van.", "Erős tányér.", "Hibátlan választás."][stars - 1]
    }

    static let great = UMeal(id: "kaja5", title: "83 pont, 5 csillag", name: "Csirkés rizstál", time: "12:40",
                             points: 83, kcal: 640, protein: 46, carbs: 71, fat: 19)
    static let low = UMeal(id: "kaja2", title: "34 pont, 2 csillag", name: "Sajtos pogácsa", time: "16:20",
                           points: 34, kcal: 410, protein: 9, carbs: 44, fat: 22)
    static let waiting = UMeal(id: "kajafoto", title: "74 pont, a fotó még vár", name: "Zabkása áfonyával", time: "7:50",
                               points: 74, kcal: 418, protein: 24, carbs: 58, fat: 10, quiet: "a fotó még a telefonon vár")
    static let all: [UMeal] = [great, low, waiting]
}

func uNumber(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }

func uStarsSpoken(_ s: Double) -> String {
    let whole = Int(s)
    if s == 0.5 { return "Fél csillag az ötből" }
    return s == Double(whole) ? "\(whole) csillag az ötből" : "\(whole) és fél csillag az ötből"
}
#endif
