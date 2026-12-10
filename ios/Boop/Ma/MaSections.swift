import BoopCore

/// The blocks of the Ma page in the page rhythm (owner 2026-12-10, mezo-r36n9.342): Boop's message first, then the
/// Heti tanulás, the running Rutin as a scene, „A mai napod", the timeline. A Rutin that is not running keeps its card
/// at the top (it asks for an action); a past day shows only what belongs to that day.
enum MaSection: Equatable {
    case rutinCard, problem, boop, tanulas, rutinScene, napCarousel, timeline
}

func maSections(isToday: Bool, hasBrief: Bool, hasTanulasCard: Bool, rutin: RutinCardState?, hasProblem: Bool) -> [MaSection] {
    var out: [MaSection] = []
    let running: Bool = { if case .active = rutin { return true } else { return false } }()
    if isToday, rutin != nil, !running { out.append(.rutinCard) }
    if hasProblem { out.append(.problem) }
    if hasBrief { out.append(.boop) }
    if isToday, hasTanulasCard { out.append(.tanulas) }   // the weekly card does not wait for the morning brief
    guard hasBrief else { return out }
    if isToday, running { out.append(.rutinScene) }
    out += [.napCarousel, .timeline]
    return out
}
