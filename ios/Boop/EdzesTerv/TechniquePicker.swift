import SwiftUI
import BoopCore
import BoopDesign

// The technique picker (mezo-r36n9.94, owner 2026-11-19): tapping an exercise's technique pill on Napok opens this
// sheet instead of cycling through the techniques. Every technique is listed; the ones this exercise may not carry are
// dimmed with the reason. The round „i" button shows a short description under each.

/// Which exercise the picker is open for.
struct TechniquePick: Identifiable, Equatable {
    let day: Int
    let exercise: Int
    var id: String { "\(day)-\(exercise)" }
}

