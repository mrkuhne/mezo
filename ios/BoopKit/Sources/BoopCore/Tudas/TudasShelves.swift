import Foundation

// „Mit tud rólam Boop” (mezo-r36n9.319) — the pure builder: server facts, people, portrait groups and use → the shelves
// page. Rules: spec 2026-12-10-boop-mit-tud-rolam-design.md §5, §7, §8, §9 and the plan's Global Constraints.

public enum TudasCertainty: String, Codable, Sendable, Equatable {
    case strong, confirmed, once
    public var word: String {
        switch self { case .strong: "erős"; case .confirmed: "megerősödött"; case .once: "egyszer hallottam" }
    }
    public var bars: Int { switch self { case .strong: 3; case .confirmed: 2; case .once: 1 } }
}

public struct TudasUseRow: Equatable, Sendable, Identifiable {
    public var id: String { place }
    public let place: String, label: String, art: String, count: Int
}

public struct TudasRecentLine: Equatable, Sendable, Identifiable {
    public var id: String { "\(dateText)|\(label)|\(question ?? "")" }
    public let dateText: String, label: String, question: String?
}

public struct TudasFactUse: Equatable, Sendable {
    public let total: Int
    public let rows: [TudasUseRow]
    public let lastUsedAt: Date?
    public let recent: [TudasRecentLine]
}

public struct TudasFact: Identifiable, Equatable, Sendable {
    public let id: String
    public let text: String
    public let topic: String
    public let sourceWord: String
    public let sourceArt: String
    public let createdAt: Date?
    public let muted: Bool
    public let certainty: TudasCertainty
    public let confirmations: Int
    public let ownerConfirmed: Bool
    public let patternTitle: String?
    public let use: TudasFactUse?
    /// A person's fact: the person's id (person facts have no certainty or use).
    public let personID: String?
    /// Atlas 3.3 (mezo-r36n9.485.11): the earlier versions, newest first (empty while the server's switch is off).
    public var earlier: [TudasEarlier] = []
    /// A fact whose validity is over; its line is „nov. 28-ig · lezártad”. Both nil/false for a current fact.
    public var ended: Bool = false
    public var endedLine: String? = nil
    /// The ended fact can be made current again („Megint igaz”, mezo-r36n9.485.25).
    public var canReopen: Bool = false
    /// On a let-go fact about a person (mezo-r36n9.485.52): whose it is, and the sentence that stands in its place now.
    public var personName: String? = nil
    public var replacedByText: String? = nil
}

/// One earlier version of a fact: the dated caption („nov. 28-ig · újabb váltotta”) and the old wording.
public struct TudasEarlier: Identifiable, Equatable, Sendable {
    /// The sentence itself (the server lists each wording once), so a row keeps its identity when another one goes.
    public var id: String { text }
    public let whenText: String, text: String
    /// One VoiceOver label for the row.
    public var spoken: String { "Korábban, \(whenText): \(text)" }
}

public struct TudasGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let art: String
    public let topic: String
    public let facts: [TudasFact]
}

public struct TudasTopic: Identifiable, Equatable, Sendable {
    public var id: String { key }
    public let key: String, name: String
    public let groups: [TudasGroup]
    public var count: Int { groups.reduce(0) { $0 + $1.facts.count } }
    public var usedCount: Int { groups.reduce(0) { $0 + $1.facts.filter { !$0.muted }.count } }
}

public struct TudasFactRef: Identifiable, Equatable, Sendable {
    public var id: String { fact.id }
    public let fact: TudasFact
    public let groupID: String
}

public struct TudasPerson: Identifiable, Equatable, Sendable {
    public let id: String, name: String, initial: String, relationship: String?
    public let facts: [TudasFact]
    /// The person as a deck: one group of their facts.
    public var group: TudasGroup { TudasGroup(id: "person|\(id)", name: name, art: "ikon-chat", topic: "people", facts: facts) }
}

public struct TudasPage: Equatable, Sendable {
    public let portrait: String?
    public let generatedAt: Date?
    public let topics: [TudasTopic]
    public let fresh: [TudasFactRef]
    public let mostUsed: [TudasFactRef]
    public let unused: [TudasFactRef]
    public let reviewQueue: [TudasFactRef]
    public let people: [TudasPerson]
    /// Atlas 3.3: facts whose validity is over, as one group „Már nem érvényes”, newest-ended first; nil when none.
    public var ended: TudasGroup? = nil
    public var endedRefs: [TudasFactRef] { ended.map { g in g.facts.map { TudasFactRef(fact: $0, groupID: g.id) } } ?? [] }
    public var factCount: Int { topics.reduce(0) { $0 + $1.count } }
    public var isEmpty: Bool { factCount == 0 && people.isEmpty && ended == nil }
    public var hasUsage: Bool { topics.contains { $0.groups.contains { $0.facts.contains { $0.use != nil } } } }

