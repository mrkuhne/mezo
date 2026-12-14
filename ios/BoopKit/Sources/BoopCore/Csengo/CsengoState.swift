import Foundation
import Observation

// The bell's small memory (mezo-r36n9.460): only ids and moments — never a to-do's content, which is always derived
// from live state (`csengoOpen`). Kept per account as one JSON file; anything older than 14 days is dropped.

public struct CsengoMemory: Codable, Equatable, Sendable {
    /// Ids whose card he has seen („Mind olvasott"): no new-dot.
    public var seen: Set<String> = []
    /// „Később": hidden until that moment (the next midnight).
    public var laterUntil: [String: Date] = [:]
    /// Done or gone: listed under „Korábban" from that moment.
    public var handled: [String: Date] = [:]
    /// The ids open at the last look, so one that closed since moves to „Korábban".
    public var lastOpen: Set<String> = []
    /// When each id was first seen open (for pruning `seen`).
    public var firstOpen: [String: Date] = [:]
    public init() {}
}

/// One row of „Korábban".
public struct CsengoPast: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: CsengoKind
    public let at: Date
}

@MainActor @Observable
public final class CsengoState {
    public static let keepDays = 14
    public private(set) var memory: CsengoMemory
    private let url: URL?
    private let clock: () -> Date
    private let calendar: Calendar

    public init(url: URL?, clock: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.url = url; self.clock = clock; self.calendar = calendar
        if let url, let data = try? Data(contentsOf: url), let m = try? JSONDecoder().decode(CsengoMemory.self, from: data) {
            memory = m
        } else {
            memory = CsengoMemory()
        }
    }

    /// The open to-dos he has not set aside.
    public func waiting(_ open: [CsengoTodo]) -> [CsengoTodo] {
        let now = clock()
        return open.filter { (memory.laterUntil[$0.id] ?? .distantPast) <= now }
    }

    /// The number on the bell: what waits, not what is unread.
    public func count(_ open: [CsengoTodo]) -> Int { waiting(open).count }

    public func isNew(_ id: String) -> Bool { !memory.seen.contains(id) }

    public func markAllSeen(_ open: [CsengoTodo]) {
        memory.seen.formUnion(open.map(\.id)); save()
    }

    /// „Később": out of the way until the next midnight.
    public func later(_ id: String) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: clock()))!
        memory.laterUntil[id] = tomorrow; memory.seen.insert(id); save()
    }

    /// He pressed the card's button: handled now, and out of the list until midnight. If the live state still says
    /// open then (he only looked at the menu), the card comes back.
    public func handle(_ id: String) {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: clock()))!
        memory.handled[id] = clock(); memory.laterUntil[id] = tomorrow; memory.seen.insert(id); save()
    }

    /// The open to-dos right now: one open at the last look and gone now moves to „Korábban".
    public func reconcile(_ open: [CsengoTodo]) {
        let now = clock()
        let ids = Set(open.map(\.id))
        for gone in memory.lastOpen.subtracting(ids) where memory.handled[gone] == nil { memory.handled[gone] = now }
        for id in ids where memory.firstOpen[id] == nil { memory.firstOpen[id] = now }
        memory.lastOpen = ids
        prune(now)
        save()
    }

    /// „Korábban": handled within 14 days plus `extra` (the shopping list), newest first.
    public func earlier(extra: [CsengoTodo]) -> [CsengoPast] {
        let now = clock()
        let open = memory.lastOpen
        var rows = memory.handled.compactMap { id, at -> CsengoPast? in
            // still open and no longer set aside: it waits again, so it is not „Korábban"
            let waitsAgain = open.contains(id) && (memory.laterUntil[id] ?? .distantPast) <= now
            guard !waitsAgain, let kind = Self.kind(of: id) else { return nil }
            return CsengoPast(id: id, kind: kind, at: at)
        }
        for e in extra where !rows.contains(where: { $0.id == e.id }) {
            rows.append(CsengoPast(id: e.id, kind: e.kind, at: e.since ?? clock()))
        }
        return rows.sorted { $0.at > $1.at }
    }

    static func kind(of id: String) -> CsengoKind? {
        id.split(separator: "-", maxSplits: 1).first.flatMap { CsengoKind(rawValue: String($0)) }
    }

    private func prune(_ now: Date) {
        let cutoff = calendar.date(byAdding: .day, value: -Self.keepDays, to: now)!
        memory.handled = memory.handled.filter { $0.value >= cutoff }
        memory.laterUntil = memory.laterUntil.filter { $0.value > now }
        memory.firstOpen = memory.firstOpen.filter { $0.value >= cutoff || memory.lastOpen.contains($0.key) }
        memory.seen = memory.seen.filter { memory.firstOpen[$0] != nil || memory.handled[$0] != nil || memory.lastOpen.contains($0) }
    }

    private func save() {
        guard let url, let data = try? JSONEncoder().encode(memory) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
