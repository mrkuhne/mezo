import Foundation

// „A heted” (mezo-r36n9.320) — the pure rules: which week, what is asked, in what order, the numbers, the streak and
// the reward. Spec `docs/superpowers/specs/2026-12-10-boop-a-heted-design.md` §11–§12.

/// What he answered on one card. `refined` carries his own wording (facts and life events only).
public enum AHetedVerdict: Codable, Equatable, Hashable, Sendable {
    case yes, watch, no
    /// „Mindkettő igaz” on a card with `canKeepBoth`: the sentence is learned and the fact it names stays too.
    case both
    case refined(String)
}

/// One card of a deck: a pattern („Új minták”) or a fact / life-event candidate („Ezt tanultam rólad”).
public struct AHetedAsk: Codable, Equatable, Hashable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case pattern, fact, lifeEvent }
    public let id: String
    public let kind: Kind
    public let eyebrow: String
    public let title: String
    public let detail: String?
    /// A merge proposal's originals, which „Igen” puts to rest (mezo-r36n9.606); nil for every other card, and in a
    /// week cached before the field existed.
    public let mergeSources: [String]?
    /// The server cannot tell whether the sentence replaces the fact it names (mezo-r36n9.485.25): the card also offers
    /// „Mindkettő igaz”. nil in a week cached before the field existed.
    public let canKeepBoth: Bool?
    public init(id: String, kind: Kind, eyebrow: String, title: String, detail: String? = nil, mergeSources: [String]? = nil,
                canKeepBoth: Bool? = nil) {
        self.id = id; self.kind = kind; self.eyebrow = eyebrow; self.title = title; self.detail = detail
        self.mergeSources = mergeSources; self.canKeepBoth = canKeepBoth
    }
    public var isPattern: Bool { kind == .pattern }
    public var isMerge: Bool { mergeSources != nil }
}

/// A tile of „A heted röviden”.
public struct AHetedNumber: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let value: String
    public let label: String
    public init(id: String, value: String, label: String) { self.id = id; self.value = value; self.label = label }
}

/// What the reward screen shows after „Kész a hetem”.
public struct AHetedRewardSummary: Equatable, Sendable {
    public let patternsAnswered: Int, patternsTotal: Int, patternsYes: Int, patternsWatch: Int
    public let aboutAnswered: Int, aboutTotal: Int, aboutKept: Int
    public let rejected: Int
    /// What he accepted, in his wording when he refined it — „Mostantól erre építek”.
    public let builtOn: [String]
    /// Unanswered cards — they come back next week.
    public let waiting: Int
}

public enum AHetedCaps {
    public static let patterns = 3
    public static let candidates = 5
    public static let patternStaleDays = 30.0
}

// MARK: Week keys

private func mondayCalendar(_ calendar: Calendar) -> Calendar {
    var c = calendar; c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; return c
}

private func dayFormatter(_ calendar: Calendar) -> DateFormatter {
    let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone
    f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
}

func aHetedDate(_ key: String, calendar: Calendar) -> Date? { dayFormatter(calendar).date(from: key) }
func aHetedKey(_ date: Date, calendar: Calendar) -> String { dayFormatter(calendar).string(from: date) }

/// The Monday of the last finished Monday–Sunday week, in the phone's calendar: the week „A heted” reviews.
public func aHetedReviewedWeek(today: Date, calendar: Calendar = .current) -> String {
    let c = mondayCalendar(calendar)
    let thisMonday = c.dateInterval(of: .weekOfYear, for: today)?.start ?? c.startOfDay(for: today)
    return aHetedKey(c.date(byAdding: .day, value: -7, to: thisMonday) ?? thisMonday, calendar: c)
}

/// `monday` shifted by whole weeks.
public func aHetedAddWeeks(_ monday: String, _ weeks: Int, calendar: Calendar = .current) -> String {
    guard let d = aHetedDate(monday, calendar: calendar),
          let moved = calendar.date(byAdding: .day, value: 7 * weeks, to: d) else { return monday }
    return aHetedKey(moved, calendar: calendar)
}

