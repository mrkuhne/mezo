import SwiftUI
import BoopCore
import BoopDesign

// Testadatok és célok (`mezo-r36n9.288.29`): the goal as he reads it, the Test tab's entry card and the one-time
// nudge for an existing user without a goal or an activity level.

/// His goal, read from the active season (the goal lives in its draft).
struct TDGoalSummary: Equatable {
    let trajectory: TDTrajectory
    let targetKg: Double?
    let tempo: TDTempo?
    let kgPerWeek: Double?
    let targetDate: String?
    let startKg: Double?

    init?(season: EvadOverview?) {
        guard let s = season else { return nil }
        let d = s.season.draft
        trajectory = TDTrajectory(rawValue: d.trajectory) ?? .maintain
        targetKg = trajectory == .maintain ? nil : (d.targetWeightKg ?? s.pillars.weight.targetKg)
        tempo = tdTempo(of: d)
        kgPerWeek = s.pillars.weight.kgPerWeek ?? s.weight.kgPerWeek ?? d.kgPerWeek
        targetDate = s.pillars.weight.targetDate
        startKg = s.weight.series.first?.kg
    }

    /// „Fogyás · 80,0 kg felé · Közepes tempó".
    var line: String {
        guard trajectory != .maintain, let t = targetKg else { return "Tartás · a mostani súlyod körül" }
        return "\(trajectory.title) · \(tdKg(t)) kg felé" + (tempo.map { " · \($0.name) tempó" } ?? "")
    }
    var pill: String {
        guard trajectory != .maintain, let t = targetKg else { return "Tartás" }
        return "\(trajectory.title) · \(tdKg(t)) kg"
    }
}

/// What he still has to give, in words: „nem, magasság".
func tdMissingWords(_ m: [TDMissing]) -> String {
    m.map { x -> String in
        switch x {
        case .sex: "nem"
        case .height: "magasság"
        case .birthDate: "születési dátum"
        case .activity: "életmód"
        case .goal: "cél"
        }
    }.joined(separator: ", ")
}

