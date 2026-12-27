import SwiftUI
import BoopCore
import BoopDesign

// „A heted” (mezo-r36n9.320) — the shared pieces of the Monday scene, the page and the reward screen, moved from the
// approved spike (`spike/boop-a-heted`, round 6).

extension AHetedAsk {
    var hue: Color { switch kind { case .pattern: VK.alvas2; case .fact: VK.regen2; case .lifeEvent: VK.terheles2 } }
    var icon: String { switch kind { case .pattern: "kaja-ikon-trend"; case .fact: "kaja-ikon-memory"; case .lifeEvent: "kaja-ikon-journal" } }
}

extension AHetedNumber {
    var icon: String {
        switch id {
        case "workouts": "kaja-ikon-load"
        case "sleep": "kaja-ikon-sleep"
        case "best": "kaja-ikon-react-good"
        case "hardest": "kaja-ikon-react-bad"
        default: "kaja-ikon-checkin"
        }
    }
    var hue: Color {
        switch id {
        case "workouts": VK.terheles
        case "sleep": VK.alvas
        case "best": VK.better
        case "hardest": VK.worse
        default: VK.regen
        }
    }
}

// MARK: - The floating dock

/// 1 = teljes, 0 = hiányos, nil = még jelölni kell — per day of the week starting `monday`. Shared by the old page and
/// its Porcelán twin (`PAHetedPage`).
func aHetedDayMarks(monday: String, days: [TDIntakeDay]) -> [Int?] {
    (0..<7).map { i in
        guard let date = tdAddDays(monday, i), let d = days.first(where: { $0.date == date }) else { return nil }
        if d.mark == "complete" || d.status == "confirmed_complete" || d.status == "usable" { return 1 }
        if d.mark == "incomplete" || d.status == "marked_incomplete" { return 0 }
        return nil
    }
}