/// „A hónapod”: the month before, only when the card's Monday (reviewed + 7) is that month's first Monday.
public func aHetedMonthStart(forReviewed monday: String, calendar: Calendar = .current) -> String? {
    guard let d = aHetedDate(monday, calendar: calendar),
          let cardDay = calendar.date(byAdding: .day, value: 7, to: d),
          calendar.component(.day, from: cardDay) <= 7,
          let prev = calendar.date(byAdding: .month, value: -1, to: cardDay) else { return nil }
    let comps = calendar.dateComponents([.year, .month], from: prev)
    return String(format: "%04d-%02d-01", comps.year ?? 0, comps.month ?? 0)
}

/// „dec. 1–7.” / „nov. 30. – dec. 6.” — the reviewed week's range.
public func aHetedRange(_ monday: String, calendar: Calendar = .current) -> String {
    guard let d = aHetedDate(monday, calendar: calendar), let end = calendar.date(byAdding: .day, value: 6, to: d) else { return monday }
    let months = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
    let m1 = calendar.component(.month, from: d), m2 = calendar.component(.month, from: end)
    let d1 = calendar.component(.day, from: d), d2 = calendar.component(.day, from: end)
    return m1 == m2 ? "\(months[m1 - 1]) \(d1)–\(d2)." : "\(months[m1 - 1]) \(d1). – \(months[m2 - 1]) \(d2)."
}

// MARK: Decks

/// „Új minták”: every pattern still waiting for his word (`proposed`, seen in the last 30 days), the best supported
/// first — Boop's own belief, then how many nights proved it, then the newest. A „Figyeljük” pattern (`monitoring`)
/// is not asked again: Boop keeps testing it and it sits on the „Figyelem” shelf (mezo-r36n9.401).
public func aHetedPatternPool(_ patterns: [AHetedPattern], now: Date) -> [AHetedAsk] {
    patterns
        .filter { $0.status == "proposed" }
        .filter { p in p.lastDetectedAt.map { now.timeIntervalSince($0) <= AHetedCaps.patternStaleDays * 86_400 } ?? true }
        .sorted { a, b in
            let ba = a.belief ?? a.confidence ?? 0, bb = b.belief ?? b.confidence ?? 0
            if ba != bb { return ba > bb }
            if a.hits != b.hits { return a.hits > b.hits }
            return (a.lastDetectedAt ?? .distantPast) > (b.lastDetectedAt ?? .distantPast)
        }
        .map { AHetedAsk(id: $0.id, kind: .pattern, eyebrow: $0.categoryLabel ?? "Minta", title: $0.title,
                         detail: $0.mechanism) }
}

/// The deck itself: the first three of the pool (more only when he asks for them — `AHetedStore.morePatterns`).
public func aHetedPatternAsks(_ patterns: [AHetedPattern], now: Date) -> [AHetedAsk] {
    Array(aHetedPatternPool(patterns, now: now).prefix(AHetedCaps.patterns))
}

/// „Figyelem”: the patterns he said „Figyeljük” to (or Boop already saw hold once), the most proven first.
public func aHetedWatched(_ patterns: [AHetedPattern]) -> [AHetedPattern] {
    Array(patterns.filter { $0.status == "monitoring" }.sorted { $0.hits > $1.hits }.prefix(6))
}

/// „Ezt váltja: …” — what accepting a proposal would replace; the same words on every surface that shows one.
public func replacesLine(_ old: String) -> String { "Ezt váltja: \(old)" }

/// Atlas 2.2: the line under a proposal — the server's own („Ezt pontosítja / zárja le: …”) when it sent one, else
/// the 1.2 „Ezt váltja: …” built from the replaced text (an older server sends only that).
public func proposalNote(relationLine: String?, replaces: String?) -> String? {
    relationLine ?? replaces.map(replacesLine)
}

/// „Ezt tanultam rólad”: the reviewed week's weekly-review candidates first, then everything else (chat, merge,
/// life events) newest first, at most 5.
public func aHetedCandidateAsks(facts: [FactCandidate], events: [AHetedLifeEvent], reviewed: String) -> [AHetedAsk] {
    struct Row { let ask: AHetedAsk; let ownWeek: Bool; let at: Date }
    let factRows = facts.map { f in
        Row(ask: AHetedAsk(id: f.id, kind: .fact, eyebrow: factEyebrow(f.source), title: f.text,
                           detail: proposalNote(relationLine: f.relationLine, replaces: f.replacesText) ?? f.evidence,
                           mergeSources: f.source == "merge" ? f.mergeSources : nil,
                           canKeepBoth: f.canKeepBoth ? true : nil),
            ownWeek: f.source == "weekly_review" && f.weekStart == reviewed, at: f.createdAt ?? .distantPast)
    }
    let eventRows = events.map { e in
        Row(ask: AHetedAsk(id: e.id, kind: .lifeEvent, eyebrow: "Életesemény", title: e.cardSentence ?? e.title, detail: e.summary),
            ownWeek: false, at: e.createdAt ?? .distantPast)
    }
    return (factRows + eventRows)
        .sorted { a, b in a.ownWeek != b.ownWeek ? a.ownWeek : a.at > b.at }
        .prefix(AHetedCaps.candidates)
        .map(\.ask)
}

