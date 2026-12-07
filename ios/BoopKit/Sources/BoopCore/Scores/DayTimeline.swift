import Foundation

/// One entry of the new Ma page's Idővonal (spec §5.2 item 8, `mezo-r36n9.288.3`): the day's events in one
/// chronology — last night's sleep, check-ins, meals, the workout and the sport, tonight's bedtime target.
public struct TimelineEntry: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable { case sleep, checkin, meal, workout, sport, bedtime }
    public let id: String
    public let kind: Kind
    /// "HH:mm"; the sort key (a sleep entry sorts first whatever its clock time).
    public let time: String
    public let title: String
    public let detail: String
    /// Not happened yet (a planned workout, an open check-in, tonight's bedtime).
    public let planned: Bool
}

/// The day's entries in clock order; sleep first. Entries the server has no time for are left out.
public func dayTimeline(_ brief: Brief) -> [TimelineEntry] {
    let d = brief.day
    var out: [TimelineEntry] = []
    if let s = d.sleep {
        let detail = [sleepDuration(s.totalMin), s.wakeup.map { "ébredés \($0)" }].compactMap { $0 }.joined(separator: " · ")
        out.append(.init(id: "sleep", kind: .sleep, time: s.bedtime ?? s.wakeup ?? "", title: "Alvás", detail: detail, planned: false))
    }
    for c in d.checkins {
        let title: String = switch c.slot {
        case .morning: "Reggeli check-in"
        case .midday: "Déli check-in"
        case .afternoon: "Délutáni check-in"
        case .evening: "Esti zárás"
        }
        out.append(.init(id: "checkin-\(c.slot.rawValue)", kind: .checkin, time: c.time, title: title,
                         detail: c.done ? (c.summary ?? "Kész") : "Még hátravan", planned: !c.done))
    }
    for (i, m) in d.meals.enumerated() {
        out.append(.init(id: "meal-\(i)", kind: .meal, time: m.time, title: m.title,
                         detail: "\(m.kcal) kcal · \(m.proteinG) g fehérje", planned: !m.logged))
    }
    if let s = d.session, let t = s.time ?? s.plannedTime {
        let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
        let parts = [minutes.map { "\($0) perc" }, s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat",
                     s.done ? "megvolt" : nil].compactMap { $0 }
        out.append(.init(id: "workout", kind: .workout, time: t, title: s.title, detail: parts.joined(separator: " · "),
                         planned: !s.done))
    }
    for (i, sp) in d.sport.enumerated() {
        let kind = SportKind(wire: sp.sport)
        let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
        let parts = [minutes.map { "\($0) perc" }, sp.done ? "megvolt" : nil].compactMap { $0 }
        out.append(.init(id: "sport-\(i)", kind: .sport, time: sp.time, title: kind.name, detail: parts.joined(separator: " · "),
                         planned: !sp.done))
    }
    if let b = d.bedtimeTarget {
        out.append(.init(id: "bedtime", kind: .bedtime, time: b, title: "Lefekvés", detail: "Ma este ekkorra ágyban", planned: true))
    }
    let sleep = out.filter { $0.kind == .sleep }
    let rest = out.filter { $0.kind != .sleep && !$0.time.isEmpty }
        .enumerated().sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }.map(\.element)
    return sleep + rest
}
