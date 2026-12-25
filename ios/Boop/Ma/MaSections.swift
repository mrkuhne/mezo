import BoopCore

/// The blocks of the Ma page in daily-priority order (owner 2026-12-11, mezo-r36n9.400): Boop's message, the Heti
/// tanulás, „A mai napod", the Szokások card, the Rutin (its scene while it runs, its card otherwise), the Szakértők
/// card, the timeline. A past day shows only what belongs to that day.
enum MaSection: Equatable {
    case rutinCard, problem, boop, szakertok, szokasok, tanulas, rutinScene, napCarousel, timeline
    /// Today's reminders with their ticks (the new look's Ma only; `mezo-r36n9.421.78`).
    case emlekeztetok
}

func maSections(isToday: Bool, hasBrief: Bool, hasTanulasCard: Bool, rutin: RutinCardState?, hasProblem: Bool,
                hasSzakertok: Bool = false, hasSzokasok: Bool = false, hasReminders: Bool = false) -> [MaSection] {
    var out: [MaSection] = []
    let running: Bool = { if case .active = rutin { return true } else { return false } }()
    if hasProblem { out.append(.problem) }
    if hasBrief { out.append(.boop) }
    if isToday, hasTanulasCard { out.append(.tanulas) }   // the weekly card and the Rutin do not wait for the brief
    if hasBrief { out.append(.napCarousel) }
    if isToday, hasReminders { out.append(.emlekeztetok) }   // what rings today, beside the day's other small steps
    if isToday, hasSzokasok { out.append(.szokasok) }
    if isToday, rutin != nil { out.append(running ? .rutinScene : .rutinCard) }
    if isToday, hasSzakertok { out.append(.szakertok) }
    if hasBrief { out.append(.timeline) }
    return out
}
