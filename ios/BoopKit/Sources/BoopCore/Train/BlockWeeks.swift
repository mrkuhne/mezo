import Foundation

// A block that alternates two weekly plans (mezo-r36n9.593). Odd block weeks are A, even ones B, by the calendar. It runs
// in full rounds of A + B with one light week after the last (owner, 2026-12-31): 5, 7 or 9 weeks. The light week is
// nobody's turn; it takes A's days, which is what its odd number already says.
// A one-week block has no letter on its days, and nothing here touches it.

public enum BlockWeek: String, CaseIterable, Codable, Sendable, Identifiable {
    case a = "A", b = "B"
    public var id: String { rawValue }
    public var other: BlockWeek { self == .a ? .b : .a }
    /// „A hét"; the letter never ends a line alone.
    public var title: String { "\(rawValue)\u{00A0}hét" }
    /// „az A", „a B".
    public var the: String { self == .a ? "az\u{00A0}A" : "a\u{00A0}B" }
    public static func of(_ week: Int) -> BlockWeek { week.isMultiple(of: 2) ? .b : .a }
}

/// When one of the two weeks comes, seen from where the block stands.
public enum BlockWeekTurn: Equatable, Sendable { case first, now, next, over }

/// One workout of an A–B block with the days it stands on (indices into the draft's days).
public struct DraftWorkout: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let exercises: Int
    public let days: [Int]
}

extension BlockDraft {
    public static let restTitle = "Pihenőnap"
    public static let newTitle = "Új edzés"

    public var alternates: Bool { days.contains { $0.week != nil } }

    /// The day indices of one week; every day of a one-week block.
    public func indices(in week: BlockWeek?) -> [Int] { days.indices.filter { week == nil || days[$0].week == week } }

    /// The same weekday in the other week.
    public func twin(of index: Int) -> Int? {
        guard days.indices.contains(index), let w = days[index].week else { return nil }
        return days.indices.first { days[$0].week == w.other && days[$0].weekday == days[index].weekday }
    }

    /// The block's workouts in the order they first stand in it, each once.
    public var workouts: [DraftWorkout] {
        var order: [String] = [], at: [String: [Int]] = [:]
        for i in days.indices {
            guard let k = days[i].workoutKey else { continue }
            if at[k] == nil { order.append(k) }
            at[k, default: []].append(i)
        }
        return order.compactMap { k in
            guard let list = at[k], let first = list.first else { return nil }
            return DraftWorkout(id: k, title: days[first].title, exercises: days[first].exercises.count, days: list)
        }
    }

    public func workout(at index: Int) -> DraftWorkout? {
        guard days.indices.contains(index), let k = days[index].workoutKey else { return nil }
        return workouts.first { $0.id == k }
    }

    /// When `week` comes: not started yet, running now, still ahead, or no more of it (the light week is nobody's turn).
    public func turn(of week: BlockWeek) -> BlockWeekTurn {
        func has(_ w: Int) -> Bool { .of(w) == week && phaseCurve.indices.contains(w - 1) && phaseCurve[w - 1] != "Deload" }
        if startedWeek == 0 { return .first }
        return has(startedWeek) ? .now : (startedWeek...max(startedWeek, weeks)).contains(where: has) ? .next : .over
    }

    // MARK: a day's workout

    /// Puts one of the block's workouts on a day; what the day held stays on its other days.
    public mutating func put(_ key: String, on index: Int) {
        guard days.indices.contains(index), let from = days.first(where: { $0.workoutKey == key }) else { return }
        days[index].title = from.title; days[index].workoutKey = key
        days[index].wire.muscle = from.wire.muscle; days[index].wire.muscleAccent = from.wire.muscleAccent
        adopt(from.exercises, on: index)
    }

    /// Another day's rows on this one. The row this day already holds keeps its own id (a tap on Friday's row finds
    /// Friday's row, and the server knows it); a row new to the day gets one made of both.
    private mutating func adopt(_ rows: [DraftExercise], on index: Int) {
        remember(index)
        let held = rowIds[days[index].id] ?? [:]
        days[index].exercises = rows.map { $0.withId(held[$0.rowKey] ?? "\($0.rowKey)#\(days[index].id)", link: $0.rowKey) }
    }

    private mutating func remember(_ index: Int) {
        for e in days[index].exercises { rowIds[days[index].id, default: [:]][e.rowKey] = e.id }
    }

    public mutating func rest(on index: Int) {
        guard days.indices.contains(index) else { return }
        remember(index)
        days[index].title = Self.restTitle; days[index].exercises = []; days[index].workoutKey = nil
    }

    public mutating func startNew(on index: Int) {
        guard days.indices.contains(index) else { return }
        remember(index)
        days[index].title = free(Self.newTitle, except: index); days[index].exercises = []; days[index].workoutKey = Self.newKey()
    }