    public func group(_ id: String) -> TudasGroup? {
        if let g = topics.lazy.flatMap(\.groups).first(where: { $0.id == id }) { return g }
        if let ended, ended.id == id { return ended }
        return people.first { "person|\($0.id)" == id }?.group
    }
}

public enum DeckIndicator: Equatable, Sendable {
    case dots(count: Int, index: Int)
    case text(String)
}

public enum TudasShelves {
    public static let topicOrder: [(key: String, name: String)] = [
        ("health", "Egészség"), ("train", "Edzés"), ("fuel", "Étkezés"), ("life", "Életmód"),
    ]
    static let hiddenReasons: Set<String> = ["refuted", "superseded", "merged"]
    public static let freshDays = 14
    public static let shelfMax = 6
    public static let reviewMax = 10
    public static let otherName = "Egyéb"
    public static let endedGroupID = "ended"
    public static let endedName = "Már nem érvényes"

    public static func build(facts: [KnowledgeFact], people: [PersonSummary], portrait: KnowledgePortrait?,
                             usage: [FactUsage], now: Date) -> TudasPage {
        let useByID = Dictionary(usage.map { ($0.factId, $0) }, uniquingKeysWith: { a, _ in a })
        let shown = facts.filter { f in !(f.mutedReason.map(hiddenReasons.contains) ?? false) && !f.text.isEmpty }
        // A fact whose validity is over leaves every current shelf (and the review) for the one „Már nem érvényes” shelf.
        let visible = shown.filter { $0.ended != true }
        let gone = shown.filter { $0.ended == true }
        let year = Calendar.current.component(.year, from: now)
        let made: [String: TudasFact] = Dictionary(visible.map { ($0.id, fact($0, use: useByID[$0.id], thisYear: year)) }, uniquingKeysWith: { a, _ in a })
        let strength: (KnowledgeFact, KnowledgeFact) -> Bool = { a, b in
            if a.reinforcementCount != b.reinforcementCount { return a.reinforcementCount > b.reinforcementCount }
            return (a.createdAt ?? .distantPast) > (b.createdAt ?? .distantPast)
        }

        var groupOf: [String: String] = [:]
        var topics: [TudasTopic] = []
        for (key, name) in topicOrder {
            let mine = visible.filter { normalizedTopic($0.category) == key }.sorted(by: strength)
            guard !mine.isEmpty else { continue }
            let mineIDs = Set(mine.map(\.id))
            var claimed = Set<String>()
            var groups: [TudasGroup] = []
            var names = Set<String>([otherName])
            for g in portrait?.groups ?? [] where g.topic == key {
                // a repeated name (or one called „Egyéb”) would collide with another group's id: its facts go to the rest
                guard names.insert(g.name).inserted else { continue }
                let ids = g.factIds.filter { mineIDs.contains($0) && !claimed.contains($0) }
                guard !ids.isEmpty else { continue }
                claimed.formUnion(ids)
                let ordered = mine.filter { ids.contains($0.id) }
                groups.append(group(id: "\(key)|\(g.name)", name: g.name, art: g.art, topic: key, ordered, made))
            }
            let rest = mine.filter { !claimed.contains($0.id) }
            if !rest.isEmpty {
                groups.append(group(id: "\(key)|\(otherName)", name: otherName, art: "ikon-facts", topic: key, rest, made))
            }
            for g in groups { for f in g.facts { groupOf[f.id] = g.id } }
            topics.append(TudasTopic(key: key, name: name, groups: groups))
        }

        func ref(_ f: KnowledgeFact) -> TudasFactRef? {
            guard let made = made[f.id], let gid = groupOf[f.id] else { return nil }
            return TudasFactRef(fact: made, groupID: gid)
        }
        let cutoff = now.addingTimeInterval(-Double(freshDays) * 86_400)
        let newestFirst = visible.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        let fresh = newestFirst.filter { ($0.createdAt ?? .distantPast) >= cutoff }.prefix(shelfMax).compactMap(ref)
        let used = visible.filter { (useByID[$0.id]?.total ?? 0) > 0 }
            .sorted { (useByID[$0.id]?.total ?? 0) > (useByID[$1.id]?.total ?? 0) }
        let mostUsed = used.prefix(shelfMax).compactMap(ref)
        let unused = usage.isEmpty ? [] : visible.filter { (useByID[$0.id]?.total ?? 0) == 0 && $0.includeInPrompt }
            .sorted(by: strength).prefix(shelfMax).compactMap(ref)
        let review = newestFirst.filter { $0.reinforcementCount == 0 && $0.ownerConfirmedAt == nil && $0.includeInPrompt }
            .prefix(reviewMax).compactMap(ref)

        let persons = people.compactMap { p -> TudasPerson? in
            let fs = p.facts.filter(\.active).map { personFact($0) }
            guard !p.name.isEmpty else { return nil }
            return TudasPerson(id: p.id, name: p.name, initial: p.initial, relationship: p.relationshipHu, facts: fs)
        }

        var page = TudasPage(portrait: portrait?.text, generatedAt: portrait?.generatedAt, topics: topics, fresh: fresh,
                             mostUsed: mostUsed, unused: unused, reviewQueue: review, people: persons)
        // mezo-r36n9.485.52: what Atlas let go about a person joins the same shelf, by the day it ended
        var ended = gone.map { (day: $0.validTo ?? "", fact: fact($0, use: nil, thisYear: year)) }
        for p in people where !p.name.isEmpty {
            ended += p.letGoFacts.filter { !$0.text.isEmpty }.map { f in
                let day = f.retiredAt.map(localDay) ?? ""
                return (day, letGoFact(f, person: p, day: day, thisYear: year))
            }
        }
        if !ended.isEmpty {
            let sorted = ended.enumerated().sorted { a, b in
                a.element.day != b.element.day ? a.element.day > b.element.day : a.offset < b.offset
            }
            page.ended = TudasGroup(id: endedGroupID, name: endedName, art: "ikon-facts", topic: "life",
                                    facts: sorted.map(\.element.fact))
        }
        return page
    }

