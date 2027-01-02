import SwiftUI
import BoopDesign

// SPIKE (mezo-r36n9.635.1, „Atlas hangja"): throwaway, for the look round only.

/// The standing „AI" mark: small and quiet, beside Atlas's name or a viewpoint's name wherever a machine speaks.
struct PAIMark: View {
    var body: some View {
        Text("AI").font(.system(.caption2, design: .rounded).weight(.bold)).tracking(0.8)
            .foregroundStyle(PC.ink2)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background { Capsule().fill(PC.shade(0.10)) }
            .overlay { Capsule().strokeBorder(PC.hairline, lineWidth: 1) }
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)   // a quiet mark: it grows with the text, but never into a badge
            .accessibilityLabel("mesterséges intelligencia")
    }
}

/// Spike states, read from the launch arguments.
enum HangjaSpike {
    /// `-previewReturn YES`: he is back after two or more days away.
    static var returning: Bool { UserDefaults.standard.bool(forKey: "previewReturn") }
    /// `-pTrial sheet|running|result`: the trial of a pattern, on its observation page.
    static var trial: String? { UserDefaults.standard.string(forKey: "pTrial") }

    /// The one concrete step a pattern's trial asks for; `nil` = a timed watch with no step.
    static func step(_ id: String) -> String? {
        switch id {
        case "p2": "Vacsorázz este 9 előtt."
        case "p3": "A sok lépéses napokon egyél délután egy uzsonnát."
        default: nil
        }
    }

    /// One sentence, with the numbers, on the end day.
    static func result(_ id: String) -> String {
        switch id {
        case "p2": "A két hét 11 estéjéből 9-szer vacsoráztál 9 előtt, és ezek után 7 reggel ébredtél frissen: a minta tartja magát."
        case "p3": "A két hét 6 sok lépéses napjából 5-ön uzsonnáztál, és ezeken az estéken 4-szer volt kisebb a vacsorád: a minta tartja magát."
        default: "A két hét 6 edzésnapjából 5 után aludtál többet, átlagosan 31 perccel: a minta tartja magát."
        }
    }

    static func endDay(weeks: Int, short: Bool = false) -> String {
        let end = Calendar.current.date(byAdding: .day, value: weeks * 7, to: .now) ?? .now
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = short ? "MMM d" : "MMMM d"
        return f.string(from: end)
    }

    /// What the stamp says while a trial runs: „Próba" with a step, „Figyeljük" without one.
    static func stamp(_ id: String, weeks: Int) -> String {
        "\(step(id) == nil ? "Figyeljük" : "Próba") \(endDay(weeks: weeks))-ig"
    }
}

/// The trials started in this run of the spike (pattern id → weeks): they outlive the pattern's page.
@MainActor @Observable final class HangjaSpikeState {
    static let shared = HangjaSpikeState()
    var trials: [String: Int] = [:]
    private init() {
        if HangjaSpike.trial == "running", let id = UserDefaults.standard.string(forKey: "pAHetedSheet") { trials[id] = 2 }
    }
}
