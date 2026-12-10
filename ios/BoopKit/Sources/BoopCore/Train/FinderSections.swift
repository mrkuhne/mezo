import Foundation

// The finder's one pure step (mezo-r36n9.372, spec §2, §8.1, §8.4): filters + exclusions + the server's suggestions
// → Ajánlom / Legutóbb csináltad / one section per muscle group. Ranking stays the server's; this only orders.

public enum FinderMode: Sendable, Equatable {
    /// Egyedi edzés and the mezociklus day: tick several, confirm once.
    case add
    /// Swap one row of the plan.
    case replacePlan
    /// Swap during a workout.
    case replaceNow

    public var isMulti: Bool { self == .add }
}

public struct FinderFilters: Equatable, Sendable {
    public var query: String
    /// `SubMuscles` group ids.
    public var groups: Set<String>
    /// Fine tokens; narrow only the group they belong to.
    public var parts: Set<String>
    /// Per search, never saved (spec §8.4/5).
    public var gymOnly: Bool
    public var doneOnly: Bool

    public init(query: String = "", groups: Set<String> = [], parts: Set<String> = [], gymOnly: Bool = true,
                doneOnly: Bool = false) {
        self.query = query; self.groups = groups; self.parts = parts; self.gymOnly = gymOnly; self.doneOnly = doneOnly
    }

    /// Something the „Szűrők törlése" link would clear (the gym toggle has its own line).
    public var isNarrowed: Bool { !query.isEmpty || !groups.isEmpty || !parts.isEmpty || doneOnly }
}

/// One server suggestion, already mapped to words.
public struct FinderSuggestion: Sendable, Identifiable, Equatable {
    public let id: UUID
    public let reason: String
    /// „nincs hozzá eszközöd" / „legutóbb fájt" from the server's label.
    public let label: String?
    public init(id: UUID, reason: String, label: String?) { self.id = id; self.reason = reason; self.label = label }
}

public struct FinderSection: Identifiable, Sendable {
    public enum Kind: Hashable, Sendable { case suggested, recent, group(String) }
    public let kind: Kind
    public let items: [FinderItem]
    public var id: Kind { kind }
}

public struct FinderResult: Sendable {
    public let sections: [FinderSection]
    /// Rows in the group sections (what the summary line counts).
    public let shownCount: Int
    /// Rows the gym toggle left out.
    public let hiddenByGym: Int
}

public let finderRecentCap = 8

public func finderSections(items: [FinderItem], history: FinderHistory, filters: FinderFilters,
                           excludedIds: Set<UUID>, excludedNames: Set<String>, suggestions: [FinderSuggestion],
                           lacks: (FinderItem) -> Bool) -> FinderResult {
    let names = Set(excludedNames.map(finderFold))
    let q = finderFold(filters.query.trimmingCharacters(in: .whitespaces))
    let pool = items.filter { !excludedIds.contains($0.id) && !names.contains(finderFold($0.name)) }

    func passes(_ i: FinderItem) -> Bool {
        if !q.isEmpty && !i.key.contains(q) { return false }
        if !filters.groups.isEmpty && !filters.groups.contains(i.group) { return false }
        let groupParts = filters.parts.filter { FinderItem.group(of: $0) == i.group }
        if !groupParts.isEmpty && !groupParts.contains(i.muscle.lowercased()) { return false }
        if filters.doneOnly && (history.of(i.id)?.sessionCount ?? 0) == 0 { return false }
        return true
    }

    let matching = pool.filter(passes)
    let shown = filters.gymOnly ? matching.filter { !lacks($0) } : matching
    var sections: [FinderSection] = []

    if q.isEmpty {
        let byId = Dictionary(pool.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let s = suggestions.compactMap { byId[$0.id] }
        if !s.isEmpty { sections.append(FinderSection(kind: .suggested, items: s)) }

        let recent = shown.filter { history.of($0.id) != nil }.sorted { a, b in
            let ra = history.of(a.id)!, rb = history.of(b.id)!
            switch (ra.last?.date, rb.last?.date) {
            case let (da?, db?) where da != db: return da > db
            case (.some, nil): return true
            case (nil, .some): return false
            default:
                if ra.sessionCount != rb.sessionCount { return ra.sessionCount > rb.sessionCount }
                return a.name.compare(b.name, locale: Locale(identifier: "hu")) == .orderedAscending
            }
        }
        if !recent.isEmpty { sections.append(FinderSection(kind: .recent, items: Array(recent.prefix(finderRecentCap)))) }
    }

    for g in SubMuscles.groups {
        let rows = shown.filter { $0.group == g.id }
            .sorted { $0.name.compare($1.name, locale: Locale(identifier: "hu")) == .orderedAscending }
        if !rows.isEmpty { sections.append(FinderSection(kind: .group(g.id), items: rows)) }
    }
    return FinderResult(sections: sections, shownCount: shown.count, hiddenByGym: matching.count - shown.count)
}

/// The add mode's picks, one per exercise, in pick order.
public struct FinderSelection: Equatable, Sendable {
    public private(set) var ids: [UUID] = []
    public init(_ ids: [UUID] = []) { self.ids = ids }
    public mutating func toggle(_ id: UUID) {
        if let i = ids.firstIndex(of: id) { ids.remove(at: i) } else { ids.append(id) }
    }
    public func contains(_ id: UUID) -> Bool { ids.contains(id) }
    public var count: Int { ids.count }
    public var isEmpty: Bool { ids.isEmpty }
    public mutating func clear() { ids = [] }
}
