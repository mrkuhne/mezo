import SwiftUI
import BoopCore
import BoopDesign

/// Today on the phone (`yyyy-MM-dd`), only for an event sheet opened before the week has loaded.
func sportTodayYMD() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
    return f.string(from: BoopClock.now())
}

enum SportRoomSheet: String, Identifiable { case log, skip; var id: String { rawValue } }

/// The Napló correction and the Test „miért?" pages.
enum SportNaploSheet: Identifiable {
    case edit(SportSessionRecord)
    case why(SportWhy)
    var id: String {
        switch self {
        case .edit(let r): "edit-\(r.id)"
        case .why(let w): "why-\(w.title)"
        }
    }
}