/// What „Igen” does on a merge card, above the facts it would replace.
public func aHetedMergeLine(_ count: Int) -> String {
    switch count {
    case 1: "Ez a mondat lépne ennek a helyére:"
    case 2: "Ez az egy mondat lépne e kettő helyére:"
    case 3: "Ez az egy mondat lépne e három helyére:"
    default: "Ez az egy mondat lépne ezek helyére:"
    }
}

private func factEyebrow(_ source: String) -> String {
    switch source {
    case "weekly_review": "A heti átnézésből"
    case "chat": "Beszélgetésből"
    case "merge": "Összevonnám"
    default: "Tanultam rólad"
    }
}

/// „Megtartott minták”: confirmed patterns, the best proven first.
public func aHetedKept(_ patterns: [AHetedPattern]) -> [AHetedPattern] {
    Array(patterns.filter { $0.status == "confirmed" }.sorted { $0.hits > $1.hits }.prefix(6))
}

// MARK: Numbers

/// „A heted röviden” tiles; a tile without data is not drawn. Best / hardest day need at least 3 scored days.
public func aHetedNumbers(_ week: AHetedMeWeek, calendar: Calendar = .current) -> [AHetedNumber] {
    var out: [AHetedNumber] = []
    let workouts = week.days.reduce(0) { $0 + $1.workouts }
    if workouts > 0 { out.append(.init(id: "workouts", value: "\(workouts)×", label: "edzés a héten")) }
    if let m = week.avgSleepMin, m > 0 {
        let mins = Int(m.rounded())
        out.append(.init(id: "sleep", value: "\(mins / 60) ó \(mins % 60) p", label: "átlagos alvás"))
    }
    let scored = week.days.filter { $0.score != nil }
    if scored.count >= 3, let best = scored.max(by: { $0.score! < $1.score! }),
       let worst = scored.min(by: { $0.score! < $1.score! }), best.date != worst.date {
        out.append(.init(id: "best", value: weekdayName(best.date, calendar), label: "a legjobb napod"))
        out.append(.init(id: "hardest", value: weekdayName(worst.date, calendar), label: "a legnehezebb napod"))
    }
    if let r = week.checkinRatio, r > 0 {
        out.append(.init(id: "checkins", value: "\(Int((r * 28).rounded()))/28", label: "bejelentkezés"))
    }
    return out
}

private func weekdayName(_ key: String, _ calendar: Calendar) -> String {
    guard let d = aHetedDate(key, calendar: calendar) else { return key }
    let names = ["Vasárnap", "Hétfő", "Kedd", "Szerda", "Csütörtök", "Péntek", "Szombat"]
    return names[calendar.component(.weekday, from: d) - 1]
}

// MARK: Progress, streak, reward

/// The dock's step count: every card plus the Heti tanulás review when the week has one.
public func aHetedSteps(asks: Int, hasHeti: Bool) -> Int { asks + (hasHeti ? 1 : 0) }

/// Consecutive closed weeks ending with `through` (0 when that week was not closed).
public func aHetedStreak(done: Set<String>, through monday: String, calendar: Calendar = .current) -> Int {
    var n = 0, week = monday
    while done.contains(week), n < 520 { n += 1; week = aHetedAddWeeks(week, -1, calendar: calendar) }
    return n
}