    static func normalizedTopic(_ category: String) -> String {
        topicOrder.contains { $0.key == category } ? category : "life"
    }

    private static func group(id: String, name: String, art: String, topic: String, _ facts: [KnowledgeFact],
                              _ made: [String: TudasFact]) -> TudasGroup {
        let fs = facts.compactMap { made[$0.id] }
        // Owner-muted facts sit at the end of their group, dimmed.
        return TudasGroup(id: id, name: name, art: art, topic: topic, facts: fs.filter { !$0.muted } + fs.filter(\.muted))
    }

    static func fact(_ f: KnowledgeFact, use: FactUsage?, thisYear: Int? = nil) -> TudasFact {
        TudasFact(id: f.id, text: f.text, topic: normalizedTopic(f.category),
                  sourceWord: f.autoLearned.flatMap(autoWord) ?? sourceWord(f.source),
                  sourceArt: sourceArt(f.source), createdAt: f.createdAt, muted: !f.includeInPrompt,
                  certainty: certainty(f), confirmations: f.reinforcementCount, ownerConfirmed: f.ownerConfirmedAt != nil,
                  patternTitle: f.patternTitle, use: use.map(factUse), personID: nil,
                  earlier: f.history.map { h in
                      TudasEarlier(whenText: whenLine(until: h.until, how: h.how, thisYear: thisYear), text: h.text)
                  },
                  ended: f.ended == true,
                  endedLine: f.ended == true ? whenLine(until: f.validTo, how: f.endedHow, thisYear: thisYear) : nil,
                  canReopen: f.ended == true && f.canReopen == true)
    }

    /// „nov. 28-ig” from `yyyy-MM-dd`: the short date without the day's full stop, then „-ig”. A day of another year
    /// than `thisYear` says its year too („2025. nov. 28-ig”).
    public static func untilWord(_ day: String, thisYear: Int? = nil) -> String {
        var d = shortDate(day)
        if d.hasSuffix(".") { d.removeLast() }
        if let thisYear, let year = Int(day.prefix(4)), year != thisYear { d = "\(year). \(d)" }
        return d + "-ig"
    }

    /// How a version stopped being the current one; an unknown (or missing) word is „megváltozott”.
    public static func howWord(_ how: String?) -> String {
        switch how {
        case "replaced": "újabb váltotta"
        case "corrected": "javítottad"
        case "refined": "pontosítottad"
        case "edited": "átírtad"
        case "closed": "lezártad"
        case "expired": "lejárt"
        case "merged": "összevontam"
        case "retracted": "szerinted nem igaz"
        default: "megváltozott"
        }
    }

    /// The dated caption: „nov. 28-ig · újabb váltotta”; without a day just the how-word.
    public static func whenLine(until: String?, how: String?, thisYear: Int? = nil) -> String {
        guard let until, !until.isEmpty else { return howWord(how) }
        return "\(untilWord(until, thisYear: thisYear)) · \(howWord(how))"
    }

