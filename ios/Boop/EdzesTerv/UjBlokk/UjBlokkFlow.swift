import SwiftUI
import BoopCore
import BoopDesign

// What the Rutin wizard's program step (`PRVProgram`) reads from a plan candidate; every number is the server's. The
// new-block flow these came from (mezo-r36n9.113) was removed on 2026-12-27.

struct UjBlokkBlocked: Equatable {
    let muscle: String
    let text: String
}

/// The week as seven columns: each training day's minutes.
enum UjBlokkDayBars {
    /// A candidate's week: each evaluated day's minutes on its weekday.
    static func minutes(_ evaluation: WireEvaluation) -> [Int?] {
        var out = [Int?](repeating: nil, count: 7)
        for d in evaluation.days where d.minutesEstimate > 0 {
            if let i = planWeekdayIndex(d.day) { out[i] = d.minutesEstimate }
        }
        return out
    }
}

extension WireCandidate {
    /// The longest session of the week, in minutes.
    var longest: Int { evaluation.days.map(\.minutesEstimate).max() ?? 0 }
    /// „felső · alsó · felső · alsó" — the day types in week order, when the template names them; „minden nap: teljes
    /// test" when every day is the same.
    var dayLine: String? {
        let types = (template.json["days"]?.array ?? []).compactMap { $0["type"]?.string?.lowercased() }
        if types.isEmpty { return nil }
        // Every day the same (full body): say it once.
        if Set(types).count == 1, types.count > 1 { return "minden nap: \(types[0])" }
        return types.joined(separator: " · ")
    }
}
