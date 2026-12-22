import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — „Miért ez?" in plain Hungarian (Átépítés 19, `mezo-r36n9.421.42`).
//
// The progression engine writes shorthand („Múlt hét 8×10 kg a tartomány tetején → +2,5 kg (+25%)"). The owner,
// 2026-12-22: „nagyon magyartalan meg ez a -> + 2,5kg béna. ezt fogalmazzuk meg szépen mindig". So the new look says it
// in whole sentences. **Nothing is invented:** the engine's text tells which rule decided and which earlier set it was
// about; every other number comes from the plan's own fields. A text no rule here knows is shown as the server wrote it when it is already a sentence, and
// otherwise as the plain fact of what changes. The old look keeps the engine's text.

/// Which rule of the engine moved the exercise (`ProgressionDecider`, `SetRecommendationService`, `WorkoutService`).
enum PElejeReason: Equatable {
    case reserve, topOfRange, earned, newRange, repsFirst, buildReps, bodyweight
    case tooHard, bottomOfRange, noHeavier, noLighter, tooFew
    case deload, lightDay, comeback, firstWeight, firstTime
    case pain(String)
    /// Already a sentence: said as it is.
    case plain(String)
    case unknown

    init(_ engine: String) {
        let t = engine.trimmingCharacters(in: .whitespacesAndNewlines)
        func has(_ s: String) -> Bool { t.contains(s) }
        self = if has("sok tartalék") { .reserve }
        else if has("a tartomány tetején") { .topOfRange }
        else if has("Új tartomány") { .newRange }
        else if has("ugrás lenne") { .repsFirst }
        else if has("rep a tartományban") { .buildReps }
        else if has("Testsúlyos") { .bodyweight }
        else if has("ismétlés"), has("kg-mal megvan") { .earned }
        else if has("a cél alatt → tartás") { .tooHard }
        else if has("cél a tartomány alja") { .bottomOfRange }
        else if has("nincs nehezebb súly") { .noHeavier }
        else if has("→ maradunk") { .noLighter }
        else if has("rep a cél alatt") { .tooFew }
        else if has("Deload hét") { .deload }
        else if has("Könnyített nap") { .lightDay }
        else if has("Visszatérő edzés") { .comeback }
        else if has("Kezdő súly") { .firstWeight }
        else if has("Első alkalom") { .firstTime }
        else if t.hasPrefix("Fáj a"), let dash = t.range(of: " — ") { .pain(String(t[..<dash.lowerBound])) }
        else if !t.isEmpty, !["→", "RIR", " rep ", "+", "−", "×", "anchor", "grind"].contains(where: has) { .plain(t) }
        else { .unknown }
    }
}

/// The numbers one sentence may use; 0 kg is bodyweight, so it is never said as a weight.
struct PElejeWhy: Equatable {
    var engine: String
    var targetKg: Double?
    var targetReps: Int?
    var fromKg: Double?
    var fromReps: Int?
    var lever: ProgressionLever
    var record = false

    init(_ m: TrainMission) {
        engine = m.why
        targetKg = m.targetKg; targetReps = m.targetReps; fromKg = m.fromKg; fromReps = m.fromReps
        record = m.kind == .record
        // A record attempt can come from either lever: the weight tells which one.
        lever = switch m.kind {
        case .overload: .weight
        case .reps: .rep
        case .record: (m.targetKg ?? 0) > (m.fromKg ?? 0) ? .weight : .rep
        }
        useEngineSet()
    }

    /// Any exercise of the day, for Atlas's line when there is no mission; nil when the engine wrote nothing.
    init?(_ e: PlannedExercise) {
        guard let text = e.rationale, !text.isEmpty else { return nil }
        let working = e.sets.first { $0.kind == .working }
        engine = text
        targetKg = e.progression?.targetKg ?? working?.targetKg
        targetReps = e.progression?.targetReps ?? working?.targetReps
        fromKg = e.lastWeek?.weightKg; fromReps = e.lastWeek?.reps
        lever = e.progression?.lever ?? .hold
        useEngineSet()
    }