    static func letGoFact(_ f: PersonFact, person: PersonSummary, day: String, thisYear: Int?) -> TudasFact {
        var fact = personFact(f)
        fact.ended = true
        fact.canReopen = true
        fact.endedLine = whenLine(until: day, how: f.retiredHow, thisYear: thisYear)
        fact.personName = person.name
        fact.replacedByText = f.replacedByText
        return fact
    }

    /// The owner's own calendar day of a moment, `yyyy-MM-dd`.
    static func localDay(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func personFact(_ f: PersonFact) -> TudasFact {
        TudasFact(id: f.id, text: f.text, topic: "people", sourceWord: "beszélgetésből", sourceArt: "ikon-chat",
                  createdAt: f.createdAt, muted: !f.includeInPrompt, certainty: .once, confirmations: 0,
                  ownerConfirmed: false, patternTitle: nil, use: nil, personID: f.personId)
    }

    public static func certainty(_ f: KnowledgeFact) -> TudasCertainty {
        if f.ownerConfirmedAt != nil || f.source == "manual" || f.source == "question" || f.reinforcementCount >= 3 { return .strong }
        return f.reinforcementCount >= 1 ? .confirmed : .once
    }

    public static func sourceWord(_ source: String) -> String {
        switch source {
        case "chat", "team_chat": "beszélgetésből"
        case "pattern": "egy észrevételből"
        case "manual": "te írtad"
        case "weekly_review": "heti átnézésből"
        case "question": "egy kérdésre válaszoltad"
        case "person_fact": "egy emberről szóló beszélgetésből"
        case "merge": "összevont tény"
        default: "Boop tanulta"
        }
    }

    /// Atlas 2.3 (mezo-r36n9.485.7): a fact persisted without his yes says so — „magától tanultam” (the risk policy)
    /// or „te kérted” („jegyezd meg”); the fact's existing „Felejtsd el” revokes it.
    public static func autoWord(_ autoLearned: String) -> String? {
        switch autoLearned {
        case "auto": "magától tanultam"
        case "remember": "te kérted"
        default: nil
        }
    }

    public static func sourceArt(_ source: String) -> String {
        switch source {
        case "chat", "team_chat", "person_fact": "ikon-chat"
        case "pattern": "ikon-trend"
        case "manual": "ikon-text"
        case "weekly_review": "ikon-journal"
        case "question": "ikon-question"
        default: "ikon-facts"
        }
    }

    public static let places: [(key: String, label: String, art: String)] = [
        ("morning", "reggeli üzenet", "ikon-morning"), ("chat", "beszélgetés", "ikon-chat"),
        ("weekly", "heti összefoglaló", "ikon-journal"), ("learning", "új dolgok felismerése", "ikon-search"),
        ("daySummary", "a napod összefoglalása", "ikon-evening"), ("background", "háttérelemzés", "ikon-trend"),
    ]

    public static func placeLabel(_ key: String) -> String { places.first { $0.key == key }?.label ?? "háttérelemzés" }

    static func factUse(_ u: FactUsage) -> TudasFactUse {
        let rows = places.compactMap { p -> TudasUseRow? in
            let n = u.places[p.key] ?? 0
            return n > 0 ? TudasUseRow(place: p.key, label: p.label, art: p.art, count: n) : nil
        }.sorted { $0.count > $1.count }
        let recent = u.recent.prefix(3).map { r in
            TudasRecentLine(dateText: shortDate(r.date), label: placeLabel(r.place),
                            question: r.place == "chat" ? r.question.flatMap { $0.isEmpty ? nil : $0 } : nil)
        }
        return TudasFactUse(total: u.total, rows: rows, lastUsedAt: u.lastUsedAt, recent: Array(recent))
    }

    static let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

    /// „dec. 9.” from `yyyy-MM-dd` (or the text itself when it is not a date).
    public static func shortDate(_ day: String) -> String {
        let p = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return day }
        return "\(months[p[1] - 1]) \(p[2])."
    }

    public static func shortDate(_ date: Date?, calendar: Calendar = .current) -> String? {
        guard let date else { return nil }
        let c = calendar.dateComponents([.month, .day], from: date)
        guard let m = c.month, let d = c.day else { return nil }
        return "\(months[m - 1]) \(d)."
    }

    /// „ma”, „tegnap”, otherwise the short date.
    public static func relativeDay(_ date: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard let date else { return nil }
        if calendar.isDate(date, inSameDayAs: now) { return "ma" }
        if let y = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: y) { return "tegnap" }
        return shortDate(date, calendar: calendar)
    }

    /// Dots up to twelve facts; above that a „7 / 41” counter (Review Focus 1).
    public static func deckIndicator(count: Int, index: Int) -> DeckIndicator {
        count <= 12 ? .dots(count: count, index: index) : .text("\(index + 1) / \(count)")
    }
}
