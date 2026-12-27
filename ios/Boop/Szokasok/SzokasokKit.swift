import SwiftUI
import BoopCore
import BoopDesign

/// Where a derived habit's „Rögzítem" leads: the room that records the thing it is measured from.
enum SzLogTarget: Equatable {
    case weight, workout, breakfast, sleep

    static func of(metric: String) -> SzLogTarget? {
        switch metric {
        case "weight_logged_today": .weight
        case "training_done_today": .workout
        case "breakfast_protein": .breakfast
        case "sleep_wake_window": .sleep
        default: nil
        }
    }

    var room: RoomEntry {
        switch self {
        case .weight: RoomEntry(.suly)
        case .workout: RoomEntry(.mozgas)
        case .breakfast: RoomEntry(.fuel)
        case .sleep: RoomEntry(.alvas)
        }
    }
}

extension SzHue {
    var color: Color { self == .evening ? VK.alvas : VK.terheles }
    var text: Color { self == .evening ? VKHue.alvas.text : VKHue.terheles.text }
    var art: String { self == .evening ? "ikon-evening" : "ikon-morning" }
    var perfect: String { self == .evening ? "Tökéletes este" : "Tökéletes reggel" }
}

extension SzHabitView {
    /// The drawn icon of the habit: by what it measures, then by its words, then by its chain.
    func art(_ hue: SzHue) -> String {
        switch metric {
        case "sleep_wake_window": return "ikon-sleep-time"
        case "bedtime_next_day": return "ikon-bed"
        case "weight_logged_today": return "ikon-weight"
        case "no_stim_after", "stim_intake_today": return "ikon-caffeine"
        case "breakfast_protein": return "meal-breakfast"
        case "last_meal_before": return "ikon-facts"
        case "ritual_closed", "intention_reflected", "intention_focus_set": return "ikon-journal"
        default: break
        }
        let t = title.lowercased()
        if t.contains("víz") { return "water" }
        if t.contains("reggeli") || t.contains("étel") { return "meal-breakfast" }
        if t.contains("fény") || t.contains("nap") && hue == .morning { return "ikon-morning" }
        if t.contains("képernyő") || t.contains("olvas") || t.contains("napló") { return "ikon-journal" }
        if t.contains("lefekv") || t.contains("alv") { return "ikon-bed" }
        return hue.art
    }

    /// The quiet line under a habit that ticks itself: what it is read from.
    var sourceLine: String? {
        switch timing {
        case .endOfDay: return "este dől el"
        case .nextMorning: return "holnap reggel az alvásodból derül ki"
        case .now: break
        }
        guard derived else { return nil }
        switch metric {
        case "weight_logged_today": return "a mérlegelésből pipálódik"
        case "breakfast_protein": return "az étkezés rögzítéséből pipálódik"
        case "training_done_today": return "az edzésből pipálódik"
        case "sleep_wake_window": return "az alvásodból pipálódik"
        case "ritual_closed": return "a napzárással pipálódik"
        case "intention_reflected", "intention_focus_set": return "a napi szándékodból pipálódik"
        default: return "adatból pipálódik"
        }
    }

    var accessibilityState: String {
        switch status {
        case .done: "kész"
        case .missed: "kimaradt"
        case .pending: timing == .now ? "még hátravan" : (sourceLine ?? "még hátravan")
        }
    }
}

