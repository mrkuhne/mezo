import SwiftUI
import BoopCore
import BoopDesign

// The finder's exercise page (mezo-r36n9.372, approved spike): the technique video first, then the owner's history
// with this exercise, the worked muscles, the kit and the cost — and one big action at the bottom.

/// „2026-12-03" → „dec. 3."; anything else as it came.
func finderDay(_ iso: String) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: String(iso.prefix(10))) else { return iso }
    let out = DateFormatter(); out.locale = Locale(identifier: "hu_HU"); out.dateFormat = "MMM d."
    return out.string(from: d)
}