public func aHetedReward(asks: [AHetedAsk], verdicts: [String: AHetedVerdict]) -> AHetedRewardSummary {
    let patterns = asks.filter(\.isPattern), about = asks.filter { !$0.isPattern }
    func v(_ a: AHetedAsk) -> AHetedVerdict? { verdicts[a.id] }
    let builtOn = asks.compactMap { a -> String? in
        switch v(a) {
        case .yes?, .both?: a.title
        case .refined(let text)?: text
        default: nil
        }
    }
    return AHetedRewardSummary(
        patternsAnswered: patterns.filter { v($0) != nil }.count, patternsTotal: patterns.count,
        patternsYes: patterns.filter { v($0) == .yes }.count, patternsWatch: patterns.filter { v($0) == .watch }.count,
        aboutAnswered: about.filter { v($0) != nil }.count, aboutTotal: about.count,
        aboutKept: about.filter { if case .refined = v($0) { true } else { v($0) == .yes || v($0) == .both } }.count,
        rejected: asks.filter { v($0) == .no }.count,
        builtOn: builtOn, waiting: asks.filter { v($0) == nil }.count)
}

/// The text with a soft hyphen at the Hungarian syllable breaks of its long words. The display face breaks a word that
/// does not fit at any letter („Laktózérzéken / y"), and the system's own Hungarian breaks are wrong too often
/// („neheze-bben", „érzéke-ny"). A soft hyphen shows only where the line really breaks.
public func aHetedSoftHyphens(_ text: String, minLetters: Int = 10) -> String {
    text.split(separator: " ", omittingEmptySubsequences: false)
        .map { word in
            // „szénhidrát-bevitel" breaks at its own hyphen, so its halves are handled one by one
            word.split(separator: "-", omittingEmptySubsequences: false)
                .map { $0.count >= minLetters ? hungarianSyllables(String($0)).map(glued).joined(separator: "\u{00AD}") : String($0) }
                .joined(separator: "-")
        }
        .joined(separator: " ")
}

/// One syllable with a word joiner between its letters: iOS adds its own breaks beside the soft hyphens otherwise.
private func glued(_ syllable: String) -> String { syllable.map(String.init).joined(separator: "\u{2060}") }

/// The school rule: between two vowels the last consonant opens the next syllable, and a two-letter consonant (sz, gy…)
/// is one. No break where the spelling would change („hosszú" is „hosz-szú") and none that leaves a single letter alone.
/// A verb prefix before a vowel stays whole („meg-említ", „el-alszom", „fel-ébred"), and so does „élet-esemény".
func hungarianSyllables(_ word: String) -> [String] {
    let lower = word.lowercased()
    for (prefix, starts) in [("meg", ["mega", "megá", "mege", "megé", "megi", "megí", "mego", "megö", "megu", "megú", "megü"]),
                             ("el", ["elal"]), ("fel", ["feléb", "felál"]), ("élet", ["életese"])]
    where lower.count > prefix.count + 2 && starts.contains(where: lower.hasPrefix) && !lower.hasPrefix("megint") {
        return [String(word.prefix(prefix.count))] + hungarianSyllables(String(word.dropFirst(prefix.count)))
    }
    let letters = Array(word), low = letters.map { Character($0.lowercased()) }
    let isVowel = low.map { "aáeéiíoóöőuúüű".contains($0) }
    let pairs: Set<String> = ["cs", "dz", "gy", "ly", "ny", "sz", "ty", "zs"]
    let vowels = low.indices.filter { isVowel[$0] }
    var cuts: [Int] = []
    for (a, b) in zip(vowels, vowels.dropFirst()) {
        guard low[(a + 1)..<b].allSatisfy(\.isLetter) else { continue }
        var cut = max(a + 1, b - 1)
        // the z of „egészség" and „igazság" belongs to the letter before it, not to a zs
        let suffix = b + 1 < low.count && low[b - 1] == "s" && low[b - 2] == "z" && "áé".contains(low[b]) && low[b + 1] == "g"
        if b - a > 3, String(low[(b - 3)..<b]) == "dzs" {
            cut = b - 3
        } else if b - a > 2, !suffix, pairs.contains(String(low[(b - 2)..<b])) {
            cut = b - 2
            if b - a > 3, low[b - 3] == low[b - 2] { continue }   // ssz, ggy, nny: the spelling would change
        }
        if cut >= 2, letters.count - cut >= 2, cut - (cuts.last ?? 0) >= 2 { cuts.append(cut) }
    }
    return zip([0] + cuts, cuts + [letters.count]).map { String(letters[$0..<$1]) }
}