    /// The set the engine decided from can differ from the plan's „last week" set (it prefers the same rep range, and
    /// more reps at the same weight), and the sentence explains the engine's decision: its own set wins.
    private mutating func useEngineSet() {
        func number(_ s: Substring) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".")) }
        if let m = engine.firstMatch(of: /Múlt hét (\d+)×(\d+(?:[.,]\d+)?) kg/) {
            fromReps = Int(m.1); fromKg = number(m.2)
        } else if let m = engine.firstMatch(of: /(\d+) ismétlés (\d+(?:[.,]\d+)?) kg-mal megvan/) {
            fromReps = Int(m.1); fromKg = number(m.2)
        } else if let m = engine.firstMatch(of: /Múlt hét (\d+) rep a tartományban/), let reps = Int(m.1), reps != fromReps {
            // This rule keeps the weight; when the machine moved it, the earlier weight is not known.
            fromReps = reps; fromKg = engine.contains("nincs a gépen") ? nil : targetKg
        }
    }

    /// „12,5 kg × 8", or „8 ismétlés" without a weight.
    static func set(_ kg: Double?, _ reps: Int?) -> String? {
        let weight = kg.flatMap { $0 > 0 ? nkKg($0) : nil }
        switch (weight, reps) {
        case let (w?, r?): return "\(w) × \(r)"
        case let (w?, nil): return w
        case let (nil, r?): return "\(r) ismétlés"
        default: return nil
        }
    }

    var today: String? { Self.set(targetKg, targetReps) }
    var last: String? { Self.set(fromKg, fromReps) }

    /// The whole explanation, in sentences.
    var text: String {
        var parts = [reason]
        if engine.contains("nincs a gépen") {
            parts.append("A pontosan kiszámolt súly nincs meg a gépen, ezért a hozzá legközelebbit kapod.")
        }
        if record { parts.append("Ha sikerül, ez új rekord.") }
        return parts.joined(separator: " ")
    }

    /// „Legutóbb 10 kg-mal 8 ismétlés ment" — nil when last time is not known.
    private var before: String? {
        guard let reps = fromReps else { return nil }
        guard let kg = fromKg, kg > 0 else { return "Legutóbb \(reps) ismétlés ment" }
        return "Legutóbb \(nkKg(kg))-mal \(reps) ismétlés ment"
    }

    /// „Ma 12,5 kg-mal 8 ismétlés a cél."
    private var goal: String {
        let weight = targetKg.flatMap { $0 > 0 ? "\(nkKg($0))-mal" : nil }
        return switch (weight, targetReps) {
        case let (w?, r?): "Ma \(w) \(r) ismétlés a cél."
        case let (w?, nil): "Ma \(w) dolgozol."
        case let (nil, r?): "Ma \(r) ismétlés a cél."
        default: ""
        }
    }

    private func say(_ sentences: String?...) -> String {
        sentences.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    private var reason: String {
        switch PElejeReason(engine) {
        case .reserve:
            return say((before.map { "\($0), és maradt még benned erő." }) ?? "Legutóbb maradt még benned erő.",
                       "Ezért most nagyobbat lépünk.", goal)
        case .topOfRange:
            return say(before.map { "\($0), ezzel elérted a tervezett ismétlésszám tetejét." }
                        ?? "Legutóbb elérted a tervezett ismétlésszám tetejét.",
                       "Jöhet a következő súly.", goal)
        case .earned:
            return say(before.map { "\($0), ez már több a tervezettnél." } ?? "Legutóbb a tervezettnél is több ismétlés ment.",
                       "Megérett a nagyobb súlyra.", goal)
        case .newRange:
            return say("A terv mostantól más ismétlésszámot kér ennél a gyakorlatnál.",
                       "A mai súlyt a legutóbbi eredményedből számoltuk át.", goal)
        case .repsFirst:
            return say("A következő súly most még túl nagy ugrás lenne.",
                       "Ezért marad a mostani, és előbb az ismétlésszámot emeljük.", goal)
        case .buildReps:
            return say(before.map { "\($0), és van még hova emelni." }, "A súly marad, az ismétlésből kérünk eggyel többet.", goal)
        case .bodyweight:
            // The target stops at the top of the plan's range, so it is not always more than last time.
            let up = targetReps.flatMap { to in fromReps.map { to > $0 } } ?? true
            return say(up ? "Itt a saját testsúlyoddal dolgozol, ezért nem súllyal, hanem ismétléssel lépünk előre."
                          : "Itt a saját testsúlyoddal dolgozol, és már a tervezett ismétlésszám tetején jársz.", goal)
        case .tooHard:
            return say("Legutóbb nehezebben ment a tervezettnél, ezért most nem emelünk.", goal)
        case .bottomOfRange:
            return say("A súly addig marad, amíg a tervezett ismétlésszám kényelmesen meg nem lesz.", goal)
        case .noHeavier:
            return say("Ennél nehezebb súly most nincs, ezért marad a mostani.", goal)
        case .noLighter:
            return say("Nincs a közelben megfelelő könnyebb súly, ezért marad a mostani.", goal)
        case .tooFew:
            return say("Legutóbb kevesebb ismétlés ment a tervezettnél, ezért könnyebb súllyal építkezünk tovább.", goal)
        case .deload:
            return say(lighter ? "Pihentető hét van, ezért szándékosan könnyebb súlyt kapsz."
                               : "Pihentető hét van, ezért most nem emelünk.", goal)
        case .lightDay:
            return say("Könnyített napod van, ezért nem emelünk.", goal)
        case .comeback:
            return say(lighter ? "Most térsz vissza, ezért nagyjából tíz százalékkal könnyebb súllyal kezdünk."
                               : "Most térsz vissza, ezért most nem emelünk.", goal)
        case .firstWeight:
            return say("A tervben megadott kezdő súllyal indulsz.", goal)
        case .firstTime:
            return "Ezt a gyakorlatot most csinálod először, a súlyt te adod meg az első szettnél."
        case .pain(let where_):
            return "\(where_), ezért ma a nehéz szettek kimaradnak, és egy könnyebb marad."
        case .plain(let sentence):
            return [".", "!", "?"].contains(where: sentence.hasSuffix) ? sentence : sentence + "."
        case .unknown:
            return switch lever {
            case .weight: say(change ?? "Nagyobb súlyt kapsz, mint legutóbb.", goal)
            case .rep: say("A súly marad, az ismétlésszámot emeljük.", goal)
            case .hold: say("Most nem emelünk.", goal)
            case .deload: say(lighter ? "Most szándékosan könnyebb súlyt kapsz." : "Most nem emelünk.", goal)
            }
        }
    }

    /// Small weights can round back to themselves on a deload, and bodyweight has nothing to take off.
    private var lighter: Bool {
        guard let from = fromKg else { return true }
        return from > 0 && (targetKg.map { $0 < from } ?? true)
    }

    private var change: String? {
        guard let to = targetKg, let from = fromKg, from > 0, to > from else { return nil }
        return "\(nkKg(to - from))-mal nagyobb súlyt kapsz, mint legutóbb."
    }
}

/// „Legutóbb" and „Ma" side by side in one framed well: the step without an arrow or a plus sign.
struct PElejeStep: View {
    let why: PElejeWhy
    let color: Color
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                                               : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        row {
            if let last = why.last { cell("Legutóbb", last, PC.ink2) }
            if let today = why.today { cell("Ma", today, color) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: PC.wellRadius) }
    }

    private func cell(_ label: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(PCFont.footnote).foregroundStyle(PC.ink2)
            Text(value).font(PCFont.number(24, .semibold, relativeTo: .title2)).monospacedDigit().foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
