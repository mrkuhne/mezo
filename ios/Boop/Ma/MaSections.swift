import BoopCore

/// The blocks of the Ma page in the page rhythm (owner 2026-12-10, mezo-r36n9.342): Boop's message first, then the
/// Szakértők row, the Szokások card, the Heti tanulás, the running Rutin as a scene, „A mai napod", the timeline. A Rutin that is not running keeps its card
/// at the top (it asks for an action); a past day shows only what belongs to that day.
enum MaSection: Equatable {
    case rutinCard, problem, boop, szakertok, szokasok, tanulas, rutinScene, napCarousel, timeline
}

func maSections(isToday: Bool, hasBrief: Bool, hasTanulasCard: Bool, rutin: RutinCardState?, hasProblem: Bool,
                hasSzakertok: Bool = false, hasSzokasok: Bool = false) -> [MaSection] {
    var out: [MaSection] = []
    let running: Bool = { if case .active = rutin { return true } else { return false } }()
    if isToday, rutin != nil, !running { out.append(.rutinCard) }
    if hasProblem { out.append(.problem) }
    if hasBrief { out.append(.boop) }
    if isToday, hasSzakertok { out.append(.szakertok) }   // Boop szakértői (mezo-r36n9.362): right under Boop's message
    if isToday, hasSzokasok { out.append(.szokasok) }     // the two habit chains (mezo-r36n9.380), under the experts
    if isToday, hasTanulasCard { out.append(.tanulas) }   // the weekly card and the Rutin do not wait for the brief
    if isToday, running { out.append(.rutinScene) }
    guard hasBrief else { return out }
    out += [.napCarousel, .timeline]
    return out
}
