import SwiftUI
import BoopCore
import BoopDesign

/// The areas the owner hid in the Bevel-direction redesign (spec §5.1, §8, `mezo-r36n9.288.3`): „Rejtsük el őket, a
/// kódot ne töröljük". Hidden = unreachable from the UI — tabs, the „+" sheet, notification taps, widgets, the doors
/// inside the core rooms. Their code and data stay; un-hiding one is removing it from `hidden`.
enum HiddenArea: CaseIterable {
    case penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok, menu
}

enum HiddenAreas {
    /// Everything the redesign hid. One place: every guard reads this.
    /// The weekly menu is back (`mezo-r36n9.417`): Boop makes one in the chat, so it has to open somewhere.
    /// Emlékeztetők is back (owner, 2026-12-25, `mezo-r36n9.421.78`): its page, its doors, the widgets' rows, and the
    /// scheduler arms the saved reminders again.
    static let hidden: Set<HiddenArea> = Set(HiddenArea.allCases).subtracting([.menu, .emlekeztetok])

    static func isHidden(_ area: HiddenArea) -> Bool { hidden.contains(area) }

    /// The hidden area a room's hue opens, nil for a core room.
    static func area(of hue: Hue) -> HiddenArea? {
        switch hue {
        case .penz: .penz
        case .level: .level
        case .evad: .evad
        case .pulzus: .energia
        case .forma: .formaRoom
        default: nil
        }
    }

    static func isHidden(_ hue: Hue) -> Bool { area(of: hue).map(isHidden) ?? false }

    static func isHidden(_ d: BoopDestination) -> Bool {
        if case .room(let e) = d { return isHidden(e.hue) }
        return false
    }

    static func isHidden(_ pick: CapturePick) -> Bool {
        switch pick {
        case .penzExpense: isHidden(HiddenArea.penz)
        case .reminder: isHidden(.emlekeztetok)
        case .area(let hue): isHidden(hue)
        // Recipes and the pantry are back (Kaja, `mezo-r36n9.288.8`).
        case .meal: false
        case .cover, .quick: false
        }
    }

    /// The reminders the widgets may show: none while Emlékeztetők is hidden (it is not, since `mezo-r36n9.421.78`).
    static func widgetReminders(_ file: ReminderFile) -> ReminderFile {
        guard isHidden(.emlekeztetok) else { return file }
        var f = file
        f.reminders = []
        f.done = []
        return f
    }
}

/// Where the new shell shows a destination (spec §5.1): a tab, a room over the current tab, the chat or a score page.
enum ShellPlace: Equatable {
    case tab(VKTab)
    /// A room opened over the tab it belongs to (`tab` nil = over whatever tab is up).
    case room(RoomEntry, over: VKTab?)
    case chat
    case score(ScoreKind)
}

/// The one routing function of the new shell: every destination (a page's request, the „+" sheet, a restored old
/// place) goes through it. A hidden area answers nil — nothing opens.
func shellPlace(for d: BoopDestination) -> ShellPlace? {
    if HiddenAreas.isHidden(d) { return nil }
    switch d {
    case .home, .nap(.ma): return .tab(.ma)
    case .nap(.napok): return .tab(.naplo)
    case .chat: return .chat
    case .room(let e):
        switch e.hue {
        case .mozgas: return .tab(.edzes)
        case .alvas, .suly: return .room(e, over: .test)
        default: return .room(e, over: nil)
        }
    }
}
