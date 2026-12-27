import SwiftUI
import BoopCore
import BoopDesign

// Boop's weekly prediction (mezo-r36n9.457): the Monday block (last week closed + this week's new one) shared by the Ma
// card and the day's card sheet, and the „Hasznos volt?” row shared with the Szakértők page.

/// „> 7” + „óra alvás · heti átlag” read as „több mint 7 óra alvás, heti átlag” (VoiceOver would say the raw symbol).
func szSpokenThreshold(_ value: String?, _ unit: String?) -> String {
    var v = (value ?? "").trimmingCharacters(in: .whitespaces)
    if v.hasPrefix(">") { v = "több mint " + v.dropFirst().trimmingCharacters(in: .whitespaces) }
    else if v.hasPrefix("<") { v = "kevesebb mint " + v.dropFirst().trimmingCharacters(in: .whitespaces) }
    let u = (unit ?? "").replacingOccurrences(of: " · ", with: ", ")
    return [v, u].filter { !$0.isEmpty }.joined(separator: " ")
}
