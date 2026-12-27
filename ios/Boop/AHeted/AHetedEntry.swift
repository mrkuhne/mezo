import SwiftUI
import BoopCore
import BoopDesign

/// The reviewed week's learning: the live card, else the latest estimate when it is that week (the card may have been
/// dismissed on Ma before „A heted” opened).
@MainActor func ahHetiCard(_ store: AHetedStore, _ td: TestadatokStore?) -> TDWeeklyCard? {
    if let c = td?.card, c.weekStart == store.reviewed { return c }
    guard let x = td?.explanation, x.weekStart == store.reviewed else { return nil }
    return TDWeeklyCard(weekStart: x.weekStart, weekEnd: tdAddDays(x.weekStart, 6) ?? x.weekStart, status: x.status, confidence: x.confidence,
                        appliedBaseKcal: x.appliedBaseKcal, posteriorSdKcal: x.posteriorSdKcal, stepKcal: x.stepKcal,
                        usableDays: x.usableDays, weighInDays: x.weighInDays, excludedDays: x.excludedDays)
}

/// Whether the reviewed week has a Heti tanulás step: that week's estimate exists, or he already reviewed it.
@MainActor func ahHasHeti(_ store: AHetedStore, _ td: TestadatokStore?) -> Bool {
    store.hetiReviewed || td?.card?.weekStart == store.reviewed || td?.explanation?.weekStart == store.reviewed
}

/// „3 minta · 5 dolog rólad · kb. 2 perc” — what waits, in words.
@MainActor func ahWaitingLine(_ week: AHetedWeek) -> String {
    var parts: [String] = []
    if !week.patterns.isEmpty { parts.append("\(week.patterns.count) minta") }
    if !week.candidates.isEmpty { parts.append("\(week.candidates.count) dolog rólad") }
    let minutes = max(1, Int((Double(week.asks.count) * 15 / 60).rounded(.up)))
    parts.append("kb. \(minutes) perc")
    return parts.joined(separator: " · ")
}

