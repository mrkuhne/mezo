import Foundation

/// What the Ma card says about the Rutin (spec §7): none · half-done · planned · active · ended.
public enum RutinCardState: Equatable, Sendable {
    case none
    case halfDone(step: Int)
    case planned(start: String)
    case active(week: Int, weeks: Int)
    case ended

    /// A half-done wizard wins over everything (he is in the middle of it); then the season by its dates.
    public static func of(season: EvadSeason?, week: Int?, saved: RutinDraft?, today: String) -> RutinCardState {
        if let saved { return .halfDone(step: RutinStep.flow[min(saved.step, RutinStep.flow.count - 1)].number ?? 1) }
        guard let season else { return .none }
        if season.startDate > today { return .planned(start: season.startDate) }
        if season.endDate < today { return .ended }
        return .active(week: max(week ?? 1, 1), weeks: season.weeks)
    }
}