    /// „Külön másolat": this day keeps its exercises and stops following the others.
    public mutating func detach(_ index: Int) {
        guard days.indices.contains(index), days[index].workoutKey != nil else { return }
        remember(index)
        let base = days[index].title.replacing(#/ másolat( \d+)?$/#, with: "")
        days[index].title = free(String(base.prefix(Self.dayNameMax - 11)) + " másolat", except: nil)
        days[index].workoutKey = Self.newKey()
        for r in days[index].exercises.indices { days[index].exercises[r].link = nil }
    }

    static func newKey() -> String { UUID().uuidString.lowercased() }

    /// The name, or „… 2", „… 3" when another workout of the block already carries it.
    private func free(_ name: String, except index: Int?) -> String {
        let taken = Set(days.indices.filter { $0 != index }.map { days[$0].title })
        return ([name] + (2...99).map { "\(name) \($0)" }).first { !taken.contains($0) } ?? name
    }

    // MARK: saving a run

    /// One day save: `key` = the workout that goes on the day (`PlanClient.saveDay`), nil = only its rows changed.
    struct DaySave: Equatable { let day: Int; let key: String? }
    /// What to send for the days, in this order. Indices into `days`; one day speaks for all days of its workout.
    struct DaySaves: Equatable { var renames: [Int] = []; var saves: [DaySave] = []; var names: [Int] = [] }

    /// A new workout he left empty is a rest day once it is saved.
    func savedTitle(_ index: Int) -> String { savedTitle(days[index]) }
    func savedTitle(_ day: DraftDay) -> String {
        day.week != nil && day.exercises.isEmpty && day.workoutKey != nil ? Self.restTitle : day.title
    }

    func daySaves(since base: BlockDraft) -> DaySaves {
        let changed = changes(since: base)
        var out = DaySaves()
        // What the server holds after each step: a day's workout, and the name it shows.
        var key = base.days.map(\.workoutKey), title = base.days.map(\.title)
        func once(_ list: [Int]) -> [Int] {
            var seen = Set<String>()
            return list.filter { i in days[i].workoutKey.map { seen.insert($0).inserted } ?? true }
        }
        out.renames = once(changed.names)
        for i in changed.names { title[i] = days[i].title }

        var waiting = changed.moved, joined = Set<String>()
        while !waiting.isEmpty {
            // A workout must not leave its last day while another day still waits for it.
            let next = waiting.first { i in
                guard let leaves = key[i], key.filter({ $0 == leaves }).count == 1 else { return true }
                return !waiting.contains { $0 != i && days[$0].workoutKey == leaves }
            } ?? waiting[0]
            waiting.removeAll { $0 == next }
            let takes = days[next].exercises.isEmpty ? nil : days[next].workoutKey
            if let takes, let at = key.firstIndex(of: takes) { title[next] = title[at]; joined.insert(takes) }
            key[next] = takes
            out.saves.append(DaySave(day: next, key: days[next].workoutKey ?? Self.newKey()))
        }
        // Joining a workout already wrote its rows on all its days.
        out.saves += once(changed.days).filter { i in !(days[i].workoutKey.map(joined.contains) ?? false) }.map { DaySave(day: $0, key: nil) }
        out.names = once(changed.moved.sorted()).filter { title[$0] != savedTitle($0) }
        return out
    }

    /// A run that has not started takes its days, one week or two, in one step.
    func planRequest() -> WirePlanRequest {
        WirePlanRequest(weeks: weeks, phaseCurve: phaseCurve, days: days.map { dayInput($0, forSave: true, whole: true) })
    }

    // MARK: length and phases

    /// The lengths he may turn the weeks on with: his own when it is full rounds and a light week, else the nearest ones.
    public var roundLengths: [Int] {
        let near = weeks.isMultiple(of: 2) ? [weeks - 1, weeks + 1] : [weeks]
        return near.filter(Self.rounds.contains)
    }
    public static let rounds = 5...9

    /// How long the block is after the weeks are turned off.
    public var weeksAfterOff: Int { curveBefore?.count ?? min(weeks, 8) }

    /// Full rounds and the light week. Once the light week runs, nothing can come after it.
    func roundRange(started: Int) -> ClosedRange<Int> {
        if phaseCurve.prefix(started).contains("Deload") { return weeks...weeks }
        let first = max(Self.rounds.lowerBound, started + 1)
        let low = first.isMultiple(of: 2) ? first + 1 : first
        return min(low, weeks)...max(Self.rounds.upperBound, weeks)
    }

    /// Both weeks of a round share its phase: the first round is the base for A and for B, the last the peak for both.
    /// A round he has begun keeps the phase it began with.
    func roundCurve(_ n: Int, started: Int) -> [String] {
        let count = max(1, (n - 1) / 2)
        let kept = min(count, (started + 1) / 2)
        return (0..<count).flatMap { r -> [String] in
            let phase = r < kept && phaseCurve.indices.contains(2 * r) ? phaseCurve[2 * r]
                : r == 0 ? "MEV" : r == count - 1 ? "MRV" : "MAV"
            return [phase, phase]
        } + ["Deload"]
    }

    // MARK: on and off

    /// The week he has becomes A, and B starts as its copy. `length`: one of `roundLengths`.
    public mutating func turnOnWeeks(length: Int? = nil) {
        guard !alternates, let n = length ?? roundLengths.first else { return }
        defer { curveBefore = phaseCurve; setWeeks(n, lightWeek: n, started: 0) }
        for i in days.indices {
            days[i].week = .a
            guard !days[i].exercises.isEmpty else { continue }
            // Two days with the very same workout are one workout from here on, not two of the same name.
            let same = days[..<i].first { d in
                d.title == days[i].title && d.exercises.count == days[i].exercises.count
                    && zip(d.exercises, days[i].exercises).allSatisfy { $0.sameEdits(as: $1) }
            }
            days[i].workoutKey = same?.workoutKey ?? Self.newKey()
        }
        linkRows()
        days += days.map { d in
            let id = "\(d.id)-b"
            return DraftDay(id: id, weekday: d.weekday, title: d.title, wire: d.wire,
                            exercises: d.exercises.map { $0.withId("\($0.rowKey)#\(id)", link: $0.rowKey) },
                            week: .b, workoutKey: d.workoutKey)
        }
    }

    /// A stays, B goes; every day is on its own again, as in a one-week block. `length`: how long it is then, when the
    /// caller knows better than the block (the Rutin); nil = `weeksAfterOff`.
    public mutating func turnOffWeeks(to length: Int? = nil) {
        guard alternates else { return }
        days = days.filter { $0.week != .b }
        for i in days.indices {
            days[i].title = savedTitle(i)
            days[i].week = nil; days[i].workoutKey = nil
            for r in days[i].exercises.indices { days[i].exercises[r].link = nil }
        }
        weeks = length ?? weeksAfterOff
        // A saved A–B block does not know what it was before: it gets the usual climb of its length.
        phaseCurve = curveBefore.flatMap { $0.count == weeks ? $0 : nil } ?? ["MEV"] + Array(repeating: "MAV", count: max(0, weeks - 3)) + ["MRV", "Deload"]
        curveBefore = nil
    }

    /// B still holds the same workouts on the same days as A.
    public var sameWeeks: Bool {
        indices(in: .a).allSatisfy { i in twin(of: i).map { days[$0].workoutKey == days[i].workoutKey } ?? false }
    }

    /// The workouts that only stand in B: they go when he turns the weeks off.
    public var onlyInB: [String] {
        workouts.filter { w in w.days.allSatisfy { days[$0].week == .b } }.map(\.title)
    }

    // MARK: one workout, many days

    /// An edit on one day holds on every day with the same workout; an exercise put on a rest day starts a new workout.
    mutating func follow(_ old: BlockDraft) {
        guard alternates else { return }
        for i in days.indices where days[i].workoutKey == nil && !days[i].exercises.isEmpty {
            days[i].workoutKey = Self.newKey()
            if days[i].title.hasPrefix("Pihen") { days[i].title = free(Self.newTitle, except: i) }
        }
        guard old.days.map(\.id) == days.map(\.id) else { return }
        var changed: [String: [Int]] = [:]
        for i in days.indices {
            guard let k = days[i].workoutKey, k == old.days[i].workoutKey,
                  days[i].title != old.days[i].title || days[i].exercises != old.days[i].exercises else { continue }
            changed[k, default: []].append(i)
        }
        for (k, at) in changed {
            let rows = joined(at, old), title = at.map { days[$0].title }.first { $0 != old.days[at[0]].title } ?? days[at[0]].title
            for j in days.indices where days[j].workoutKey == k { days[j].title = title; adopt(rows, on: j) }
        }
    }

    /// One change may touch two days of the same workout („Igazítsd a sávba"): every edited row counts, each once.
    private func joined(_ at: [Int], _ old: BlockDraft) -> [DraftExercise] {
        let was = old.days[at[0]].exercises, now = at.map { days[$0].exercises }
        guard now.allSatisfy({ $0.map(\.rowKey) == was.map(\.rowKey) }) else {
            // A line-up change on several days at once does not happen by hand; the first changed line-up counts.
            return now.first { $0.map(\.rowKey) != was.map(\.rowKey) } ?? now[0]
        }
        return was.indices.map { r in now.map { $0[r] }.first { !$0.sameEdits(as: was[r]) } ?? now[0][r] }
    }

    /// The rows of one workout are the same rows on each of its days: each day's row keeps its own id and points at the
    /// workout's first one.
    mutating func linkRows() {
        for i in days.indices { for r in days[i].exercises.indices { days[i].exercises[r].link = nil } }
        for w in workouts {
            let rows = days[w.days[0]].exercises
            for j in w.days.dropFirst() {
                guard days[j].exercises.map(\.identity) == rows.map(\.identity) else { adopt(rows, on: j); continue }
                for r in rows.indices { days[j].exercises[r].link = rows[r].id }
            }
        }
    }
}
